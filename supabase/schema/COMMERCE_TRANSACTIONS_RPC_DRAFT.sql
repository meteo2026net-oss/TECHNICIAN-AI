-- DESIGN DRAFT ONLY — NOT A MIGRATION; NOT APPLIED TO A DATABASE.
-- Atomic purchase receiving and invoice payment routines.
-- Review against the finalized schema, then move into ordered migrations.
-- These routines assume WORKSHOP_SCHEMA_DRAFT.sql and COMMERCE_SCHEMA_DRAFT.sql.
-- Static guardrails are not a substitute for PostgreSQL, concurrency, or RLS tests.

create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

create table if not exists public.purchase_order_receipts (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  purchase_order_id uuid not null,
  purchase_order_line_id uuid not null,
  part_id uuid not null,
  quantity integer not null check (quantity > 0),
  received_by uuid not null references auth.users(id),
  received_at timestamptz not null default now(),
  foreign key (purchase_order_id, owner_id)
    references public.purchase_orders(id, owner_id) on delete restrict,
  foreign key (purchase_order_line_id, owner_id)
    references public.purchase_order_lines(id, owner_id) on delete restrict,
  foreign key (part_id, owner_id)
    references public.parts_inventory(id, owner_id) on delete restrict
);

create index if not exists purchase_order_receipts_owner_received_idx
  on public.purchase_order_receipts (owner_id, received_at desc);
create index if not exists purchase_order_receipts_order_idx
  on public.purchase_order_receipts (purchase_order_id, received_at desc);

alter table public.purchase_order_receipts enable row level security;
grant select on public.purchase_order_receipts to authenticated;
create policy purchase_order_receipts_owner_read
  on public.purchase_order_receipts for select to authenticated
  using ((select auth.uid()) = owner_id);

