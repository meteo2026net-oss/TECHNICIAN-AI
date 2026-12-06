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

-- Deliberately not setting NOT NULL or replacing policies here. Those are
-- separate reviewed steps after application repositories carry explicit
-- organization/branch scope and cross-tenant RLS tests pass.

commit;
