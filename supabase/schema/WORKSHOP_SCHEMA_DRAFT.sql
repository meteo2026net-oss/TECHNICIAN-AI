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

grant select, delete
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


-- Auditable inventory ledger. Clients may read movements but cannot insert,
-- edit, or delete them directly. Stock changes go through the atomic RPC below.
create table if not exists public.inventory_movements (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  part_id uuid not null,
  movement_type text not null check (movement_type in ('in', 'out')),
  quantity integer not null check (quantity > 0),
  note text,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  constraint inventory_movements_part_owner_fk
    foreign key (part_id, owner_id)
    references public.parts_inventory (id, owner_id)
    on delete restrict
);

create index if not exists inventory_movements_owner_created_idx
  on public.inventory_movements (owner_id, created_at desc);
create index if not exists inventory_movements_part_created_idx
  on public.inventory_movements (part_id, created_at desc);

alter table public.inventory_movements enable row level security;
grant select on public.inventory_movements to authenticated;

create policy "inventory_movements_owner_select"
  on public.inventory_movements
  for select to authenticated
  using ((select auth.uid()) = owner_id);

-- SECURITY DEFINER is intentionally limited to this atomic operation:
-- it validates auth.uid(), verifies row ownership, locks the stock row,
-- prevents negative stock, then writes both balance and ledger atomically.
create or replace function public.record_inventory_movement(
  p_part_id uuid,
  p_movement_type text,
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
  v_current_quantity integer;
  v_movement_id uuid;
begin
  if v_owner_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  if p_movement_type is null or p_movement_type not in ('in', 'out') then
    raise exception 'Invalid movement type' using errcode = '22023';
  end if;

  if p_quantity is null or p_quantity <= 0 then
    raise exception 'Quantity must be greater than zero' using errcode = '22023';
  end if;

  select p.quantity
    into v_current_quantity
    from public.parts_inventory as p
   where p.id = p_part_id
     and p.owner_id = v_owner_id
   for update;

  if not found then
    raise exception 'Inventory item not found' using errcode = 'P0002';
  end if;

  if p_movement_type = 'out' and v_current_quantity < p_quantity then
    raise exception 'Insufficient stock' using errcode = '23514';
  end if;

  update public.parts_inventory
     set quantity = case
       when p_movement_type = 'in' then quantity + p_quantity
       else quantity - p_quantity
     end
   where id = p_part_id
     and owner_id = v_owner_id;

  insert into public.inventory_movements (
    owner_id, part_id, movement_type, quantity, note, created_by
  ) values (
    v_owner_id, p_part_id, p_movement_type, p_quantity,
    nullif(trim(coalesce(p_note, '')), ''), v_owner_id
  )
  returning id into v_movement_id;

  return v_movement_id;
end;
$$;

revoke all on function public.record_inventory_movement(uuid, text, integer, text)
  from public, anon;
grant execute on function public.record_inventory_movement(uuid, text, integer, text)
  to authenticated;


-- Create a part and record its opening balance atomically. Direct client INSERT
-- is not granted on parts_inventory, so opening stock cannot bypass the ledger.
create or replace function public.create_inventory_part(
  p_name text,
  p_quantity integer,
  p_reorder_level integer,
  p_sku text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_id uuid := auth.uid();
  v_part_id uuid;
begin
  if v_owner_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_name is null or length(trim(p_name)) not between 1 and 180 then
    raise exception 'Invalid part name' using errcode = '22023';
  end if;
  if p_quantity is null or p_quantity < 0
     or p_reorder_level is null or p_reorder_level < 0 then
    raise exception 'Quantities must not be negative' using errcode = '22023';
  end if;

  insert into public.parts_inventory (
    owner_id, name, quantity, reorder_level, sku
  ) values (
    v_owner_id, trim(p_name), 0, p_reorder_level,
    nullif(trim(coalesce(p_sku, '')), '')
  )
  returning id into v_part_id;

  if p_quantity > 0 then
    update public.parts_inventory
       set quantity = p_quantity
     where id = v_part_id and owner_id = v_owner_id;

    insert into public.inventory_movements (
      owner_id, part_id, movement_type, quantity, note, created_by
    ) values (
      v_owner_id, v_part_id, 'in', p_quantity, 'Opening balance', v_owner_id
    );
  end if;

  return v_part_id;
end;
$$;

revoke all on function public.create_inventory_part(text, integer, integer, text)
  from public, anon;
grant execute on function public.create_inventory_part(text, integer, integer, text)
  to authenticated;
