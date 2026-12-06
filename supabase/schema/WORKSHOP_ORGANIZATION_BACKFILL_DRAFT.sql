-- DESIGN DRAFT ONLY — NOT A MIGRATION; NOT APPLIED TO SUPABASE.
-- Safe staged backfill for legacy owner_id-based workshop/commerce records.
-- Each legacy owner receives a dedicated personal workspace, separate from
-- any organization they may already own or participate in. This prevents
-- silently moving private legacy data into an existing shared organization.
-- This draft does not replace RLS policies or make scope columns NOT NULL.
-- Review against a disposable PostgreSQL database before creating migrations.

begin;

create table if not exists private.legacy_owner_workspaces (
  owner_id uuid primary key references auth.users(id) on delete restrict,
  organization_id uuid not null unique,
  default_branch_id uuid not null unique,
  created_at timestamptz not null default now(),
  foreign key (organization_id)
    references public.organizations(id) on delete restrict,
  foreign key (default_branch_id, organization_id)
    references public.branches(id, organization_id) on delete restrict
);
revoke all on table private.legacy_owner_workspaces from public, anon, authenticated;

do $$
declare
  v_owner uuid;
  v_organization_id uuid;
  v_branch_id uuid;
begin
  for v_owner in
    select distinct owner_id
      from (
        select owner_id from public.customers
        union select owner_id from public.work_orders
        union select owner_id from public.work_order_status_history
        union select owner_id from public.parts_inventory
        union select owner_id from public.customer_devices
        union select owner_id from public.inventory_movements
        union select owner_id from public.workshop_suppliers
        union select owner_id from public.purchase_orders
        union select owner_id from public.purchase_order_lines
        union select owner_id from public.purchase_order_receipts
        union select owner_id from public.workshop_invoices
        union select owner_id from public.invoice_payments
        union select owner_id from public.workshop_expenses
      ) owners
     where owner_id is not null
  loop
    -- Do not reuse organizations.created_by to select an existing shared org;
    -- one owner may already own several shared organizations with unrelated members.
    -- Use a dedicated mapping instead of organizations.created_by.
    -- may already own several shared organizations with unrelated members.
    if not exists (
      select 1 from private.legacy_owner_workspaces m
       where m.owner_id = v_owner
    ) then
      insert into public.organizations (name, created_by)
      values ('مساحة شخصية للبيانات السابقة', v_owner)
      returning id into v_organization_id;

      insert into public.organization_members (
        organization_id, user_id, role, membership_status
      ) values (
        v_organization_id, v_owner, 'owner', 'active'
      );

      insert into public.branches (organization_id, name, code, is_default)
      values (v_organization_id, 'الفرع الرئيسي', 'LEGACY-MAIN', true)
      returning id into v_branch_id;

      insert into private.legacy_owner_workspaces (
        owner_id, organization_id, default_branch_id
      ) values (
        v_owner, v_organization_id, v_branch_id
      );
    end if;
  end loop;
end;
$$;

do $$
declare
  v_table text;
  v_owner_map text := $map$
    select
      m.owner_id,
      m.organization_id,
      m.default_branch_id as branch_id
    from private.legacy_owner_workspaces m
  $map$;
  v_tables text[] := array[
    'customers', 'work_orders', 'work_order_status_history',
    'parts_inventory', 'customer_devices', 'inventory_movements',
    'workshop_suppliers', 'purchase_orders', 'purchase_order_lines',
    'purchase_order_receipts', 'workshop_invoices', 'invoice_payments',
    'workshop_expenses'
  ];
