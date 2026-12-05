-- DESIGN DRAFT ONLY.
-- This file is not a Supabase migration and has NOT been applied to a database.
-- Generate a migration with: supabase migration new workshop_core
-- Review it, apply it to a dedicated TECHNICIAN AI Supabase project,
-- then run RLS allow/deny tests before using the mobile repository.

create table if not exists public.customers (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 160),
  phone text,
  email text,
  notes text,
  created_at timestamptz not null default now(),
  unique (id, owner_id)
);

create index if not exists customers_owner_created_idx
  on public.customers (owner_id, created_at desc);

create table if not exists public.work_orders (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  customer_id uuid not null,
  title text not null check (length(trim(title)) between 1 and 180),
  description text,
  status text not null default 'received'
    check (status in (
      'received', 'diagnosing', 'awaiting_approval',
      'awaiting_part', 'in_progress', 'ready',
      'delivered', 'cancelled'
    )),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint work_orders_customer_owner_fk
    foreign key (customer_id, owner_id)
    references public.customers (id, owner_id)
    on delete restrict
);

create index if not exists work_orders_owner_created_idx
  on public.work_orders (owner_id, created_at desc);

create table if not exists public.parts_inventory (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  sku text,
  name text not null check (length(trim(name)) between 1 and 180),
  quantity integer not null default 0 check (quantity >= 0),
  reorder_level integer not null default 0 check (reorder_level >= 0),
  created_at timestamptz not null default now(),
  unique (id, owner_id)
);

create index if not exists parts_inventory_owner_name_idx
  on public.parts_inventory (owner_id, name);

alter table public.customers enable row level security;
alter table public.work_orders enable row level security;
alter table public.parts_inventory enable row level security;

grant select, insert, update, delete
  on public.customers, public.work_orders
  to authenticated;

grant select, insert, delete
  on public.parts_inventory
  to authenticated;

-- Stock quantity is deliberately not client-updatable.
-- A future inventory ledger/RPC must perform atomic stock movements.
grant update (sku, name, reorder_level)
  on public.parts_inventory
  to authenticated;

create policy "customers_owner_select" on public.customers
  for select to authenticated
  using ((select auth.uid()) = owner_id);

create policy "customers_owner_insert" on public.customers
  for insert to authenticated
  with check ((select auth.uid()) = owner_id);

create policy "customers_owner_update" on public.customers
  for update to authenticated
  using ((select auth.uid()) = owner_id)
  with check ((select auth.uid()) = owner_id);

create policy "customers_owner_delete" on public.customers
  for delete to authenticated
  using ((select auth.uid()) = owner_id);

create policy "work_orders_owner_select" on public.work_orders
  for select to authenticated
  using ((select auth.uid()) = owner_id);

create policy "work_orders_owner_insert" on public.work_orders
  for insert to authenticated
  with check (
    (select auth.uid()) = owner_id
    and exists (
      select 1 from public.customers c
      where c.id = work_orders.customer_id
        and c.owner_id = work_orders.owner_id
    )
  );

create policy "work_orders_owner_update" on public.work_orders
  for update to authenticated
  using ((select auth.uid()) = owner_id)
  with check (
    (select auth.uid()) = owner_id
    and exists (
      select 1 from public.customers c
      where c.id = customer_id and c.owner_id = owner_id
    )
  );

create policy "work_orders_owner_delete" on public.work_orders
  for delete to authenticated
  using ((select auth.uid()) = owner_id);

create policy "parts_owner_select" on public.parts_inventory
  for select to authenticated
  using ((select auth.uid()) = owner_id);

create policy "parts_owner_insert" on public.parts_inventory
  for insert to authenticated
  with check ((select auth.uid()) = owner_id);

create policy "parts_owner_update" on public.parts_inventory
  for update to authenticated
  using ((select auth.uid()) = owner_id)
  with check ((select auth.uid()) = owner_id);

create policy "parts_owner_delete" on public.parts_inventory
  for delete to authenticated
  using ((select auth.uid()) = owner_id);


-- Customer-owned equipment register.
create table if not exists public.customer_devices (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  customer_id uuid not null,
  device_type text not null check (length(trim(device_type)) between 1 and 100),
  brand text not null check (length(trim(brand)) between 1 and 100),
  model text not null check (length(trim(model)) between 1 and 120),
  serial_number text,
  notes text,
  created_at timestamptz not null default now(),
  unique (id, owner_id),
  constraint customer_devices_customer_owner_fk
    foreign key (customer_id, owner_id)
    references public.customers (id, owner_id)
    on delete restrict
);

create index if not exists customer_devices_owner_created_idx
  on public.customer_devices (owner_id, created_at desc);

alter table public.customer_devices enable row level security;
grant select, insert, update, delete on public.customer_devices to authenticated;

create policy "customer_devices_owner_select" on public.customer_devices
  for select to authenticated
  using ((select auth.uid()) = owner_id);

create policy "customer_devices_owner_insert" on public.customer_devices
  for insert to authenticated
  with check (
    (select auth.uid()) = owner_id
    and exists (
      select 1 from public.customers c
      where c.id = customer_devices.customer_id
        and c.owner_id = customer_devices.owner_id
    )
  );

create policy "customer_devices_owner_update" on public.customer_devices
  for update to authenticated
  using ((select auth.uid()) = owner_id)
  with check (
    (select auth.uid()) = owner_id
    and exists (
      select 1 from public.customers c
      where c.id = customer_devices.customer_id
        and c.owner_id = customer_devices.owner_id
    )
  );

create policy "customer_devices_owner_delete" on public.customer_devices
  for delete to authenticated
  using ((select auth.uid()) = owner_id);
