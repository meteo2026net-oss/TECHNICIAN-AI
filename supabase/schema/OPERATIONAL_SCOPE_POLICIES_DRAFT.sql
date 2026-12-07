-- DESIGN DRAFT ONLY — NOT A MIGRATION; APPLY AFTER ORGANIZATION BACKFILL.
-- Replace permissive owner-only operational policies with organization/branch
-- membership policies. The client-selected scope is never trusted by itself:
-- every policy calls private predicates that re-check auth.uid(), membership,
-- role and branch assignment in PostgreSQL.
--
-- Transactional writes are delegated to the matching branch-scoped RPCs in
-- OPERATIONAL_SCOPE_RPCS_DRAFT.sql. Those SECURITY DEFINER functions validate
-- auth.uid(), role, active membership and branch assignment inside PostgreSQL.
-- Tables without an explicit direct-write policy remain RPC-only.

begin;

-- RLS is already enabled by the base schema; repeat explicitly so this
-- transition draft is self-auditing and cannot silently omit a protected table.
alter table public.customers enable row level security;
alter table public.work_orders enable row level security;
alter table public.work_order_status_history enable row level security;
alter table public.customer_devices enable row level security;
alter table public.parts_inventory enable row level security;
alter table public.inventory_movements enable row level security;
alter table public.workshop_suppliers enable row level security;
alter table public.purchase_orders enable row level security;
alter table public.purchase_order_lines enable row level security;
alter table public.purchase_order_receipts enable row level security;
alter table public.workshop_invoices enable row level security;
alter table public.invoice_payments enable row level security;
alter table public.workshop_expenses enable row level security;

-- Remove every known owner-based policy. PostgreSQL ORs permissive policies,
-- so leaving even one broad legacy policy would defeat the scoped policy.
drop policy if exists "customers_owner_select" on public.customers;
drop policy if exists "customers_owner_insert" on public.customers;
drop policy if exists "customers_owner_update" on public.customers;
drop policy if exists "customers_owner_delete" on public.customers;
drop policy if exists "work_orders_owner_select" on public.work_orders;
drop policy if exists "work_orders_owner_insert" on public.work_orders;
drop policy if exists "work_orders_owner_delete" on public.work_orders;
drop policy if exists "parts_owner_select" on public.parts_inventory;
drop policy if exists "parts_owner_update" on public.parts_inventory;
drop policy if exists "parts_owner_delete" on public.parts_inventory;
drop policy if exists "customer_devices_owner_select" on public.customer_devices;
drop policy if exists "customer_devices_owner_insert" on public.customer_devices;
drop policy if exists "customer_devices_owner_update" on public.customer_devices;
drop policy if exists "customer_devices_owner_delete" on public.customer_devices;
drop policy if exists "work_order_status_history_owner_read" on public.work_order_status_history;
drop policy if exists "inventory_movements_owner_select" on public.inventory_movements;
drop policy if exists workshop_suppliers_owner_all on public.workshop_suppliers;
drop policy if exists purchase_orders_owner_all on public.purchase_orders;
drop policy if exists purchase_order_lines_owner_all on public.purchase_order_lines;
drop policy if exists workshop_invoices_owner_select on public.workshop_invoices;
drop policy if exists workshop_invoices_owner_insert on public.workshop_invoices;
drop policy if exists invoice_payments_owner_select on public.invoice_payments;
drop policy if exists invoice_payments_owner_insert on public.invoice_payments;
drop policy if exists workshop_expenses_owner_select on public.workshop_expenses;
drop policy if exists purchase_order_receipts_owner_read on public.purchase_order_receipts;

-- All operational rows are readable only inside an active, assigned scope.
create policy customers_scope_read on public.customers
  for select to authenticated
  using (private.can_access_org_branch(organization_id, branch_id));

create policy work_orders_scope_read on public.work_orders
  for select to authenticated
  using (private.can_access_org_branch(organization_id, branch_id));

create policy work_order_history_scope_read on public.work_order_status_history
  for select to authenticated
  using (private.can_access_org_branch(organization_id, branch_id));

create policy customer_devices_scope_read on public.customer_devices
  for select to authenticated
  using (private.can_access_org_branch(organization_id, branch_id));

create policy parts_inventory_scope_read on public.parts_inventory
  for select to authenticated
  using (private.can_access_org_branch(organization_id, branch_id));

create policy inventory_movements_scope_read on public.inventory_movements
  for select to authenticated
  using (private.can_access_org_branch(organization_id, branch_id));

create policy suppliers_scope_read on public.workshop_suppliers
  for select to authenticated
  using (private.can_access_org_branch(organization_id, branch_id));