begin
  foreach v_table in array v_tables loop
    execute format(
      'alter table public.%I add column if not exists organization_id uuid, add column if not exists branch_id uuid',
      v_table
    );
    -- Fully unscoped legacy rows go to the owner's dedicated personal workspace.
    execute format(
      'update public.%I t set organization_id = m.organization_id, branch_id = m.branch_id from (%s) m where t.owner_id = m.owner_id and t.organization_id is null and t.branch_id is null',
      v_table, v_owner_map
    );
    -- Partially scoped rows retain their existing organization and receive
    -- only that same organization's default branch.
    execute format(
      'update public.%I t set branch_id = b.id from public.branches b where t.organization_id = b.organization_id and b.is_default and t.organization_id is not null and t.branch_id is null',
      v_table
    );
    -- If only branch_id exists, derive organization_id from that exact branch.
    execute format(
      'update public.%I t set organization_id = b.organization_id from public.branches b where t.branch_id = b.id and t.branch_id is not null and t.organization_id is null',
      v_table
    );
    execute format(
      'create index if not exists %I on public.%I (organization_id, branch_id)',
      v_table || '_org_branch_idx', v_table
    );
  end loop;
end;
$$;

-- Preserve relational scope across the existing owner-scoped foreign-key graph.
-- Rows still in their owner's generated personal workspace inherit the exact
-- scope of their parent record. A row with a deliberately different scope is
-- not silently rewritten; the consistency gate below rejects that conflict.
update public.work_orders child
   set organization_id = parent.organization_id,
       branch_id = parent.branch_id
  from public.customers parent,
       private.legacy_owner_workspaces legacy
 where child.customer_id = parent.id
   and child.owner_id = parent.owner_id
   and legacy.owner_id = child.owner_id
   and child.organization_id = legacy.organization_id
   and child.branch_id = legacy.default_branch_id
   and (child.organization_id, child.branch_id)
       is distinct from (parent.organization_id, parent.branch_id);

update public.customer_devices child
   set organization_id = parent.organization_id,
       branch_id = parent.branch_id
  from public.customers parent,
       private.legacy_owner_workspaces legacy
 where child.customer_id = parent.id
   and child.owner_id = parent.owner_id
   and legacy.owner_id = child.owner_id
   and child.organization_id = legacy.organization_id
   and child.branch_id = legacy.default_branch_id
   and (child.organization_id, child.branch_id)
       is distinct from (parent.organization_id, parent.branch_id);

update public.work_order_status_history child
   set organization_id = parent.organization_id,
       branch_id = parent.branch_id
  from public.work_orders parent,
       private.legacy_owner_workspaces legacy
 where child.work_order_id = parent.id
   and child.owner_id = parent.owner_id
   and legacy.owner_id = child.owner_id
   and child.organization_id = legacy.organization_id
   and child.branch_id = legacy.default_branch_id
   and (child.organization_id, child.branch_id)
       is distinct from (parent.organization_id, parent.branch_id);

update public.inventory_movements child
   set organization_id = parent.organization_id,
       branch_id = parent.branch_id
  from public.parts_inventory parent,
       private.legacy_owner_workspaces legacy
 where child.part_id = parent.id
   and child.owner_id = parent.owner_id
   and legacy.owner_id = child.owner_id
   and child.organization_id = legacy.organization_id
   and child.branch_id = legacy.default_branch_id
   and (child.organization_id, child.branch_id)
       is distinct from (parent.organization_id, parent.branch_id);

update public.purchase_orders child
   set organization_id = parent.organization_id,
       branch_id = parent.branch_id
  from public.workshop_suppliers parent,
       private.legacy_owner_workspaces legacy
 where child.supplier_id = parent.id
   and child.owner_id = parent.owner_id
   and legacy.owner_id = child.owner_id
   and child.organization_id = legacy.organization_id
   and child.branch_id = legacy.default_branch_id
   and (child.organization_id, child.branch_id)
       is distinct from (parent.organization_id, parent.branch_id);

update public.purchase_order_lines child
   set organization_id = parent.organization_id,
       branch_id = parent.branch_id
  from public.purchase_orders parent,
       private.legacy_owner_workspaces legacy
 where child.purchase_order_id = parent.id
   and child.owner_id = parent.owner_id
   and legacy.owner_id = child.owner_id
   and child.organization_id = legacy.organization_id
   and child.branch_id = legacy.default_branch_id
   and (child.organization_id, child.branch_id)
       is distinct from (parent.organization_id, parent.branch_id);

