-- DESIGN DRAFT ONLY — NOT A MIGRATION; NOT APPLIED TO SUPABASE.
-- Safe staged backfill for legacy owner_id-based workshop/commerce records.
-- This file intentionally does not replace RLS policies or make columns NOT NULL.
-- It must be reviewed against a disposable database before becoming migrations.

begin;

do $$
declare
  v_owner uuid;
begin
  -- Preserve every existing owner_id dataset by assigning it to a personal
  -- organization only when the user has no organization they created.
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
    if not exists (
      select 1 from public.organizations o where o.created_by = v_owner
    ) then
      insert into public.organizations (name, created_by)
      values ('ورشة شخصية', v_owner);
    end if;
  end loop;

  -- Ensure the creator's membership is represented without overwriting any
  -- existing role or status assigned by organization administration.
  insert into public.organization_members (
    organization_id, user_id, role, membership_status
  )
  select o.id, o.created_by, 'owner', 'active'
    from public.organizations o
   where exists (
     select 1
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
      where owners.owner_id = o.created_by
   )
  on conflict (organization_id, user_id) do nothing;

  -- Every legacy organization receives a default branch if it does not
  -- already have one. Existing branches and assignments are left untouched.
  insert into public.branches (organization_id, name, code, is_default)
  select o.id, 'الفرع الرئيسي', null, true
    from public.organizations o
   where exists (
     select 1 from public.organization_members m
      where m.organization_id = o.id
        and m.user_id = o.created_by
        and m.role = 'owner'
   )
     and not exists (
       select 1 from public.branches b
        where b.organization_id = o.id and b.is_default
     );
end;
$$;

do $$
declare
  v_table text;
  v_owner_map text := $map$
    select distinct on (o.created_by)
      o.created_by as owner_id, o.id as organization_id, b.id as branch_id
    from public.organizations o
    join public.organization_members m
      on m.organization_id = o.id
     and m.user_id = o.created_by
     and m.role = 'owner'
     and m.membership_status = 'active'
    join public.branches b
      on b.organization_id = o.id and b.is_default
    order by o.created_by, o.created_at, o.id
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
    execute format(
      'update public.%I t set organization_id = coalesce(t.organization_id, m.organization_id), branch_id = coalesce(t.branch_id, m.branch_id) from (%s) m where t.owner_id = m.owner_id and (t.organization_id is null or t.branch_id is null)',
      v_table, v_owner_map
    );
    execute format(
      'create index if not exists %I on public.%I (organization_id, branch_id)',
      v_table || '_org_branch_idx', v_table
    );
  end loop;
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
      'select count(*) from public.%I where organization_id is null or branch_id is null',
      v_table
    ) into v_count;
    if v_count > 0 then
      raise exception 'Organization backfill incomplete for table %, rows: %',
        v_table, v_count;
    end if;
  end loop;
end;
$$;

-- Deliberately not setting NOT NULL or replacing policies here. Those are
-- separate reviewed steps after application repositories carry explicit
-- organization/branch scope and cross-tenant RLS tests pass.

commit;
