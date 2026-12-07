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