update public.purchase_order_receipts child
   set organization_id = parent.organization_id,
       branch_id = parent.branch_id
  from public.purchase_order_lines parent,
       private.legacy_owner_workspaces legacy
 where child.purchase_order_line_id = parent.id
   and child.owner_id = parent.owner_id
   and legacy.owner_id = child.owner_id
   and child.organization_id = legacy.organization_id
   and child.branch_id = legacy.default_branch_id
   and (child.organization_id, child.branch_id)
       is distinct from (parent.organization_id, parent.branch_id);

update public.workshop_invoices child
   set organization_id = parent.organization_id,
       branch_id = parent.branch_id
  from public.customers parent,
       private.legacy_owner_workspaces legacy
 where child.customer_id = parent.id
   and child.owner_id = parent.owner_id
   and legacy.owner_id = child.owner_id
   and child.organization_id = legacy.organization_id
   and child.branch_id = legacy.default_branch_id
   and (child.organization_id, child.branch_id)
       is distinct from (parent.organization_id, parent.branch_id);

update public.invoice_payments child
   set organization_id = parent.organization_id,
       branch_id = parent.branch_id
  from public.workshop_invoices parent,
       private.legacy_owner_workspaces legacy
 where child.invoice_id = parent.id
   and child.owner_id = parent.owner_id
   and legacy.owner_id = child.owner_id
   and child.organization_id = legacy.organization_id
   and child.branch_id = legacy.default_branch_id
   and (child.organization_id, child.branch_id)
       is distinct from (parent.organization_id, parent.branch_id);

update public.workshop_expenses child
   set organization_id = parent.organization_id,
       branch_id = parent.branch_id
  from public.workshop_suppliers parent,
       private.legacy_owner_workspaces legacy
 where child.supplier_id = parent.id
   and child.owner_id = parent.owner_id
   and legacy.owner_id = child.owner_id
   and child.organization_id = legacy.organization_id
   and child.branch_id = legacy.default_branch_id
   and (child.organization_id, child.branch_id)
       is distinct from (parent.organization_id, parent.branch_id);