create policy purchase_orders_scope_read on public.purchase_orders
  for select to authenticated
  using (private.can_access_org_branch(organization_id, branch_id));

create policy purchase_order_lines_scope_read on public.purchase_order_lines
  for select to authenticated
  using (private.can_access_org_branch(organization_id, branch_id));

create policy purchase_order_receipts_scope_read on public.purchase_order_receipts
  for select to authenticated
  using (private.can_access_org_branch(organization_id, branch_id));

create policy invoices_scope_read on public.workshop_invoices
  for select to authenticated
  using (private.can_access_org_branch(organization_id, branch_id));

create policy invoice_payments_scope_read on public.invoice_payments
  for select to authenticated
  using (private.can_access_org_branch(organization_id, branch_id));

create policy expenses_scope_read on public.workshop_expenses
  for select to authenticated
  using (private.can_access_org_branch(organization_id, branch_id));

-- Operational intake is allowed to technicians and above, but not viewers or
-- accountants. The predicate also requires the actor's branch assignment.
create policy customers_scope_insert on public.customers
  for insert to authenticated
  with check (
    owner_id = (select auth.uid())
    and private.can_access_org_branch(
      organization_id, branch_id,
      array['owner','admin','manager','technician']::text[]
    )
  );
create policy customers_scope_update on public.customers
  for update to authenticated
  using (private.can_access_org_branch(
    organization_id, branch_id,
    array['owner','admin','manager','technician']::text[]
  ))
  with check (
    owner_id = (select auth.uid())
    and private.can_access_org_branch(
      organization_id, branch_id,
      array['owner','admin','manager','technician']::text[]
    )
  );
create policy customers_scope_delete on public.customers
  for delete to authenticated
  using (private.can_manage_org_branch(organization_id, branch_id));

create policy work_orders_scope_insert on public.work_orders
  for insert to authenticated
  with check (
    owner_id = (select auth.uid())
    and private.can_access_org_branch(
      organization_id, branch_id,
      array['owner','admin','manager','technician']::text[]
    )
  );
create policy work_orders_scope_delete on public.work_orders
  for delete to authenticated
  using (private.can_manage_org_branch(organization_id, branch_id));

create policy devices_scope_insert on public.customer_devices
  for insert to authenticated
  with check (
    owner_id = (select auth.uid())
    and private.can_access_org_branch(
      organization_id, branch_id,
      array['owner','admin','manager','technician']::text[]
    )
  );
create policy devices_scope_update on public.customer_devices
  for update to authenticated
  using (private.can_access_org_branch(
    organization_id, branch_id,
    array['owner','admin','manager','technician']::text[]
  ))
  with check (
    owner_id = (select auth.uid())
    and private.can_access_org_branch(
      organization_id, branch_id,
      array['owner','admin','manager','technician']::text[]
    )
  );
create policy devices_scope_delete on public.customer_devices
  for delete to authenticated
  using (private.can_manage_org_branch(organization_id, branch_id));

-- Inventory quantities and movement history remain server-controlled.
create policy parts_inventory_scope_update on public.parts_inventory
  for update to authenticated
  using (private.can_manage_org_branch(organization_id, branch_id))
  with check (
    owner_id = (select auth.uid())
    and private.can_manage_org_branch(organization_id, branch_id)
  );
create policy parts_inventory_scope_delete on public.parts_inventory
  for delete to authenticated
  using (private.can_manage_org_branch(organization_id, branch_id));

-- Supplier maintenance is available to managers and accounting staff. The
-- current create_supplier RPC still uses owner_id; direct grant/policy governs
-- the existing table CRUD surface until that RPC is made scope-aware.
create policy suppliers_scope_insert on public.workshop_suppliers
  for insert to authenticated
  with check (
    owner_id = (select auth.uid())
    and private.can_access_org_branch(
      organization_id, branch_id,
      array['owner','admin','manager','accountant']::text[]
    )
  );
create policy suppliers_scope_update on public.workshop_suppliers
  for update to authenticated
  using (private.can_access_org_branch(
    organization_id, branch_id,
    array['owner','admin','manager','accountant']::text[]
  ))
  with check (
    owner_id = (select auth.uid())
    and private.can_access_org_branch(
      organization_id, branch_id,
      array['owner','admin','manager','accountant']::text[]
    )
  );
create policy suppliers_scope_delete on public.workshop_suppliers
  for delete to authenticated
  using (private.can_manage_org_branch(organization_id, branch_id));

-- Purchase orders, receipts, invoices, payments, stock movements and expenses
-- remain RPC-only for state changes. Their scoped RPC counterparts validate
-- role and branch membership, and are exercised by the PostgreSQL integration
-- suite; do not add direct table-write policies as a shortcut.

commit;
