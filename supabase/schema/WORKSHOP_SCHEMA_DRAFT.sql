-- DESIGN DRAFT ONLY.
-- Privileged implementation functions live in the non-exposed private schema.
create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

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
  unique (id, owner_id),
  constraint work_orders_customer_owner_fk
    foreign key (customer_id, owner_id)
    references public.customers (id, owner_id)
    on delete restrict
);

create index if not exists work_orders_owner_created_idx
  on public.work_orders (owner_id, created_at desc);

-- Immutable audit trail for every work-order status transition.
create table if not exists public.work_order_status_history (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  work_order_id uuid not null,
  old_status text not null,
  new_status text not null,
  changed_by uuid not null references auth.users(id),
  changed_at timestamptz not null default now(),
  foreign key (work_order_id, owner_id)
    references public.work_orders(id, owner_id) on delete restrict
);

create index if not exists work_order_status_history_order_idx
  on public.work_order_status_history (work_order_id, changed_at desc);

alter table public.work_order_status_history enable row level security;
grant select on public.work_order_status_history to authenticated;

create policy work_order_status_history_owner_read
  on public.work_order_status_history for select to authenticated
  using ((select auth.uid()) = owner_id);

-- Status transitions are performed atomically with their audit entry.
create or replace function private.transition_work_order_status(
  p_work_order_id uuid,
  p_new_status text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_id uuid := auth.uid();
  v_old_status text;
  v_allowed text[];
begin
  if v_owner_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select w.status into v_old_status
    from public.work_orders w
   where w.id = p_work_order_id
     and w.owner_id = v_owner_id
   for update;

  if not found then
    raise exception 'Work order not found' using errcode = 'P0002';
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
   where id = p_work_order_id and owner_id = v_owner_id;

  insert into public.work_order_status_history (
    owner_id, work_order_id, old_status, new_status, changed_by
  ) values (
    v_owner_id, p_work_order_id, v_old_status, p_new_status, v_owner_id
  );

  return p_work_order_id;
end;
$$;

revoke all on function private.transition_work_order_status(uuid, text)
  from public, anon;
grant execute on function private.transition_work_order_status(uuid, text)
  to authenticated;

-- Public RPC wrapper is SECURITY INVOKER; the privileged implementation is not in an API schema.
create or replace function public.transition_work_order_status(
  p_work_order_id uuid,
  p_new_status text
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.transition_work_order_status(p_work_order_id, p_new_status);
$$;
revoke all on function public.transition_work_order_status(uuid, text) from public, anon;
grant execute on function public.transition_work_order_status(uuid, text) to authenticated;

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

grant select, insert, update, delete on public.customers to authenticated;
grant select, delete on public.work_orders to authenticated;
-- Add the optional device column before granting column-level INSERT.
-- PostgreSQL validates column privileges when GRANT is executed.
alter table public.work_orders
  add column if not exists device_id uuid;

grant insert (owner_id, customer_id, device_id, title, description)
  on public.work_orders to authenticated;

grant select, delete
  on public.parts_inventory
  to authenticated;

-- Stock quantity is deliberately not client-updatable.
-- The create_inventory_part and record_inventory_movement RPCs perform atomic stock movements.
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

-- A repair order may optionally target one registered customer device.
-- The composite foreign key binds device, owner and customer together, so a
-- client cannot attach another customer's device even with a forged payload.

do $$
begin
  if not exists (
    select 1 from pg_constraint
     where conname = 'customer_devices_id_owner_customer_key'
       and conrelid = 'public.customer_devices'::regclass
  ) then
    alter table public.customer_devices
      add constraint customer_devices_id_owner_customer_key
      unique (id, owner_id, customer_id);
  end if;

  if not exists (
    select 1 from pg_constraint
     where conname = 'work_orders_device_customer_owner_fk'
       and conrelid = 'public.work_orders'::regclass
  ) then
    alter table public.work_orders
      add constraint work_orders_device_customer_owner_fk
      foreign key (device_id, owner_id, customer_id)
      references public.customer_devices (id, owner_id, customer_id)
      on delete restrict;
  end if;
end;
$$;

create index if not exists work_orders_owner_device_idx
  on public.work_orders (owner_id, device_id)
  where device_id is not null;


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
create or replace function private.record_inventory_movement(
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
  if length(trim(coalesce(p_note, ''))) > 500 then
    raise exception 'Movement note is too long' using errcode = '22023';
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
  if p_movement_type = 'in'
     and v_current_quantity > 2147483647 - p_quantity then
    raise exception 'Inventory quantity exceeds supported integer range'
      using errcode = '22003';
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

revoke all on function private.record_inventory_movement(uuid, text, integer, text)
  from public, anon;
grant execute on function private.record_inventory_movement(uuid, text, integer, text)
  to authenticated;

-- Public RPC wrapper is SECURITY INVOKER; the privileged implementation is not in an API schema.
create or replace function public.record_inventory_movement(
  p_part_id uuid,
  p_movement_type text,
  p_quantity integer,
  p_note text default null
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.record_inventory_movement(p_part_id, p_movement_type, p_quantity, p_note);
$$;
revoke all on function public.record_inventory_movement(uuid, text, integer, text) from public, anon;
grant execute on function public.record_inventory_movement(uuid, text, integer, text) to authenticated;


-- Create a part and record its opening balance atomically. Direct client INSERT
-- is not granted on parts_inventory, so opening stock cannot bypass the ledger.
create or replace function private.create_inventory_part(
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

revoke all on function private.create_inventory_part(text, integer, integer, text)
  from public, anon;
grant execute on function private.create_inventory_part(text, integer, integer, text)
  to authenticated;

-- Public RPC wrapper is SECURITY INVOKER; the privileged implementation is not in an API schema.
create or replace function public.create_inventory_part(
  p_name text,
  p_quantity integer,
  p_reorder_level integer,
  p_sku text default null
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.create_inventory_part(p_name, p_quantity, p_reorder_level, p_sku);
$$;
revoke all on function public.create_inventory_part(text, integer, integer, text) from public, anon;
grant execute on function public.create_inventory_part(text, integer, integer, text) to authenticated;