-- Fail closed when a child is scoped differently from any referenced parent.
do $$
begin
  if exists (
    select 1 from public.work_orders c
    join public.customers p on p.id = c.customer_id and p.owner_id = c.owner_id
    where (c.organization_id, c.branch_id)
      is distinct from (p.organization_id, p.branch_id)
  ) then raise exception 'work_orders scope differs from customer scope'; end if;

  if exists (
    select 1 from public.customer_devices c
    join public.customers p on p.id = c.customer_id and p.owner_id = c.owner_id
    where (c.organization_id, c.branch_id)
      is distinct from (p.organization_id, p.branch_id)
  ) then raise exception 'customer_devices scope differs from customer scope'; end if;

  if exists (
    select 1 from public.work_orders w
    join public.customer_devices d on d.id = w.device_id and d.owner_id = w.owner_id
    where w.device_id is not null
      and (
        (w.organization_id, w.branch_id)
          is distinct from (d.organization_id, d.branch_id)
        or w.customer_id <> d.customer_id
      )
  ) then raise exception 'work order device/customer scope mismatch'; end if;

  if exists (
    select 1 from public.work_order_status_history c
    join public.work_orders p on p.id = c.work_order_id and p.owner_id = c.owner_id
    where (c.organization_id, c.branch_id)
      is distinct from (p.organization_id, p.branch_id)
  ) then raise exception 'work_order_status_history scope differs from work order scope'; end if;

  if exists (
    select 1 from public.inventory_movements c
    join public.parts_inventory p on p.id = c.part_id and p.owner_id = c.owner_id
    where (c.organization_id, c.branch_id)
      is distinct from (p.organization_id, p.branch_id)
  ) then raise exception 'inventory_movements scope differs from part scope'; end if;

  if exists (
    select 1 from public.purchase_orders c
    join public.workshop_suppliers p on p.id = c.supplier_id and p.owner_id = c.owner_id
    where (c.organization_id, c.branch_id)
      is distinct from (p.organization_id, p.branch_id)
  ) then raise exception 'purchase_orders scope differs from supplier scope'; end if;

  if exists (
    select 1 from public.purchase_order_lines c
    join public.purchase_orders p on p.id = c.purchase_order_id and p.owner_id = c.owner_id
    where (c.organization_id, c.branch_id)
      is distinct from (p.organization_id, p.branch_id)
  ) then raise exception 'purchase_order_lines scope differs from purchase order scope'; end if;

  if exists (
    select 1 from public.purchase_order_lines c
    join public.parts_inventory p on p.id = c.part_id and p.owner_id = c.owner_id
    where (c.organization_id, c.branch_id)
      is distinct from (p.organization_id, p.branch_id)
  ) then raise exception 'purchase_order_lines scope differs from part scope'; end if;

  if exists (
    select 1 from public.purchase_order_receipts c
    join public.purchase_orders p on p.id = c.purchase_order_id and p.owner_id = c.owner_id
    where (c.organization_id, c.branch_id)
      is distinct from (p.organization_id, p.branch_id)
  ) then raise exception 'purchase_order_receipts scope differs from purchase order scope'; end if;

  if exists (
    select 1 from public.purchase_order_receipts c
    join public.purchase_order_lines p on p.id = c.purchase_order_line_id and p.owner_id = c.owner_id
    where (c.organization_id, c.branch_id)
      is distinct from (p.organization_id, p.branch_id)
  ) then raise exception 'purchase_order_receipts scope differs from line scope'; end if;

  if exists (
    select 1 from public.purchase_order_receipts c
    join public.parts_inventory p on p.id = c.part_id and p.owner_id = c.owner_id
    where (c.organization_id, c.branch_id)
      is distinct from (p.organization_id, p.branch_id)
  ) then raise exception 'purchase_order_receipts scope differs from part scope'; end if;

  if exists (
    select 1 from public.workshop_invoices c
    join public.customers p on p.id = c.customer_id and p.owner_id = c.owner_id
    where (c.organization_id, c.branch_id)
      is distinct from (p.organization_id, p.branch_id)
  ) then raise exception 'workshop_invoices scope differs from customer scope'; end if;

  if exists (
    select 1 from public.workshop_invoices c
    join public.work_orders p on p.id = c.work_order_id and p.owner_id = c.owner_id
    where c.work_order_id is not null
      and (c.organization_id, c.branch_id)
        is distinct from (p.organization_id, p.branch_id)
  ) then raise exception 'workshop_invoices scope differs from work order scope'; end if;

  if exists (
    select 1 from public.invoice_payments c
    join public.workshop_invoices p on p.id = c.invoice_id and p.owner_id = c.owner_id
    where (c.organization_id, c.branch_id)
      is distinct from (p.organization_id, p.branch_id)
  ) then raise exception 'invoice_payments scope differs from invoice scope'; end if;

  if exists (
    select 1 from public.workshop_expenses c
    join public.workshop_suppliers p on p.id = c.supplier_id and p.owner_id = c.owner_id
    where c.supplier_id is not null
      and (c.organization_id, c.branch_id)
        is distinct from (p.organization_id, p.branch_id)
  ) then raise exception 'workshop_expenses scope differs from supplier scope'; end if;
end;
$$;

