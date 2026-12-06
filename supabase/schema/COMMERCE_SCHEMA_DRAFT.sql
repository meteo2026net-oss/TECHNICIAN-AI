-- DESIGN DRAFT ONLY — NOT A MIGRATION; NOT APPLIED TO A DATABASE.
-- Commerce tables use the current single-owner workshop model. A future
-- organization/branch migration must add organization_id and branch_id,
-- then replace owner-only policies with membership/branch authorization.
--
-- Before production: split into ordered migrations, review constraints and
-- grants, add trusted atomic posting/receipt RPCs, and run RLS allow/deny tests.

create table if not exists public.workshop_suppliers (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 180),
  phone text,
  email text,
  tax_number text,
  notes text,
  created_at timestamptz not null default now(),
  unique (id, owner_id)
);
create index if not exists workshop_suppliers_owner_name_idx
  on public.workshop_suppliers (owner_id, name);

create table if not exists public.purchase_orders (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  supplier_id uuid not null,
  reference text,
  status text not null default 'draft'
    check (status in ('draft', 'submitted', 'partially_received', 'received', 'cancelled')),
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, owner_id),
  foreign key (supplier_id, owner_id)
    references public.workshop_suppliers(id, owner_id) on delete restrict
);
create index if not exists purchase_orders_owner_created_idx
  on public.purchase_orders (owner_id, created_at desc);
create index if not exists purchase_orders_supplier_owner_idx
  on public.purchase_orders (supplier_id, owner_id);

create table if not exists public.purchase_order_lines (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  purchase_order_id uuid not null,
  part_id uuid not null,
  description text not null check (length(trim(description)) between 1 and 240),
  quantity integer not null check (quantity > 0),
  received_quantity integer not null default 0
    check (received_quantity >= 0 and received_quantity <= quantity),
  unit_cost_minor bigint not null check (unit_cost_minor >= 0),
  created_at timestamptz not null default now(),
  unique (id, owner_id),
  foreign key (purchase_order_id, owner_id)
    references public.purchase_orders(id, owner_id) on delete cascade,
  foreign key (part_id, owner_id)
    references public.parts_inventory(id, owner_id) on delete restrict
);
create index if not exists purchase_order_lines_order_idx
  on public.purchase_order_lines (purchase_order_id, created_at);
create index if not exists purchase_order_lines_order_owner_idx
  on public.purchase_order_lines (purchase_order_id, owner_id);
create index if not exists purchase_order_lines_part_owner_idx
  on public.purchase_order_lines (part_id, owner_id);

create table if not exists public.workshop_invoices (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  customer_id uuid not null,
  work_order_id uuid,
  status text not null default 'issued'
    check (status in ('draft', 'issued', 'partially_paid', 'paid', 'void', 'overdue')),
  subtotal_minor bigint not null check (subtotal_minor >= 0),
  tax_minor bigint not null check (tax_minor >= 0),
  total_minor bigint not null check (total_minor >= 0),
  issued_at timestamptz not null default now(),
  due_at timestamptz,
  created_at timestamptz not null default now(),
  unique (id, owner_id),
  check (subtotal_minor + tax_minor = total_minor),
  foreign key (customer_id, owner_id)
    references public.customers(id, owner_id) on delete restrict,
  foreign key (work_order_id, owner_id)
    references public.work_orders(id, owner_id) on delete restrict
);
create index if not exists workshop_invoices_owner_issued_idx
  on public.workshop_invoices (owner_id, issued_at desc);
create index if not exists workshop_invoices_customer_owner_idx
  on public.workshop_invoices (customer_id, owner_id);
create index if not exists workshop_invoices_work_order_owner_idx
  on public.workshop_invoices (work_order_id, owner_id)
  where work_order_id is not null;

create table if not exists public.invoice_payments (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  invoice_id uuid not null,
  amount_minor bigint not null check (amount_minor > 0),
  method text not null check (length(trim(method)) between 1 and 40),
  reference text,
  paid_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  foreign key (invoice_id, owner_id)
    references public.workshop_invoices(id, owner_id) on delete restrict
);
create index if not exists invoice_payments_invoice_paid_idx
  on public.invoice_payments (invoice_id, owner_id, paid_at desc);
create index if not exists invoice_payments_owner_paid_idx
  on public.invoice_payments (owner_id, paid_at desc);

create table if not exists public.workshop_expenses (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  category text not null check (length(trim(category)) between 1 and 80),
  description text not null check (length(trim(description)) between 1 and 500),
  amount_minor bigint not null check (amount_minor > 0),
  supplier_id uuid,
  reference text,
  spent_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  foreign key (supplier_id, owner_id)
    references public.workshop_suppliers(id, owner_id) on delete restrict
);
create index if not exists workshop_expenses_owner_spent_idx
  on public.workshop_expenses (owner_id, spent_at desc);
