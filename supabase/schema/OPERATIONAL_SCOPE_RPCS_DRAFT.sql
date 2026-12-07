-- DESIGN DRAFT ONLY — NOT A MIGRATION; APPLY AFTER BACKFILL,
-- multi-member relationship refactor, and organization access helpers.
-- This scoped RPC replaces the owner_id-only status transition for staff
-- workflows. It locks the order, validates the selected branch on the server,
-- updates the status, and appends history atomically.

create or replace function private.transition_work_order_status_scoped(
  p_work_order_id uuid,
  p_new_status text,
  p_organization_id uuid,
  p_branch_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_old_status text;
  v_allowed text[];
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_work_order_id is null or p_organization_id is null or p_branch_id is null then
    raise exception 'Work order and operational scope are required'
      using errcode = '22023';
  end if;
  if not private.can_access_org_branch(
    p_organization_id, p_branch_id,
    array['owner','admin','manager','technician']::text[]
  ) then
    raise exception 'Active branch membership required' using errcode = '42501';
  end if;

  select w.status into v_old_status
    from public.work_orders w
   where w.id = p_work_order_id
     and w.organization_id = p_organization_id
     and w.branch_id = p_branch_id
   for update;

  if not found then
    raise exception 'Work order not found in selected branch' using errcode = 'P0002';
  end if;

  v_allowed := case v_old_status
    when 'received' then array['diagnosing', 'cancelled']
    when 'diagnosing' then array['awaiting_approval', 'awaiting_part', 'in_progress', 'cancelled']
    when 'awaiting_approval' then array['awaiting_part', 'in_progress', 'cancelled']
    when 'awaiting_part' then array['in_progress', 'cancelled']
    when 'in_progress' then array['awaiting_part', 'ready', 'cancelled']
    when 'ready' then array['in_progress', 'delivered', 'cancelled']
    else array[]::text[]
  end;

  if p_new_status is null or not (p_new_status = any(v_allowed)) then
    raise exception 'Invalid work order status transition' using errcode = '22023';
  end if;

  update public.work_orders
     set status = p_new_status, updated_at = now()
   where id = p_work_order_id
     and organization_id = p_organization_id
     and branch_id = p_branch_id;

  insert into public.work_order_status_history (
    owner_id, work_order_id, old_status, new_status, changed_by,
    organization_id, branch_id
  ) values (
    v_actor, p_work_order_id, v_old_status, p_new_status, v_actor,
    p_organization_id, p_branch_id
  );

  return p_work_order_id;
end;
$$;
revoke all on function private.transition_work_order_status_scoped(uuid, text, uuid, uuid)
  from public, anon;
grant execute on function private.transition_work_order_status_scoped(uuid, text, uuid, uuid)
  to authenticated;

create or replace function public.transition_work_order_status_scoped(
  p_work_order_id uuid,
  p_new_status text,
  p_organization_id uuid,
  p_branch_id uuid
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.transition_work_order_status_scoped(
    p_work_order_id, p_new_status, p_organization_id, p_branch_id
  );
$$;
revoke all on function public.transition_work_order_status_scoped(uuid, text, uuid, uuid)
  from public, anon;
grant execute on function public.transition_work_order_status_scoped(uuid, text, uuid, uuid)
  to authenticated;


-- Branch-authorized stock movement: update the balance and append the ledger
-- row in one transaction. The actor may be a technician who did not create
-- the part; the part is identified by its exact organization and branch.
create or replace function private.record_inventory_movement_scoped(
  p_part_id uuid,
  p_movement_type text,
  p_quantity integer,
  p_note text,
  p_organization_id uuid,
  p_branch_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_current_quantity integer;
  v_new_quantity integer;
  v_movement_id uuid;
  v_note text;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_part_id is null or p_organization_id is null or p_branch_id is null then
    raise exception 'Part and operational scope are required' using errcode = '22023';
  end if;
  if p_movement_type not in ('in', 'out') then
    raise exception 'Invalid inventory movement type' using errcode = '22023';
  end if;
  if p_quantity is null or p_quantity <= 0 then
    raise exception 'Quantity must be a positive integer' using errcode = '22023';
  end if;
  v_note := nullif(trim(coalesce(p_note, '')), '');
  if v_note is not null and length(v_note) > 500 then
    raise exception 'Movement note is too long' using errcode = '22023';
  end if;
  if not private.can_access_org_branch(
    p_organization_id, p_branch_id,
    array['owner','admin','manager','technician']::text[]
  ) then
    raise exception 'Active branch membership required' using errcode = '42501';
  end if;

  select p.quantity into v_current_quantity
    from public.parts_inventory p
   where p.id = p_part_id
     and p.organization_id = p_organization_id
     and p.branch_id = p_branch_id
   for update;
  if not found then
    raise exception 'Inventory part not found in selected branch' using errcode = 'P0002';
  end if;

  if p_movement_type = 'out' then
    if v_current_quantity < p_quantity then
      raise exception 'Insufficient stock quantity' using errcode = '22023';
    end if;
    v_new_quantity := v_current_quantity - p_quantity;
  else
    if v_current_quantity > 2147483647 - p_quantity then
      raise exception 'Inventory quantity exceeds INTEGER range' using errcode = '22003';
    end if;
    v_new_quantity := v_current_quantity + p_quantity;
  end if;

  update public.parts_inventory
     set quantity = v_new_quantity
   where id = p_part_id
     and organization_id = p_organization_id
     and branch_id = p_branch_id;

  insert into public.inventory_movements (
    owner_id, part_id, movement_type, quantity, note, created_by,
    organization_id, branch_id
  ) values (
    v_actor, p_part_id, p_movement_type, p_quantity, v_note, v_actor,
    p_organization_id, p_branch_id
  )
  returning id into v_movement_id;

  return v_movement_id;
end;
$$;
revoke all on function private.record_inventory_movement_scoped(uuid, text, integer, text, uuid, uuid)
  from public, anon;
grant execute on function private.record_inventory_movement_scoped(uuid, text, integer, text, uuid, uuid)
  to authenticated;

create or replace function public.record_inventory_movement_scoped(
  p_part_id uuid,
  p_movement_type text,
  p_quantity integer,
  p_note text,
  p_organization_id uuid,
  p_branch_id uuid
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.record_inventory_movement_scoped(
    p_part_id, p_movement_type, p_quantity, p_note,
    p_organization_id, p_branch_id
  );
$$;
revoke all on function public.record_inventory_movement_scoped(uuid, text, integer, text, uuid, uuid)
  from public, anon;
grant execute on function public.record_inventory_movement_scoped(uuid, text, integer, text, uuid, uuid)
  to authenticated;