-- Fail closed if any legacy row could not be mapped. Do not proceed to
-- NOT NULL, composite foreign keys, or policy replacement until resolved.
do $$
declare
  v_table text;
  v_count bigint;
  v_tables text[] := array[
    'customers', 'work_orders', 'work_order_status_history',
    'parts_inventory', 'customer_devices', 'inventory_movements',
    'workshop_suppliers', 'purchase_orders', 'purchase_order_lines',
    'purchase_order_receipts', 'workshop_invoices', 'invoice_payments',
    'workshop_expenses'
  ];
begin
  foreach v_table in array v_tables loop
    execute format(
      'select count(*) from public.%I t where t.organization_id is null or t.branch_id is null or not exists (select 1 from public.branches b where b.id = t.branch_id and b.organization_id = t.organization_id)',
      v_table
    ) into v_count;
    if v_count > 0 then
      raise exception 'Organization backfill incomplete or inconsistent for table %, rows: %',
        v_table, v_count;
    end if;
  end loop;
end;
$$;

-- Enforce that every non-null branch belongs to the row's organization.
-- The data gate above ensures all existing rows are complete before validation.
-- NOT VALID avoids an immediate table scan during ADD; VALIDATE below confirms
-- the complete backfilled data set. The constraint protects subsequent writes.
do $$
declare
  v_table text;
  v_constraint text;
  v_tables text[] := array[
    'customers', 'work_orders', 'work_order_status_history',
    'parts_inventory', 'customer_devices', 'inventory_movements',
    'workshop_suppliers', 'purchase_orders', 'purchase_order_lines',
    'purchase_order_receipts', 'workshop_invoices', 'invoice_payments',
    'workshop_expenses'
  ];
begin
  foreach v_table in array v_tables loop
    v_constraint := v_table || '_branch_org_fk';
    if not exists (
      select 1
        from pg_constraint c
       where c.conname = v_constraint
         and c.conrelid = format('public.%I', v_table)::regclass
    ) then
      execute format(
        'alter table public.%I add constraint %I foreign key (branch_id, organization_id) references public.branches (id, organization_id) on delete restrict not valid',
        v_table, v_constraint
      );
    end if;
    execute format(
      'alter table public.%I validate constraint %I',
      v_table, v_constraint
    );
  end loop;
end;
$$;

-- Parent tables need composite unique keys so child foreign keys can enforce
-- the same owner, organization and branch at write time (not only at backfill).
create unique index if not exists customers_scope_ref_idx
  on public.customers (id, owner_id, organization_id, branch_id);
create unique index if not exists customer_devices_scope_ref_idx
  on public.customer_devices (id, owner_id, customer_id, organization_id, branch_id);
create unique index if not exists work_orders_scope_ref_idx
  on public.work_orders (id, owner_id, organization_id, branch_id);
create unique index if not exists parts_inventory_scope_ref_idx
  on public.parts_inventory (id, owner_id, organization_id, branch_id);
create unique index if not exists workshop_suppliers_scope_ref_idx
  on public.workshop_suppliers (id, owner_id, organization_id, branch_id);
create unique index if not exists purchase_orders_scope_ref_idx
  on public.purchase_orders (id, owner_id, organization_id, branch_id);
create unique index if not exists purchase_order_lines_scope_ref_idx
  on public.purchase_order_lines (id, owner_id, organization_id, branch_id);
create unique index if not exists workshop_invoices_scope_ref_idx
  on public.workshop_invoices (id, owner_id, organization_id, branch_id);

-- Enforce every operational parent-child edge with a composite foreign key.
-- A NULL optional reference (e.g. device_id or supplier_id) remains optional.
do $$
declare
  v_constraint record;