create index if not exists workshop_expenses_supplier_owner_idx
  on public.workshop_expenses (supplier_id, owner_id)
  where supplier_id is not null;

alter table public.workshop_suppliers enable row level security;
alter table public.purchase_orders enable row level security;
alter table public.purchase_order_lines enable row level security;
alter table public.workshop_invoices enable row level security;
alter table public.invoice_payments enable row level security;
alter table public.workshop_expenses enable row level security;

grant select, insert, update, delete on public.workshop_suppliers to authenticated;
grant select on public.purchase_orders to authenticated;
grant insert (owner_id, supplier_id, reference, notes)
  on public.purchase_orders to authenticated;
grant select on public.purchase_order_lines to authenticated;
grant insert (
  owner_id, purchase_order_id, part_id, description, quantity, unit_cost_minor
) on public.purchase_order_lines to authenticated;
grant select on public.workshop_invoices to authenticated;
grant insert (
  owner_id, customer_id, work_order_id, subtotal_minor, tax_minor, total_minor, due_at
) on public.workshop_invoices to authenticated;
grant select on public.invoice_payments to authenticated;
grant insert (owner_id, invoice_id, amount_minor, method, reference)
  on public.invoice_payments to authenticated;
grant select on public.workshop_expenses to authenticated;
grant insert (
  owner_id, category, description, amount_minor, supplier_id, reference
) on public.workshop_expenses to authenticated;

create policy workshop_suppliers_owner_all on public.workshop_suppliers
  for all to authenticated
  using ((select auth.uid()) = owner_id)
  with check ((select auth.uid()) = owner_id);

create policy purchase_orders_owner_all on public.purchase_orders
  for all to authenticated
  using ((select auth.uid()) = owner_id)
  with check (
    (select auth.uid()) = owner_id
    and exists (
      select 1 from public.workshop_suppliers s
      where s.id = purchase_orders.supplier_id
        and s.owner_id = purchase_orders.owner_id
    )
  );

create policy purchase_order_lines_owner_all on public.purchase_order_lines
  for all to authenticated
  using ((select auth.uid()) = owner_id)
  with check (
    (select auth.uid()) = owner_id
    and exists (
      select 1 from public.purchase_orders po
      where po.id = purchase_order_lines.purchase_order_id
        and po.owner_id = purchase_order_lines.owner_id
    )
    and exists (
      select 1 from public.parts_inventory p
      where p.id = purchase_order_lines.part_id
        and p.owner_id = purchase_order_lines.owner_id
    )
  );

create policy workshop_invoices_owner_select on public.workshop_invoices
  for select to authenticated
  using ((select auth.uid()) = owner_id);
create policy workshop_invoices_owner_insert on public.workshop_invoices
  for insert to authenticated
  with check (
    (select auth.uid()) = owner_id
    and exists (
      select 1 from public.customers c
      where c.id = workshop_invoices.customer_id
        and c.owner_id = workshop_invoices.owner_id
    )
    and (
      work_order_id is null
      or exists (
        select 1 from public.work_orders w
        where w.id = workshop_invoices.work_order_id
          and w.owner_id = workshop_invoices.owner_id
          and w.customer_id = workshop_invoices.customer_id
      )
    )
  );

create policy invoice_payments_owner_select on public.invoice_payments
  for select to authenticated
  using ((select auth.uid()) = owner_id);
create policy invoice_payments_owner_insert on public.invoice_payments
  for insert to authenticated
  with check (
    (select auth.uid()) = owner_id
    and exists (
      select 1 from public.workshop_invoices i
      where i.id = invoice_payments.invoice_id
        and i.owner_id = invoice_payments.owner_id
        and i.status not in ('draft', 'void')
    )
  );

create policy workshop_expenses_owner_select on public.workshop_expenses
  for select to authenticated
  using ((select auth.uid()) = owner_id);
create policy workshop_expenses_owner_insert on public.workshop_expenses
  for insert to authenticated
  with check (
    (select auth.uid()) = owner_id
    and (
      supplier_id is null
      or exists (
        select 1 from public.workshop_suppliers s
        where s.id = workshop_expenses.supplier_id
          and s.owner_id = workshop_expenses.owner_id
      )
    )
  );

-- Important limitations of this draft:
-- 1. Payment insertion does not yet recalculate invoice status or enforce that
--    cumulative payments do not exceed the invoice total. Production must use
--    an atomic private RPC that locks the invoice, validates the amount, writes
--    the payment, and derives status in one transaction.
-- 2. Purchase receipt must use an atomic private RPC to lock the order/line,
--    update received_quantity, update stock, append inventory_movements, and
--    derive the order status in one transaction.
-- 3. Financial reports must aggregate trusted server-side records; client-side
--    previews are informational only.
-- 4. Organization/branch scoping and staff permissions are not included here.
-- 5. This file is a reviewed design draft, not executable deployment evidence.