-- Creates a complete draft purchase order and all of its lines atomically.
-- The caller cannot choose owner_id or create orders for another workshop.
create or replace function private.create_purchase_order(
  p_supplier_id uuid,
  p_reference text,
  p_notes text,
  p_lines jsonb
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_id uuid := auth.uid();
  v_order_id uuid;
  v_line jsonb;
  v_part_id uuid;
  v_description text;
  v_quantity integer;
  v_unit_cost_minor bigint;
  v_seen_part_ids uuid[] := array[]::uuid[];
  v_order_total_minor numeric := 0;
begin
  if v_owner_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_supplier_id is null or not exists (
    select 1 from public.workshop_suppliers s
     where s.id = p_supplier_id and s.owner_id = v_owner_id
  ) then
    raise exception 'Supplier not found' using errcode = 'P0002';
  end if;
  if p_lines is null or jsonb_typeof(p_lines) <> 'array'
     or jsonb_array_length(p_lines) = 0 then
    raise exception 'At least one purchase line is required' using errcode = '22023';
  end if;
  if length(trim(coalesce(p_reference, ''))) > 120
     or length(trim(coalesce(p_notes, ''))) > 1000 then
    raise exception 'Purchase order text is too long' using errcode = '22023';
  end if;

  insert into public.purchase_orders (owner_id, supplier_id, reference, notes)
  values (
    v_owner_id, p_supplier_id,
    nullif(trim(coalesce(p_reference, '')), ''),
    nullif(trim(coalesce(p_notes, '')), '')
  ) returning id into v_order_id;

  for v_line in select value from jsonb_array_elements(p_lines)
  loop
    v_part_id := (v_line ->> 'part_id')::uuid;
    v_description := trim(coalesce(v_line ->> 'description', ''));
    v_quantity := (v_line ->> 'quantity')::integer;
    v_unit_cost_minor := (v_line ->> 'unit_cost_minor')::bigint;

    if v_description = '' or length(v_description) > 240
       or v_quantity is null or v_quantity <= 0
       or v_unit_cost_minor is null or v_unit_cost_minor < 0 then
      raise exception 'Invalid purchase order line' using errcode = '22023';
    end if;
    -- The receipt RPC addresses lines by part ID; reject duplicate parts here
    -- as well as in Flutter so direct RPC callers cannot create ambiguous orders.
    if v_part_id = any(v_seen_part_ids) then
      raise exception 'Duplicate inventory item in purchase order' using errcode = '22023';
    end if;
    v_seen_part_ids := array_append(v_seen_part_ids, v_part_id);

    -- Use numeric for the intermediate multiplication/addition so bigint
    -- overflow is rejected deliberately rather than surfacing as an opaque error.
    v_order_total_minor := v_order_total_minor
      + (v_quantity::numeric * v_unit_cost_minor::numeric);
    if v_order_total_minor > 9223372036854775807::numeric then
      raise exception 'Purchase order total exceeds supported range' using errcode = '22003';
    end if;

    if not exists (
      select 1 from public.parts_inventory p
       where p.id = v_part_id and p.owner_id = v_owner_id
    ) then
      raise exception 'Inventory item not found' using errcode = 'P0002';
    end if;

    insert into public.purchase_order_lines (
      owner_id, purchase_order_id, part_id, description, quantity, unit_cost_minor
    ) values (
      v_owner_id, v_order_id, v_part_id, v_description, v_quantity, v_unit_cost_minor
    );
  end loop;

  return v_order_id;
end;
$$;
revoke all on function private.create_purchase_order(uuid, text, text, jsonb)
  from public, anon;
grant execute on function private.create_purchase_order(uuid, text, text, jsonb)
  to authenticated;

create or replace function public.create_purchase_order(
  p_supplier_id uuid,
  p_reference text,
  p_notes text,
  p_lines jsonb
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.create_purchase_order(
    p_supplier_id, p_reference, p_notes, p_lines
  );
$$;
revoke all on function public.create_purchase_order(uuid, text, text, jsonb)
  from public, anon;
grant execute on function public.create_purchase_order(uuid, text, text, jsonb)
  to authenticated;

-- Submits a draft purchase order to the supplier. Only the owner may
-- perform this transition, and an empty draft cannot be submitted.
create or replace function private.submit_purchase_order(p_purchase_order_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_id uuid := auth.uid();
  v_status text;
begin
  if v_owner_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select po.status into v_status
    from public.purchase_orders po
   where po.id = p_purchase_order_id and po.owner_id = v_owner_id
   for update;

  if not found then
    raise exception 'Purchase order not found' using errcode = 'P0002';
  end if;
  if v_status <> 'draft' then
    raise exception 'Only draft purchase orders can be submitted' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.purchase_order_lines l
     where l.purchase_order_id = p_purchase_order_id
       and l.owner_id = v_owner_id
  ) then
    raise exception 'Cannot submit an empty purchase order' using errcode = '22023';
  end if;

  update public.purchase_orders
     set status = 'submitted', updated_at = now()
   where id = p_purchase_order_id and owner_id = v_owner_id;

  return p_purchase_order_id;
end;
$$;
revoke all on function private.submit_purchase_order(uuid) from public, anon;
grant execute on function private.submit_purchase_order(uuid) to authenticated;

create or replace function public.submit_purchase_order(p_purchase_order_id uuid)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.submit_purchase_order(p_purchase_order_id);
$$;
revoke all on function public.submit_purchase_order(uuid) from public, anon;
grant execute on function public.submit_purchase_order(uuid) to authenticated;

-- Cancel only an unreceived draft/submitted purchase order.
-- Receipt history makes cancellation unavailable; partial receipts must be
-- reconciled rather than silently discarded.
create or replace function private.cancel_purchase_order(
  p_purchase_order_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_id uuid := auth.uid();
  v_status text;
begin
  if v_owner_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select po.status into v_status
    from public.purchase_orders po
   where po.id = p_purchase_order_id
     and po.owner_id = v_owner_id
   for update;

  if not found then
    raise exception 'Purchase order not found' using errcode = 'P0002';
  end if;
  if v_status not in ('draft', 'submitted') then
    raise exception 'Only draft or unreceived submitted orders can be cancelled'
      using errcode = '22023';
  end if;
  if exists (
    select 1 from public.purchase_order_receipts r
     where r.purchase_order_id = p_purchase_order_id
       and r.owner_id = v_owner_id
  ) then
    raise exception 'Orders with receipt history cannot be cancelled'
      using errcode = '23514';
  end if;

  update public.purchase_orders
     set status = 'cancelled', updated_at = now()
   where id = p_purchase_order_id and owner_id = v_owner_id;

  return p_purchase_order_id;
end;
$$;
revoke all on function private.cancel_purchase_order(uuid) from public, anon;
grant execute on function private.cancel_purchase_order(uuid) to authenticated;

create or replace function public.cancel_purchase_order(p_purchase_order_id uuid)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.cancel_purchase_order(p_purchase_order_id);
$$;
revoke all on function public.cancel_purchase_order(uuid) from public, anon;
grant execute on function public.cancel_purchase_order(uuid) to authenticated;

-- Void an issued invoice only when no payment has ever been recorded.
-- Locking the invoice serializes this decision against concurrent payment RPCs.
create or replace function private.void_workshop_invoice(
  p_invoice_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_id uuid := auth.uid();
  v_status text;
begin
  if v_owner_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select i.status into v_status
    from public.workshop_invoices i
   where i.id = p_invoice_id
     and i.owner_id = v_owner_id
   for update;

  if not found then
    raise exception 'Invoice not found' using errcode = 'P0002';
  end if;
  if v_status not in ('issued', 'overdue') then
    raise exception 'Only unpaid issued invoices can be voided'
      using errcode = '22023';
  end if;
  if exists (
    select 1 from public.invoice_payments p
     where p.invoice_id = p_invoice_id
       and p.owner_id = v_owner_id
  ) then
    raise exception 'An invoice with payments cannot be voided'
      using errcode = '23514';
  end if;

  update public.workshop_invoices
     set status = 'void'
   where id = p_invoice_id and owner_id = v_owner_id;

  return p_invoice_id;
end;
$$;
revoke all on function private.void_workshop_invoice(uuid) from public, anon;
grant execute on function private.void_workshop_invoice(uuid) to authenticated;

create or replace function public.void_workshop_invoice(p_invoice_id uuid)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.void_workshop_invoice(p_invoice_id);
$$;
revoke all on function public.void_workshop_invoice(uuid) from public, anon;
grant execute on function public.void_workshop_invoice(uuid) to authenticated;

-- Locks the order, line, and inventory item; writes receipt history, updates
-- received quantity and stock, and derives order status in one transaction.
create or replace function private.receive_purchase_order_line(
  p_purchase_order_line_id uuid,
  p_quantity integer
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_id uuid := auth.uid();
  v_order_id uuid;
  v_order_status text;
  v_part_id uuid;
  v_ordered integer;
  v_received integer;
  v_stock integer;
  v_receipt_id uuid;
  v_all_received boolean;
begin
  if v_owner_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_quantity is null or p_quantity <= 0 then
    raise exception 'Receipt quantity must be positive' using errcode = '22023';
  end if;

  select l.purchase_order_id, l.part_id, l.quantity, l.received_quantity
    into v_order_id, v_part_id, v_ordered, v_received
    from public.purchase_order_lines l
   where l.id = p_purchase_order_line_id
     and l.owner_id = v_owner_id;

  if not found then
    raise exception 'Purchase order line not found' using errcode = 'P0002';
  end if;

  select po.status into v_order_status
    from public.purchase_orders po
   where po.id = v_order_id and po.owner_id = v_owner_id
   for update;

  if not found then
    raise exception 'Purchase order not found' using errcode = 'P0002';
  end if;
  if v_order_status not in ('submitted', 'partially_received') then
    raise exception 'Purchase order is not open for receipt' using errcode = '22023';
  end if;

  select l.received_quantity, l.quantity, l.part_id
    into v_received, v_ordered, v_part_id
    from public.purchase_order_lines l
   where l.id = p_purchase_order_line_id
     and l.purchase_order_id = v_order_id
     and l.owner_id = v_owner_id
   for update;

  -- Subtraction avoids overflowing integer addition in the boundary check.
  if p_quantity > v_ordered - v_received then
    raise exception 'Receipt exceeds remaining quantity' using errcode = '23514';
  end if;

  select p.quantity into v_stock
    from public.parts_inventory p
   where p.id = v_part_id and p.owner_id = v_owner_id
   for update;

  if not found then
    raise exception 'Inventory item not found' using errcode = 'P0002';
  end if;
  if v_stock < 0 or v_stock > 2147483647 - p_quantity then
    raise exception 'Inventory quantity exceeds supported integer range'
      using errcode = '22003';
  end if;

  update public.purchase_order_lines
     set received_quantity = received_quantity + p_quantity
   where id = p_purchase_order_line_id and owner_id = v_owner_id;

  update public.parts_inventory
     set quantity = quantity + p_quantity
   where id = v_part_id and owner_id = v_owner_id;

  insert into public.inventory_movements (
    owner_id, part_id, movement_type, quantity, note, created_by
  ) values (
    v_owner_id, v_part_id, 'in', p_quantity,
    'Purchase order receipt ' || v_order_id::text, v_owner_id
  );

  insert into public.purchase_order_receipts (
    owner_id, purchase_order_id, purchase_order_line_id,
    part_id, quantity, received_by
  ) values (
    v_owner_id, v_order_id, p_purchase_order_line_id,
    v_part_id, p_quantity, v_owner_id
  ) returning id into v_receipt_id;

  select bool_and(l.received_quantity = l.quantity)
    into v_all_received
    from public.purchase_order_lines l
   where l.purchase_order_id = v_order_id and l.owner_id = v_owner_id;

  update public.purchase_orders
     set status = case when coalesce(v_all_received, false)
                       then 'received' else 'partially_received' end,
         updated_at = now()
   where id = v_order_id and owner_id = v_owner_id;

  return v_receipt_id;
end;
$$;

revoke all on function private.receive_purchase_order_line(uuid, integer)
  from public, anon;
grant execute on function private.receive_purchase_order_line(uuid, integer)
  to authenticated;

create or replace function public.receive_purchase_order_line(
  p_purchase_order_line_id uuid,
  p_quantity integer
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.receive_purchase_order_line(
    p_purchase_order_line_id, p_quantity
  );
$$;
revoke all on function public.receive_purchase_order_line(uuid, integer)
  from public, anon;
grant execute on function public.receive_purchase_order_line(uuid, integer)
  to authenticated;

-- Creates an issued invoice after validating customer/work-order ownership.
-- The amount values are integer minor units; clients cannot set owner_id/status.
create or replace function private.create_workshop_invoice(
  p_customer_id uuid,
  p_work_order_id uuid,
  p_subtotal_minor bigint,
  p_tax_minor bigint,
  p_due_at timestamptz default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_id uuid := auth.uid();
  v_invoice_id uuid;
begin
  if v_owner_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_customer_id is null
     or p_subtotal_minor is null or p_subtotal_minor < 0
     or p_tax_minor is null or p_tax_minor < 0
     or (p_subtotal_minor = 0 and p_tax_minor = 0)
     or p_subtotal_minor > 9000000000000000 - p_tax_minor then
    raise exception 'Invalid invoice values' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.customers c
     where c.id = p_customer_id and c.owner_id = v_owner_id
  ) then
    raise exception 'Customer not found' using errcode = 'P0002';
  end if;
  if p_work_order_id is not null and not exists (
    select 1 from public.work_orders w
     where w.id = p_work_order_id
       and w.owner_id = v_owner_id
       and w.customer_id = p_customer_id
  ) then
    raise exception 'Work order does not belong to customer' using errcode = '23514';
  end if;

  insert into public.workshop_invoices (
    owner_id, customer_id, work_order_id, status,
    subtotal_minor, tax_minor, total_minor, due_at
  ) values (
    v_owner_id, p_customer_id, p_work_order_id, 'issued',
    p_subtotal_minor, p_tax_minor, p_subtotal_minor + p_tax_minor, p_due_at
  ) returning id into v_invoice_id;

  return v_invoice_id;
end;
$$;
revoke all on function private.create_workshop_invoice(uuid, uuid, bigint, bigint, timestamptz)
  from public, anon;
grant execute on function private.create_workshop_invoice(uuid, uuid, bigint, bigint, timestamptz)
  to authenticated;

create or replace function public.create_workshop_invoice(
  p_customer_id uuid,
  p_work_order_id uuid,
  p_subtotal_minor bigint,
  p_tax_minor bigint,
  p_due_at timestamptz default null
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.create_workshop_invoice(
    p_customer_id, p_work_order_id, p_subtotal_minor, p_tax_minor, p_due_at
  );
$$;
revoke all on function public.create_workshop_invoice(uuid, uuid, bigint, bigint, timestamptz)
  from public, anon;
grant execute on function public.create_workshop_invoice(uuid, uuid, bigint, bigint, timestamptz)
  to authenticated;

-- Reconcile overdue state on demand for the authenticated owner's invoices.
-- This is safe to call before listing invoices; payment RPCs still accept overdue
-- invoices and derive paid/partially_paid after a successful payment.
create or replace function private.refresh_overdue_workshop_invoices()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_id uuid := auth.uid();
  v_updated integer;
begin
  if v_owner_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  update public.workshop_invoices
     set status = 'overdue'
   where owner_id = v_owner_id
     and due_at is not null
     and due_at < now()
     and status in ('issued', 'partially_paid');

  get diagnostics v_updated = row_count;
  return v_updated;
end;
$$;
revoke all on function private.refresh_overdue_workshop_invoices() from public, anon;
grant execute on function private.refresh_overdue_workshop_invoices() to authenticated;

create or replace function public.refresh_overdue_workshop_invoices()
returns integer
language sql
security invoker
set search_path = ''
as $$
  select private.refresh_overdue_workshop_invoices();
$$;
revoke all on function public.refresh_overdue_workshop_invoices() from public, anon;
grant execute on function public.refresh_overdue_workshop_invoices() to authenticated;

-- Locks the invoice, rejects draft/void invoices and overpayments, inserts
-- the payment, then derives paid/partially_paid status atomically.
create or replace function private.record_invoice_payment(
  p_invoice_id uuid,
  p_amount_minor bigint,
  p_method text,
  p_reference text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_id uuid := auth.uid();
  v_total bigint;
  v_status text;
  v_paid numeric;
  v_payment_id uuid;
begin
  if v_owner_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_amount_minor is null or p_amount_minor <= 0 then
    raise exception 'Payment amount must be positive' using errcode = '22023';
  end if;
  if p_method is null or length(trim(p_method)) not between 1 and 40
     or length(coalesce(p_reference, '')) > 120 then
    raise exception 'Invalid payment method or reference' using errcode = '22023';
  end if;

  select i.total_minor, i.status into v_total, v_status
    from public.workshop_invoices i
   where i.id = p_invoice_id and i.owner_id = v_owner_id
   for update;

  if not found then
    raise exception 'Invoice not found' using errcode = 'P0002';
  end if;
  -- Fail closed: only issued, overdue, and partially paid invoices
  -- may accept a new payment. Unknown/future statuses require explicit review.
  if v_status not in ('issued', 'overdue', 'partially_paid') then
    raise exception 'Invoice cannot accept payments in its current status'
      using errcode = '22023';
  end if;
  if v_total is null or v_total <= 0 then
    raise exception 'Invoice total must be positive' using errcode = '23514';
  end if;

  select coalesce(sum(p.amount_minor), 0) into v_paid
    from public.invoice_payments p
   where p.invoice_id = p_invoice_id and p.owner_id = v_owner_id;

  -- SUM returns numeric; keep the addition numeric too so a maliciously
  -- large historical ledger cannot overflow bigint before the balance check.
  if v_paid + p_amount_minor::numeric > v_total::numeric then
    raise exception 'Payment exceeds invoice balance' using errcode = '23514';
  end if;

  insert into public.invoice_payments (
    owner_id, invoice_id, amount_minor, method, reference
  ) values (
    v_owner_id, p_invoice_id, p_amount_minor, trim(p_method),
    nullif(trim(coalesce(p_reference, '')), '')
  ) returning id into v_payment_id;

  update public.workshop_invoices
     set status = case when v_paid + p_amount_minor::numeric = v_total::numeric
                       then 'paid' else 'partially_paid' end
   where id = p_invoice_id and owner_id = v_owner_id;

  return v_payment_id;
end;
$$;

revoke all on function private.record_invoice_payment(uuid, bigint, text, text)
  from public, anon;
grant execute on function private.record_invoice_payment(uuid, bigint, text, text)
  to authenticated;

create or replace function public.record_invoice_payment(
  p_invoice_id uuid,
  p_amount_minor bigint,
  p_method text,
  p_reference text default null
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.record_invoice_payment(
    p_invoice_id, p_amount_minor, p_method, p_reference
  );
$$;
revoke all on function public.record_invoice_payment(uuid, bigint, text, text)
  from public, anon;
grant execute on function public.record_invoice_payment(uuid, bigint, text, text)
  to authenticated;

-- Deployment checklist:
-- 1. Verify all referenced composite unique keys and columns in finalized migrations.
-- 2. Test concurrent receipts against the same line and concurrent payments
--    against the same invoice using separate authenticated sessions.
-- 3. Test unauthenticated calls and cross-owner UUIDs are rejected.
-- 4. Verify rollback leaves stock, ledger, receipt history and invoice totals unchanged.
-- 5. Apply only to the dedicated TECHNICIAN AI Supabase project after approval.


-- Link inventory consumption to the repair order that used the part.
-- The ledger remains append-only to clients; only this atomic RPC may issue
-- stock against a work order.
alter table public.inventory_movements
  add column if not exists work_order_id uuid;

do $$
begin
  if not exists (
    select 1 from pg_constraint
     where conname = 'inventory_movements_work_order_owner_fk'
       and conrelid = 'public.inventory_movements'::regclass
  ) then
    alter table public.inventory_movements
      add constraint inventory_movements_work_order_owner_fk
      foreign key (work_order_id, owner_id)
      references public.work_orders (id, owner_id)
      on delete restrict;
  end if;
end;
$$;

create index if not exists inventory_movements_work_order_idx
  on public.inventory_movements (work_order_id, created_at desc)
  where work_order_id is not null;

create or replace function private.issue_part_to_work_order(
  p_work_order_id uuid,
  p_part_id uuid,
  p_quantity integer,
  p_note text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_id uuid := auth.uid();
  v_order_status text;
  v_current_quantity integer;
  v_movement_id uuid;
  v_note text;
begin
  if v_owner_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_quantity is null or p_quantity <= 0 then
    raise exception 'Quantity must be greater than zero' using errcode = '22023';
  end if;
  if length(trim(coalesce(p_note, ''))) > 500 then
    raise exception 'Movement note is too long' using errcode = '22023';
  end if;

  select w.status into v_order_status
    from public.work_orders w
   where w.id = p_work_order_id
     and w.owner_id = v_owner_id
   for update;

  if not found then
    raise exception 'Work order not found' using errcode = 'P0002';
  end if;
  if v_order_status in ('delivered', 'cancelled') then
    raise exception 'Cannot issue parts to a closed work order' using errcode = '23514';
  end if;

  select p.quantity into v_current_quantity
    from public.parts_inventory p
   where p.id = p_part_id
     and p.owner_id = v_owner_id
   for update;

  if not found then
    raise exception 'Inventory item not found' using errcode = 'P0002';
  end if;
  if v_current_quantity < p_quantity then
    raise exception 'Insufficient stock' using errcode = '23514';
  end if;

  update public.parts_inventory
     set quantity = quantity - p_quantity
   where id = p_part_id and owner_id = v_owner_id;

  v_note := concat(
    'Work order ', p_work_order_id::text,
    case when nullif(trim(coalesce(p_note, '')), '') is null
      then '' else ': ' || trim(p_note) end
  );

  insert into public.inventory_movements (
    owner_id, part_id, movement_type, quantity, note, created_by, work_order_id
  ) values (
    v_owner_id, p_part_id, 'out', p_quantity, v_note, v_owner_id, p_work_order_id
  ) returning id into v_movement_id;

  return v_movement_id;
end;
$$;
revoke all on function private.issue_part_to_work_order(uuid, uuid, integer, text)
  from public, anon;
grant execute on function private.issue_part_to_work_order(uuid, uuid, integer, text)
  to authenticated;

create or replace function public.issue_part_to_work_order(
  p_work_order_id uuid,
  p_part_id uuid,
  p_quantity integer,
  p_note text default null
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.issue_part_to_work_order(
    p_work_order_id, p_part_id, p_quantity, p_note
  );
$$;
revoke all on function public.issue_part_to_work_order(uuid, uuid, integer, text)
  from public, anon;
grant execute on function public.issue_part_to_work_order(uuid, uuid, integer, text)
  to authenticated;



-- Trusted month/range financial aggregation. The client never calculates
-- accounting totals from partial pages; this RPC scopes every source row to
-- auth.uid() and returns a single server-derived summary.
create or replace function private.get_workshop_financial_summary(
  p_from timestamptz,
  p_to timestamptz
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_id uuid := auth.uid();
  v_invoiced numeric;
  v_received numeric;
  v_outstanding numeric;
  v_expenses numeric;
begin
  if v_owner_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_from is null or p_to is null or p_from >= p_to
     or p_to - p_from > interval '400 days' then
    raise exception 'Invalid financial reporting period' using errcode = '22023';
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
       and ip.owner_id = v_owner_id
  ) p on true
  where i.owner_id = v_owner_id
    and i.issued_at >= p_from
    and i.issued_at < p_to
    and i.status <> 'void';

  select coalesce(sum(ip.amount_minor), 0)
    into v_received
    from public.invoice_payments ip
   where ip.owner_id = v_owner_id
     and ip.paid_at >= p_from
     and ip.paid_at < p_to;

  select coalesce(sum(e.amount_minor), 0)
    into v_expenses
    from public.workshop_expenses e
   where e.owner_id = v_owner_id
     and e.spent_at >= p_from
     and e.spent_at < p_to;

  -- Keep aggregate arithmetic in numeric and bound the response deliberately.
  -- Casting SUM(...) to bigint inside the query can overflow before validation.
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
revoke all on function private.get_workshop_financial_summary(timestamptz, timestamptz)
  from public, anon;
grant execute on function private.get_workshop_financial_summary(timestamptz, timestamptz)
  to authenticated;

create or replace function public.get_workshop_financial_summary(
  p_from timestamptz,
  p_to timestamptz
)
returns jsonb
language sql
security invoker
set search_path = ''
as $$
  select private.get_workshop_financial_summary(p_from, p_to);
$$;
revoke all on function public.get_workshop_financial_summary(timestamptz, timestamptz)
  from public, anon;
grant execute on function public.get_workshop_financial_summary(timestamptz, timestamptz)
  to authenticated;



-- Records a workshop expense through a trusted server-side boundary.
-- The caller cannot spoof owner_id; supplier ownership is checked in the same
-- transaction as the insert. Expenses are immutable through the client API.
create or replace function private.create_workshop_expense(
  p_category text,
  p_description text,
  p_amount_minor bigint,
  p_supplier_id uuid default null,
  p_reference text default null,
  p_spent_at timestamptz default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_id uuid := auth.uid();
  v_expense_id uuid;
begin
  if v_owner_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_category is null or length(trim(p_category)) not between 1 and 80
     or p_description is null or length(trim(p_description)) not between 1 and 500
     or p_amount_minor is null or p_amount_minor <= 0
     or length(trim(coalesce(p_reference, ''))) > 120 then
    raise exception 'Invalid expense details' using errcode = '22023';
  end if;
  if p_supplier_id is not null and not exists (
    select 1 from public.workshop_suppliers s
     where s.id = p_supplier_id and s.owner_id = v_owner_id
  ) then
    raise exception 'Supplier not found' using errcode = 'P0002';
  end if;

  insert into public.workshop_expenses (
    owner_id, category, description, amount_minor,
    supplier_id, reference, spent_at
  ) values (
    v_owner_id, trim(p_category), trim(p_description), p_amount_minor,
    p_supplier_id, nullif(trim(coalesce(p_reference, '')), ''),
    coalesce(p_spent_at, now())
  ) returning id into v_expense_id;

  return v_expense_id;
end;
$$;
revoke all on function private.create_workshop_expense(text, text, bigint, uuid, text, timestamptz)
  from public, anon;
grant execute on function private.create_workshop_expense(text, text, bigint, uuid, text, timestamptz)
  to authenticated;

create or replace function public.create_workshop_expense(
  p_category text,
  p_description text,
  p_amount_minor bigint,
  p_supplier_id uuid default null,
  p_reference text default null,
  p_spent_at timestamptz default null
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.create_workshop_expense(
    p_category, p_description, p_amount_minor,
    p_supplier_id, p_reference, p_spent_at
  );
$$;
revoke all on function public.create_workshop_expense(text, text, bigint, uuid, text, timestamptz)
  from public, anon;
grant execute on function public.create_workshop_expense(text, text, bigint, uuid, text, timestamptz)
  to authenticated;
