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


-- Create an inventory item inside the active branch. The optional opening
-- balance and its ledger entry are committed atomically.
create or replace function private.create_inventory_part_scoped(
  p_name text,
  p_quantity integer,
  p_reorder_level integer,
  p_sku text,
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
  v_name text := trim(coalesce(p_name, ''));
  v_sku text := nullif(trim(coalesce(p_sku, '')), '');
  v_part_id uuid;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_organization_id is null or p_branch_id is null then
    raise exception 'Operational scope is required' using errcode = '22023';
  end if;
  if not private.can_access_org_branch(
    p_organization_id, p_branch_id,
    array['owner','admin','manager','technician']::text[]
  ) then
    raise exception 'Active branch membership required' using errcode = '42501';
  end if;
  if length(v_name) < 1 or length(v_name) > 180 then
    raise exception 'Part name must contain 1 to 180 characters' using errcode = '22023';
  end if;
  if p_quantity is null or p_quantity < 0
     or p_reorder_level is null or p_reorder_level < 0 then
    raise exception 'Inventory quantities cannot be negative' using errcode = '22023';
  end if;
  if v_sku is not null and length(v_sku) > 80 then
    raise exception 'SKU is too long' using errcode = '22023';
  end if;

  insert into public.parts_inventory (
    owner_id, sku, name, quantity, reorder_level,
    organization_id, branch_id
  ) values (
    v_actor, v_sku, v_name, p_quantity, p_reorder_level,
    p_organization_id, p_branch_id
  )
  returning id into v_part_id;

  if p_quantity > 0 then
    insert into public.inventory_movements (
      owner_id, part_id, movement_type, quantity, note, created_by,
      organization_id, branch_id
    ) values (
      v_actor, v_part_id, 'in', p_quantity, 'Opening balance', v_actor,
      p_organization_id, p_branch_id
    );
  end if;

  return v_part_id;
end;
$$;
revoke all on function private.create_inventory_part_scoped(text, integer, integer, text, uuid, uuid)
  from public, anon;
grant execute on function private.create_inventory_part_scoped(text, integer, integer, text, uuid, uuid)
  to authenticated;

create or replace function public.create_inventory_part_scoped(
  p_name text,
  p_quantity integer,
  p_reorder_level integer,
  p_sku text,
  p_organization_id uuid,
  p_branch_id uuid
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.create_inventory_part_scoped(
    p_name, p_quantity, p_reorder_level, p_sku,
    p_organization_id, p_branch_id
  );
$$;
revoke all on function public.create_inventory_part_scoped(text, integer, integer, text, uuid, uuid)
  from public, anon;
grant execute on function public.create_inventory_part_scoped(text, integer, integer, text, uuid, uuid)
  to authenticated;

-- Issue stock to a work order created by any member in the same branch.
-- The order and part are locked and the ledger entry is appended atomically.
create or replace function private.issue_part_to_work_order_scoped(
  p_work_order_id uuid,
  p_part_id uuid,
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
  v_status text;
  v_current_quantity integer;
  v_note text;
  v_movement_id uuid;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_work_order_id is null or p_part_id is null
     or p_organization_id is null or p_branch_id is null then
    raise exception 'Work order, part and operational scope are required'
      using errcode = '22023';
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

  select w.status into v_status
    from public.work_orders w
   where w.id = p_work_order_id
     and w.organization_id = p_organization_id
     and w.branch_id = p_branch_id
   for update;
  if not found then
    raise exception 'Work order not found in selected branch' using errcode = 'P0002';
  end if;
  if v_status in ('delivered', 'cancelled') then
    raise exception 'Cannot issue parts to a closed work order' using errcode = '22023';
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
  if v_current_quantity < p_quantity then
    raise exception 'Insufficient stock quantity' using errcode = '22023';
  end if;

  update public.parts_inventory
     set quantity = v_current_quantity - p_quantity
   where id = p_part_id
     and organization_id = p_organization_id
     and branch_id = p_branch_id;

  insert into public.inventory_movements (
    owner_id, part_id, work_order_id, movement_type, quantity, note,
    created_by, organization_id, branch_id
  ) values (
    v_actor, p_part_id, p_work_order_id, 'out', p_quantity, v_note,
    v_actor, p_organization_id, p_branch_id
  )
  returning id into v_movement_id;

  return v_movement_id;
end;
$$;
revoke all on function private.issue_part_to_work_order_scoped(uuid, uuid, integer, text, uuid, uuid)
  from public, anon;
grant execute on function private.issue_part_to_work_order_scoped(uuid, uuid, integer, text, uuid, uuid)
  to authenticated;

create or replace function public.issue_part_to_work_order_scoped(
  p_work_order_id uuid,
  p_part_id uuid,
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
  select private.issue_part_to_work_order_scoped(
    p_work_order_id, p_part_id, p_quantity, p_note,
    p_organization_id, p_branch_id
  );
$$;
revoke all on function public.issue_part_to_work_order_scoped(uuid, uuid, integer, text, uuid, uuid)
  from public, anon;
grant execute on function public.issue_part_to_work_order_scoped(uuid, uuid, integer, text, uuid, uuid)
  to authenticated;


-- Scoped invoicing: customer and optional work order must be in the exact
-- selected branch. The actor may differ from the customer/work-order creator.
create or replace function private.create_workshop_invoice_scoped(
  p_customer_id uuid,
  p_work_order_id uuid,
  p_subtotal_minor bigint,
  p_tax_minor bigint,
  p_due_at timestamptz,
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
  v_invoice_id uuid;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_customer_id is null
     or p_subtotal_minor is null or p_subtotal_minor < 0
     or p_tax_minor is null or p_tax_minor < 0
     or (p_subtotal_minor = 0 and p_tax_minor = 0)
     or p_subtotal_minor > 9000000000000000 - p_tax_minor then
    raise exception 'Invalid invoice values' using errcode = '22023';
  end if;
  if not private.can_access_org_branch(
    p_organization_id, p_branch_id,
    array['owner','admin','manager','accountant']::text[]
  ) then
    raise exception 'Financial branch permission required' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.customers c
     where c.id = p_customer_id
       and c.organization_id = p_organization_id
       and c.branch_id = p_branch_id
  ) then
    raise exception 'Customer not found in selected branch' using errcode = 'P0002';
  end if;
  if p_work_order_id is not null and not exists (
    select 1 from public.work_orders w
     where w.id = p_work_order_id
       and w.customer_id = p_customer_id
       and w.organization_id = p_organization_id
       and w.branch_id = p_branch_id
  ) then
    raise exception 'Work order does not belong to customer and branch'
      using errcode = '23514';
  end if;

  insert into public.workshop_invoices (
    owner_id, customer_id, work_order_id, status,
    subtotal_minor, tax_minor, total_minor, due_at,
    organization_id, branch_id
  ) values (
    v_actor, p_customer_id, p_work_order_id, 'issued',
    p_subtotal_minor, p_tax_minor, p_subtotal_minor + p_tax_minor, p_due_at,
    p_organization_id, p_branch_id
  ) returning id into v_invoice_id;
  return v_invoice_id;
end;
$$;
revoke all on function private.create_workshop_invoice_scoped(uuid, uuid, bigint, bigint, timestamptz, uuid, uuid)
  from public, anon;
grant execute on function private.create_workshop_invoice_scoped(uuid, uuid, bigint, bigint, timestamptz, uuid, uuid)
  to authenticated;

create or replace function public.create_workshop_invoice_scoped(
  p_customer_id uuid,
  p_work_order_id uuid,
  p_subtotal_minor bigint,
  p_tax_minor bigint,
  p_due_at timestamptz,
  p_organization_id uuid,
  p_branch_id uuid
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.create_workshop_invoice_scoped(
    p_customer_id, p_work_order_id, p_subtotal_minor, p_tax_minor,
    p_due_at, p_organization_id, p_branch_id
  );
$$;
revoke all on function public.create_workshop_invoice_scoped(uuid, uuid, bigint, bigint, timestamptz, uuid, uuid)
  from public, anon;
grant execute on function public.create_workshop_invoice_scoped(uuid, uuid, bigint, bigint, timestamptz, uuid, uuid)
  to authenticated;

-- Scoped payment: lock invoice, validate state and remaining balance, append
-- payment and update status in the same transaction.
create or replace function private.record_invoice_payment_scoped(
  p_invoice_id uuid,
  p_amount_minor bigint,
  p_method text,
  p_reference text,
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
  v_total bigint;
  v_status text;
  v_paid numeric;
  v_payment_id uuid;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_amount_minor is null or p_amount_minor <= 0 then
    raise exception 'Payment amount must be positive' using errcode = '22023';
  end if;
  if p_method is null or length(trim(p_method)) not between 1 and 40
     or length(coalesce(p_reference, '')) > 120 then
    raise exception 'Invalid payment method or reference' using errcode = '22023';
  end if;
  if not private.can_access_org_branch(
    p_organization_id, p_branch_id,
    array['owner','admin','manager','accountant']::text[]
  ) then
    raise exception 'Financial branch permission required' using errcode = '42501';
  end if;

  select i.total_minor, i.status into v_total, v_status
    from public.workshop_invoices i
   where i.id = p_invoice_id
     and i.organization_id = p_organization_id
     and i.branch_id = p_branch_id
   for update;
  if not found then
    raise exception 'Invoice not found in selected branch' using errcode = 'P0002';
  end if;
  if v_status not in ('issued', 'overdue', 'partially_paid') then
    raise exception 'Invoice cannot accept payments in its current status'
      using errcode = '22023';
  end if;
  if v_total is null or v_total <= 0 then
    raise exception 'Invoice total must be positive' using errcode = '23514';
  end if;

  select coalesce(sum(p.amount_minor), 0) into v_paid
    from public.invoice_payments p
   where p.invoice_id = p_invoice_id
     and p.organization_id = p_organization_id
     and p.branch_id = p_branch_id;
  if v_paid + p_amount_minor::numeric > v_total::numeric then
    raise exception 'Payment exceeds invoice balance' using errcode = '23514';
  end if;

  insert into public.invoice_payments (
    owner_id, invoice_id, amount_minor, method, reference,
    organization_id, branch_id
  ) values (
    v_actor, p_invoice_id, p_amount_minor, trim(p_method),
    nullif(trim(coalesce(p_reference, '')), ''),
    p_organization_id, p_branch_id
  ) returning id into v_payment_id;

  update public.workshop_invoices
     set status = case when v_paid + p_amount_minor::numeric = v_total::numeric
                       then 'paid' else 'partially_paid' end
   where id = p_invoice_id
     and organization_id = p_organization_id
     and branch_id = p_branch_id;
  return v_payment_id;
end;
$$;
revoke all on function private.record_invoice_payment_scoped(uuid, bigint, text, text, uuid, uuid)
  from public, anon;
grant execute on function private.record_invoice_payment_scoped(uuid, bigint, text, text, uuid, uuid)
  to authenticated;

create or replace function public.record_invoice_payment_scoped(
  p_invoice_id uuid,
  p_amount_minor bigint,
  p_method text,
  p_reference text,
  p_organization_id uuid,
  p_branch_id uuid
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.record_invoice_payment_scoped(
    p_invoice_id, p_amount_minor, p_method, p_reference,
    p_organization_id, p_branch_id
  );
$$;
revoke all on function public.record_invoice_payment_scoped(uuid, bigint, text, text, uuid, uuid)
  from public, anon;
grant execute on function public.record_invoice_payment_scoped(uuid, bigint, text, text, uuid, uuid)
  to authenticated;

create or replace function private.void_workshop_invoice_scoped(
  p_invoice_id uuid,
  p_organization_id uuid,
  p_branch_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status text;
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if not private.can_access_org_branch(
    p_organization_id, p_branch_id,
    array['owner','admin','manager','accountant']::text[]
  ) then
    raise exception 'Financial branch permission required' using errcode = '42501';
  end if;
  select i.status into v_status
    from public.workshop_invoices i
   where i.id = p_invoice_id
     and i.organization_id = p_organization_id
     and i.branch_id = p_branch_id
   for update;
  if not found then
    raise exception 'Invoice not found in selected branch' using errcode = 'P0002';
  end if;
  if v_status not in ('issued', 'overdue') then
    raise exception 'Only unpaid issued invoices can be voided'
      using errcode = '22023';
  end if;
  if exists (
    select 1 from public.invoice_payments p
     where p.invoice_id = p_invoice_id
       and p.organization_id = p_organization_id
       and p.branch_id = p_branch_id
  ) then
    raise exception 'An invoice with payments cannot be voided'
      using errcode = '23514';
  end if;
  update public.workshop_invoices
     set status = 'void'
   where id = p_invoice_id
     and organization_id = p_organization_id
     and branch_id = p_branch_id;
  return p_invoice_id;
end;
$$;
revoke all on function private.void_workshop_invoice_scoped(uuid, uuid, uuid)
  from public, anon;
grant execute on function private.void_workshop_invoice_scoped(uuid, uuid, uuid)
  to authenticated;

create or replace function public.void_workshop_invoice_scoped(
  p_invoice_id uuid,
  p_organization_id uuid,
  p_branch_id uuid
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.void_workshop_invoice_scoped(
    p_invoice_id, p_organization_id, p_branch_id
  );
$$;
revoke all on function public.void_workshop_invoice_scoped(uuid, uuid, uuid)
  from public, anon;
grant execute on function public.void_workshop_invoice_scoped(uuid, uuid, uuid)
  to authenticated;

create or replace function private.create_workshop_expense_scoped(
  p_category text,
  p_description text,
  p_amount_minor bigint,
  p_supplier_id uuid,
  p_reference text,
  p_spent_at timestamptz,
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
  v_expense_id uuid;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_category is null or length(trim(p_category)) not between 1 and 80
     or p_description is null or length(trim(p_description)) not between 1 and 500
     or p_amount_minor is null or p_amount_minor <= 0
     or length(trim(coalesce(p_reference, ''))) > 120 then
    raise exception 'Invalid expense details' using errcode = '22023';
  end if;
  if not private.can_access_org_branch(
    p_organization_id, p_branch_id,
    array['owner','admin','manager','accountant']::text[]
  ) then
    raise exception 'Financial branch permission required' using errcode = '42501';
  end if;
  if p_supplier_id is not null and not exists (
    select 1 from public.workshop_suppliers s
     where s.id = p_supplier_id
       and s.organization_id = p_organization_id
       and s.branch_id = p_branch_id
  ) then
    raise exception 'Supplier not found in selected branch' using errcode = 'P0002';
  end if;

  insert into public.workshop_expenses (
    owner_id, category, description, amount_minor, supplier_id,
    reference, spent_at, organization_id, branch_id
  ) values (
    v_actor, trim(p_category), trim(p_description), p_amount_minor,
    p_supplier_id, nullif(trim(coalesce(p_reference, '')), ''),
    coalesce(p_spent_at, now()), p_organization_id, p_branch_id
  ) returning id into v_expense_id;
  return v_expense_id;
end;
$$;
revoke all on function private.create_workshop_expense_scoped(text, text, bigint, uuid, text, timestamptz, uuid, uuid)
  from public, anon;
grant execute on function private.create_workshop_expense_scoped(text, text, bigint, uuid, text, timestamptz, uuid, uuid)
  to authenticated;

create or replace function public.create_workshop_expense_scoped(
  p_category text,
  p_description text,
  p_amount_minor bigint,
  p_supplier_id uuid,
  p_reference text,
  p_spent_at timestamptz,
  p_organization_id uuid,
  p_branch_id uuid
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.create_workshop_expense_scoped(
    p_category, p_description, p_amount_minor, p_supplier_id,
    p_reference, p_spent_at, p_organization_id, p_branch_id
  );
$$;
revoke all on function public.create_workshop_expense_scoped(text, text, bigint, uuid, text, timestamptz, uuid, uuid)
  from public, anon;
grant execute on function public.create_workshop_expense_scoped(text, text, bigint, uuid, text, timestamptz, uuid, uuid)
  to authenticated;

create or replace function private.get_workshop_financial_summary_scoped(
  p_from timestamptz,
  p_to timestamptz,
  p_organization_id uuid,
  p_branch_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_invoiced numeric;
  v_received numeric;
  v_outstanding numeric;
  v_expenses numeric;
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_from is null or p_to is null or p_from >= p_to
     or p_to - p_from > interval '400 days' then
    raise exception 'Invalid financial reporting period' using errcode = '22023';
  end if;
  if not private.can_access_org_branch(
    p_organization_id, p_branch_id,
    array['owner','admin','manager','accountant']::text[]
  ) then
    raise exception 'Financial branch permission required' using errcode = '42501';
  end if;

  select
    coalesce(sum(i.total_minor), 0),
    coalesce(sum(greatest(i.total_minor - coalesce(p.paid_minor, 0), 0)), 0)
  into v_invoiced, v_outstanding
  from public.workshop_invoices i
  left join lateral (
    select sum(ip.amount_minor) as paid_minor
      from public.invoice_payments ip
     where ip.invoice_id = i.id
       and ip.organization_id = p_organization_id
       and ip.branch_id = p_branch_id
  ) p on true
  where i.organization_id = p_organization_id
    and i.branch_id = p_branch_id
    and i.issued_at >= p_from
    and i.issued_at < p_to
    and i.status <> 'void';

  select coalesce(sum(ip.amount_minor), 0)
    into v_received
    from public.invoice_payments ip
   where ip.organization_id = p_organization_id
     and ip.branch_id = p_branch_id
     and ip.paid_at >= p_from
     and ip.paid_at < p_to;

  select coalesce(sum(e.amount_minor), 0)
    into v_expenses
    from public.workshop_expenses e
   where e.organization_id = p_organization_id
     and e.branch_id = p_branch_id
     and e.spent_at >= p_from
     and e.spent_at < p_to;

  if greatest(v_invoiced, v_received, v_outstanding, v_expenses)
       > 9223372036854775807::numeric then
    raise exception 'Financial summary exceeds supported numeric range'
      using errcode = '22003';
  end if;

  return jsonb_build_object(
    'invoiced_minor', v_invoiced,
    'received_minor', v_received,
    'outstanding_minor', v_outstanding,
    'expenses_minor', v_expenses,
    'period_from', p_from,
    'period_to', p_to
  );
end;
$$;
revoke all on function private.get_workshop_financial_summary_scoped(timestamptz, timestamptz, uuid, uuid)
  from public, anon;
grant execute on function private.get_workshop_financial_summary_scoped(timestamptz, timestamptz, uuid, uuid)
  to authenticated;

create or replace function public.get_workshop_financial_summary_scoped(
  p_from timestamptz,
  p_to timestamptz,
  p_organization_id uuid,
  p_branch_id uuid
)
returns jsonb
language sql
security invoker
set search_path = ''
as $$
  select private.get_workshop_financial_summary_scoped(
    p_from, p_to, p_organization_id, p_branch_id
  );
$$;
revoke all on function public.get_workshop_financial_summary_scoped(timestamptz, timestamptz, uuid, uuid)
  from public, anon;
grant execute on function public.get_workshop_financial_summary_scoped(timestamptz, timestamptz, uuid, uuid)
  to authenticated;