begin
  for v_constraint in
    select * from (values
      ('work_orders', 'work_orders_customer_scope_fk',
       'foreign key (customer_id, owner_id, organization_id, branch_id) references public.customers (id, owner_id, organization_id, branch_id) on delete restrict'),
      ('customer_devices', 'customer_devices_customer_scope_fk',
       'foreign key (customer_id, owner_id, organization_id, branch_id) references public.customers (id, owner_id, organization_id, branch_id) on delete restrict'),
      ('work_orders', 'work_orders_device_scope_fk',
       'foreign key (device_id, owner_id, customer_id, organization_id, branch_id) references public.customer_devices (id, owner_id, customer_id, organization_id, branch_id) on delete restrict'),
      ('work_order_status_history', 'work_order_status_history_work_order_scope_fk',
       'foreign key (work_order_id, owner_id, organization_id, branch_id) references public.work_orders (id, owner_id, organization_id, branch_id) on delete restrict'),
      ('inventory_movements', 'inventory_movements_part_scope_fk',
       'foreign key (part_id, owner_id, organization_id, branch_id) references public.parts_inventory (id, owner_id, organization_id, branch_id) on delete restrict'),
      ('purchase_orders', 'purchase_orders_supplier_scope_fk',
       'foreign key (supplier_id, owner_id, organization_id, branch_id) references public.workshop_suppliers (id, owner_id, organization_id, branch_id) on delete restrict'),
      ('purchase_order_lines', 'purchase_order_lines_order_scope_fk',
       'foreign key (purchase_order_id, owner_id, organization_id, branch_id) references public.purchase_orders (id, owner_id, organization_id, branch_id) on delete cascade'),
      ('purchase_order_lines', 'purchase_order_lines_part_scope_fk',
       'foreign key (part_id, owner_id, organization_id, branch_id) references public.parts_inventory (id, owner_id, organization_id, branch_id) on delete restrict'),
      ('purchase_order_receipts', 'purchase_order_receipts_order_scope_fk',
       'foreign key (purchase_order_id, owner_id, organization_id, branch_id) references public.purchase_orders (id, owner_id, organization_id, branch_id) on delete restrict'),
      ('purchase_order_receipts', 'purchase_order_receipts_line_scope_fk',
       'foreign key (purchase_order_line_id, owner_id, organization_id, branch_id) references public.purchase_order_lines (id, owner_id, organization_id, branch_id) on delete restrict'),
      ('purchase_order_receipts', 'purchase_order_receipts_part_scope_fk',
       'foreign key (part_id, owner_id, organization_id, branch_id) references public.parts_inventory (id, owner_id, organization_id, branch_id) on delete restrict'),
      ('workshop_invoices', 'workshop_invoices_customer_scope_fk',
       'foreign key (customer_id, owner_id, organization_id, branch_id) references public.customers (id, owner_id, organization_id, branch_id) on delete restrict'),
      ('workshop_invoices', 'workshop_invoices_order_scope_fk',
       'foreign key (work_order_id, owner_id, organization_id, branch_id) references public.work_orders (id, owner_id, organization_id, branch_id) on delete restrict'),
      ('invoice_payments', 'invoice_payments_invoice_scope_fk',
       'foreign key (invoice_id, owner_id, organization_id, branch_id) references public.workshop_invoices (id, owner_id, organization_id, branch_id) on delete restrict'),
      ('workshop_expenses', 'workshop_expenses_supplier_scope_fk',
       'foreign key (supplier_id, owner_id, organization_id, branch_id) references public.workshop_suppliers (id, owner_id, organization_id, branch_id) on delete restrict')
    ) as definitions(table_name, constraint_name, definition)
  loop
    if not exists (
      select 1 from pg_constraint c
       where c.conname = v_constraint.constraint_name
         and c.conrelid = format('public.%I', v_constraint.table_name)::regclass
    ) then
      execute format(
        'alter table public.%I add constraint %I %s not valid',
        v_constraint.table_name,
        v_constraint.constraint_name,
        v_constraint.definition
      );
    end if;
    execute format(
      'alter table public.%I validate constraint %I',
      v_constraint.table_name,
      v_constraint.constraint_name
    );
  end loop;
end;
$$;

-- Deliberately not setting NOT NULL or replacing policies here. Those are
-- separate reviewed steps after application repositories carry explicit
-- organization/branch scope and cross-tenant RLS tests pass.

commit;
