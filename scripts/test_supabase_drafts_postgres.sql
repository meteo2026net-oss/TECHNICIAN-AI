\set ON_ERROR_STOP on

-- Load the same draft SQL in dependency order into an isolated PostgreSQL DB.
\ir ../supabase/schema/ORGANIZATION_MODEL_DRAFT.sql
\ir ../supabase/schema/WORKSHOP_SCHEMA_DRAFT.sql
\ir ../supabase/schema/COMMERCE_SCHEMA_DRAFT.sql
\ir ../supabase/schema/COMMERCE_TRANSACTIONS_RPC_DRAFT.sql
\ir ../supabase/schema/COMMERCE_PRIVILEGE_HARDENING_DRAFT.sql
\ir ../supabase/schema/ORGANIZATION_DATA_ACCESS_DRAFT.sql

insert into auth.users (id, email, email_confirmed_at) values
  ('10000000-0000-4000-8000-000000000001', 'owner-a@example.test', now()),
  ('20000000-0000-4000-8000-000000000002', 'member-b@example.test', now()),
  ('60000000-0000-4000-8000-000000000006', 'owner-c@example.test', now()),
  ('70000000-0000-4000-8000-000000000007', 'manager-d@example.test', now()),
  ('80000000-0000-4000-8000-000000000008', 'admin-e@example.test', now()),
  ('90000000-0000-4000-8000-000000000009', 'admin-f@example.test', now()),
  ('a0000000-0000-4000-8000-00000000000a', 'manager-g@example.test', now()),
  ('b0000000-0000-4000-8000-00000000000b', 'technician-h@example.test', now())
on conflict (id) do nothing;

-- Existing shared organization: the owner already has a business with another
-- member. Legacy owner_id rows must NOT be moved into this shared workspace.
insert into public.organizations (id, name, created_by)
values (
  '30000000-0000-4000-8000-000000000003',
  'Existing shared company',
  '10000000-0000-4000-8000-000000000001'
);
insert into public.organization_members (
  organization_id, user_id, role, membership_status
) values
  ('30000000-0000-4000-8000-000000000003',
   '10000000-0000-4000-8000-000000000001', 'owner', 'active'),
  ('30000000-0000-4000-8000-000000000003',
   '20000000-0000-4000-8000-000000000002', 'technician', 'active'),
  ('30000000-0000-4000-8000-000000000003',
   '60000000-0000-4000-8000-000000000006', 'owner', 'active'),
  ('30000000-0000-4000-8000-000000000003',
   '70000000-0000-4000-8000-000000000007', 'manager', 'active'),
  ('30000000-0000-4000-8000-000000000003',
   '80000000-0000-4000-8000-000000000008', 'admin', 'active'),
  ('30000000-0000-4000-8000-000000000003',
   '90000000-0000-4000-8000-000000000009', 'admin', 'active');
insert into public.branches (id, organization_id, name, code, is_default)
values (
  '40000000-0000-4000-8000-000000000004',
  '30000000-0000-4000-8000-000000000003',
  'Shared main branch', 'SHARED', true
);
insert into public.branches (id, organization_id, name, code, is_default)
values (
  '50000000-0000-4000-8000-000000000005',
  '30000000-0000-4000-8000-000000000003',
  'Unassigned secondary branch', 'UNASSIGNED', false
);

-- A second organization with its own manager and technician proves that
-- manager-only audit visibility is tenant-isolated, not merely role-gated.
insert into public.organizations (id, name, created_by)
values (
  'c0000000-0000-4000-8000-00000000000c',
  'Independent company', '60000000-0000-4000-8000-000000000006'
);
insert into public.organization_members (
  organization_id, user_id, role, membership_status
) values
  ('c0000000-0000-4000-8000-00000000000c',
   '60000000-0000-4000-8000-000000000006', 'owner', 'active'),
  ('c0000000-0000-4000-8000-00000000000c',
   'a0000000-0000-4000-8000-00000000000a', 'manager', 'active'),
  ('c0000000-0000-4000-8000-00000000000c',
   'b0000000-0000-4000-8000-00000000000b', 'technician', 'active');
insert into public.branches (id, organization_id, name, code, is_default)
values (
  'd0000000-0000-4000-8000-00000000000d',
  'c0000000-0000-4000-8000-00000000000c',
  'Independent main branch', 'INDEPENDENT', true
);

-- Invitations for scoped roles must include a branch. An invitation
-- without one would create an active member who cannot select any branch.
select set_config('request.jwt.claim.sub',
  '10000000-0000-4000-8000-000000000001', false);
set role authenticated;
do $invite_branch_test$
declare
  v_rejected boolean := false;
begin
  begin
    perform public.create_organization_invitation(
      '30000000-0000-4000-8000-000000000003',
      'unassigned-tech@example.test',
      'technician',
      null
    );
  exception when invalid_parameter_value then
    v_rejected := true;
  end;
  if not v_rejected then
    raise exception 'Non-admin invitation without a branch was accepted';
  end if;
end;
$invite_branch_test$;
\echo "PASS: non-admin invitation without branch is rejected"
select public.create_organization_invitation(
  '30000000-0000-4000-8000-000000000003',
  'assigned-tech@example.test',
  'technician',
  '40000000-0000-4000-8000-000000000004'
) is not null as branch_scoped_invitation_created
\gset
\if :branch_scoped_invitation_created
  \echo "PASS: branch-scoped technician invitation can be created"
\else
  \echo "FAIL: valid branch-scoped invitation was rejected"
  \quit 1
\endif
reset role;

-- A manager may issue invitations only for branches assigned to that manager.
insert into public.branch_members (organization_id, branch_id, user_id)
values (
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004',
  '70000000-0000-4000-8000-000000000007'
) on conflict (branch_id, user_id) do nothing;
select set_config('request.jwt.claim.sub',
  '70000000-0000-4000-8000-000000000007', false);
set role authenticated;
do $manager_invite_test$
declare
  v_rejected boolean := false;
begin
  begin
    perform public.create_organization_invitation(
      '30000000-0000-4000-8000-000000000003',
      'unassigned-branch-tech@example.test',
      'technician',
      '50000000-0000-4000-8000-000000000005'
    );
  exception when insufficient_privilege then
    v_rejected := true;
  end;
  if not v_rejected then
    raise exception 'Manager invited a member to an unassigned branch';
  end if;
end;
$manager_invite_test$;
\\echo "PASS: manager cannot invite members to an unassigned branch"
select public.create_organization_invitation(
  '30000000-0000-4000-8000-000000000003',
  'assigned-branch-tech@example.test',
  'technician',
  '40000000-0000-4000-8000-000000000004'
) is not null as manager_invitation_in_assigned_branch_created
\\gset
\\if :manager_invitation_in_assigned_branch_created
  \\echo "PASS: manager can invite a technician to an assigned branch"
\\else
  \\echo "FAIL: manager could not invite to an assigned branch"
  \\quit 1
\\endif
reset role;
-- Seed one active owner subscription and one expired technician subscription.
-- The technician must see only their own row and must not inherit the owner's access.
insert into public.specialty_subscriptions (
  organization_id, subscriber_user_id, specialty_id, status,
  starts_at, ends_at
) values
  (
    '30000000-0000-4000-8000-000000000003',
    '10000000-0000-4000-8000-000000000001',
    'hvac', 'active', now() - interval '1 day', now() + interval '30 days'
  ),
  (
    '30000000-0000-4000-8000-000000000003',
    '20000000-0000-4000-8000-000000000002',
    'hvac', 'expired', now() - interval '30 days', now() - interval '1 day'
  );

-- Specialty preferences persist per member and organization without granting paid access.
select set_config('request.jwt.claim.sub',
  '20000000-0000-4000-8000-000000000002', false);
set role authenticated;
select public.set_my_specialty_preferences(
  '30000000-0000-4000-8000-000000000003',
  array['hvac', 'smartphones']::text[]
) = array['hvac', 'smartphones']::text[] as specialty_preferences_saved
\gset
\if :specialty_preferences_saved
  \echo "PASS: technician saves an organization-scoped specialty preference list"
\else
  \echo "FAIL: specialty preference save did not return the persisted list"
  \quit 1
\endif
select public.get_my_specialty_preferences(
  '30000000-0000-4000-8000-000000000003'
) = array['hvac', 'smartphones']::text[] as specialty_preferences_loaded
\gset
\if :specialty_preferences_loaded
  \echo "PASS: technician reloads saved specialty preferences"
\else
  \echo "FAIL: specialty preferences were not persisted"
  \quit 1
\endif
select not public.has_active_specialty_entitlement(
  '30000000-0000-4000-8000-000000000003', 'hvac'
) as preferences_do_not_grant_entitlement
\gset
select count(*) = 1 as technician_sees_only_own_subscription
from public.specialty_subscriptions
where organization_id = '30000000-0000-4000-8000-000000000003'
\gset
\if :technician_sees_only_own_subscription
  \echo "PASS: technician can read only their own subscription row"
\else
  \echo "FAIL: technician can read another member subscription"
  \quit 1
\endif
select not has_table_privilege('authenticated', 'public.specialty_subscriptions', 'INSERT')
   and not has_table_privilege('authenticated', 'public.specialty_subscriptions', 'UPDATE')
   and not has_table_privilege('authenticated', 'public.specialty_subscriptions', 'DELETE')
  as subscriptions_server_managed
\gset
\if :subscriptions_server_managed
  \echo "PASS: authenticated clients cannot write subscription entitlements directly"
\else
  \echo "FAIL: authenticated clients have direct subscription write privileges"
  \quit 1
\endif
\if :preferences_do_not_grant_entitlement
  \echo "PASS: selecting a specialty does not create a paid entitlement"
\else
  \echo "FAIL: specialty preferences incorrectly granted entitlement"
  \quit 1
\endif
DO 'BEGIN
  PERFORM public.has_active_specialty_entitlement(
    ''30000000-0000-4000-8000-000000000003''::uuid,
    ''unknown-specialty''
  );
  RAISE EXCEPTION ''Unknown entitlement specialty unexpectedly succeeded'';
EXCEPTION WHEN invalid_parameter_value THEN
  RAISE NOTICE ''PASS: entitlement lookup rejects unknown specialty IDs'';
END;';
reset role;
select set_config('request.jwt.claim.sub',
  '10000000-0000-4000-8000-000000000001', false);
set role authenticated;
select public.has_active_specialty_entitlement(
  '30000000-0000-4000-8000-000000000003', 'hvac'
) as owner_active_entitlement
\gset
\if :owner_active_entitlement
  \echo "PASS: server recognizes the owner's active specialty subscription"
\else
  \echo "FAIL: active specialty subscription was not recognized"
  \quit 1
\endif
reset role;
select set_config('request.jwt.claim.sub',
  '20000000-0000-4000-8000-000000000002', false);
set role authenticated;
select not has_table_privilege('authenticated', 'public.specialty_preferences', 'SELECT')
   and not has_table_privilege('authenticated', 'public.specialty_preferences', 'INSERT')
   and not has_table_privilege('authenticated', 'public.specialty_preferences', 'UPDATE')
   and not has_table_privilege('authenticated', 'public.specialty_preferences', 'DELETE')
  as specialty_preferences_rpc_only
\gset
\if :specialty_preferences_rpc_only
  \echo "PASS: specialty preferences are accessible only through scoped RPCs"
\else
  \echo "FAIL: direct specialty preference table access was granted"
  \quit 1
\endif
select public.set_my_specialty_preferences(
  '30000000-0000-4000-8000-000000000003',
  array[]::text[]
) = array[]::text[] as specialty_preferences_cleared
\gset
\if :specialty_preferences_cleared
  \echo "PASS: technician can clear their own specialty preferences"
\else
  \echo "FAIL: specialty preference clearing failed"
  \quit 1
\endif
DO 'BEGIN
  PERFORM public.get_my_specialty_preferences(''c0000000-0000-4000-8000-00000000000c''::uuid);
  RAISE EXCEPTION ''Cross-organization preference read unexpectedly succeeded'';
EXCEPTION WHEN insufficient_privilege THEN
  RAISE NOTICE ''PASS: specialty preferences reject cross-organization reads'';
END;';
DO 'BEGIN
  PERFORM public.set_my_specialty_preferences(
    ''30000000-0000-4000-8000-000000000003''::uuid,
    ARRAY[''hvac'', ''hvac'']::text[]
  );
  RAISE EXCEPTION ''Duplicate specialty IDs unexpectedly succeeded'';
EXCEPTION WHEN invalid_parameter_value THEN
  RAISE NOTICE ''PASS: specialty preferences reject duplicate IDs'';
END;';
DO 'BEGIN
  PERFORM public.set_my_specialty_preferences(
    ''30000000-0000-4000-8000-000000000003''::uuid,
    ARRAY[''unknown-specialty'']::text[]
  );
  RAISE EXCEPTION ''Unknown specialty ID unexpectedly succeeded'';
EXCEPTION WHEN invalid_parameter_value THEN
  RAISE NOTICE ''PASS: specialty preferences reject unknown IDs'';
END;';
reset role;

-- Simulate a staged rollout where some rows already carry one half of scope.
alter table public.customers
  add column if not exists organization_id uuid,
  add column if not exists branch_id uuid;

insert into public.customers (id, owner_id, name)
values
  ('c1000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000001', 'legacy private row'),
  ('c1000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000001', 'existing organization only'),
  ('c1000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000001', 'existing branch only'),
  ('c1000000-0000-4000-8000-000000000004', '10000000-0000-4000-8000-000000000001', 'different branch customer'),
  ('c2000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000002', 'second owner legacy row');

update public.customers
   set organization_id = '30000000-0000-4000-8000-000000000003'
 where name = 'existing organization only';
update public.customers
   set branch_id = '40000000-0000-4000-8000-000000000004'
 where name = 'existing branch only';

update public.customers
   set organization_id = '30000000-0000-4000-8000-000000000003',
       branch_id = '50000000-0000-4000-8000-000000000005'
 where name = 'different branch customer';

-- Seed the operational relationship graph before the scope backfill. Several
-- children reference a customer already assigned to a shared organization;
-- they must inherit that exact organization and branch, not the owner's
-- generated personal workspace.
insert into public.customer_devices (
  id, owner_id, customer_id, device_type, brand, model
) values (
  'c4000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000001',
  'c1000000-0000-4000-8000-000000000002',
  'CCTV', 'TestBrand', 'Camera-1'
);
insert into public.work_orders (
  id, owner_id, customer_id, device_id, title
) values (
  'c3000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000001',
  'c1000000-0000-4000-8000-000000000002',
  'c4000000-0000-4000-8000-000000000001',
  'Scoped customer repair'
);
insert into public.work_order_status_history (
  owner_id, work_order_id, old_status, new_status, changed_by
) values (
  '10000000-0000-4000-8000-000000000001',
  'c3000000-0000-4000-8000-000000000001',
  'received', 'diagnosing',
  '10000000-0000-4000-8000-000000000001'
);
insert into public.parts_inventory (
  id, owner_id, name, quantity, reorder_level
) values (
  'c5000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000001',
  'Test replacement part', 10, 2
);
insert into public.inventory_movements (
  owner_id, part_id, movement_type, quantity, created_by
) values (
  '10000000-0000-4000-8000-000000000001',
  'c5000000-0000-4000-8000-000000000001',
  'in', 5, '10000000-0000-4000-8000-000000000001'
);
insert into public.workshop_suppliers (
  id, owner_id, name
) values (
  'c6000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000001',
  'Test supplier'
);
insert into public.purchase_orders (
  id, owner_id, supplier_id, reference
) values (
  'c7000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000001',
  'c6000000-0000-4000-8000-000000000001',
  'PO-SCOPE-1'
);
insert into public.purchase_order_lines (
  id, owner_id, purchase_order_id, part_id, description,
  quantity, unit_cost_minor
) values (
  'c8000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000001',
  'c7000000-0000-4000-8000-000000000001',
  'c5000000-0000-4000-8000-000000000001',
  'Test part line', 2, 100
);
insert into public.purchase_order_receipts (
  owner_id, purchase_order_id, purchase_order_line_id, part_id,
  quantity, received_by
) values (
  '10000000-0000-4000-8000-000000000001',
  'c7000000-0000-4000-8000-000000000001',
  'c8000000-0000-4000-8000-000000000001',
  'c5000000-0000-4000-8000-000000000001',
  1, '10000000-0000-4000-8000-000000000001'
);
insert into public.workshop_invoices (
  id, owner_id, customer_id, work_order_id,
  subtotal_minor, tax_minor, total_minor
) values (
  'c9000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000001',
  'c1000000-0000-4000-8000-000000000002',
  'c3000000-0000-4000-8000-000000000001',
  1000, 100, 1100
);
insert into public.invoice_payments (
  owner_id, invoice_id, amount_minor, method
) values (
  '10000000-0000-4000-8000-000000000001',
  'c9000000-0000-4000-8000-000000000001',
  500, 'cash'
);
insert into public.workshop_expenses (
  owner_id, category, description, amount_minor, supplier_id
) values (
  '10000000-0000-4000-8000-000000000001',
  'parts', 'Test supplier expense', 250,
  'c6000000-0000-4000-8000-000000000001'
);

\ir ../supabase/schema/WORKSHOP_ORGANIZATION_BACKFILL_DRAFT.sql

select (
  (select organization_id from private.legacy_owner_workspaces
    where owner_id = '10000000-0000-4000-8000-000000000001') is not null
  and
  (select organization_id from private.legacy_owner_workspaces
    where owner_id = '20000000-0000-4000-8000-000000000002') is not null
  and
  (select organization_id from private.legacy_owner_workspaces
    where owner_id = '10000000-0000-4000-8000-000000000001')
  <>
  (select organization_id from private.legacy_owner_workspaces
    where owner_id = '20000000-0000-4000-8000-000000000002')
  and
  (select organization_id from private.legacy_owner_workspaces
    where owner_id = '10000000-0000-4000-8000-000000000001')
  <>
  '30000000-0000-4000-8000-000000000003'::uuid
) as personal_workspaces_isolated
\gset
\if :personal_workspaces_isolated
  \echo "PASS: each legacy owner receives a separate personal workspace"
\else
  \echo "FAIL: legacy personal workspaces were not isolated"
  \quit 1
\endif

select exists (
  select 1
    from public.customers c
    join private.legacy_owner_workspaces m on m.owner_id = c.owner_id
   where c.name = 'legacy private row'
     and c.organization_id = m.organization_id
     and c.branch_id = m.default_branch_id
) as private_row_mapped
\gset
\if :private_row_mapped
  \echo "PASS: fully unscoped legacy row mapped to personal workspace"
\else
  \echo "FAIL: fully unscoped legacy row mapped incorrectly"
  \quit 1
\endif

select
  (select (w.organization_id, w.branch_id) =
          (c.organization_id, c.branch_id)
     from public.work_orders w
     join public.customers c on c.id = w.customer_id
    where w.id = 'c3000000-0000-4000-8000-000000000001')
  and
  (select (d.organization_id, d.branch_id) =
          (c.organization_id, c.branch_id)
     from public.customer_devices d
     join public.customers c on c.id = d.customer_id
    where d.id = 'c4000000-0000-4000-8000-000000000001')
  and
  (select (h.organization_id, h.branch_id) =
          (w.organization_id, w.branch_id)
     from public.work_order_status_history h
     join public.work_orders w on w.id = h.work_order_id
    where w.id = 'c3000000-0000-4000-8000-000000000001')
  and
  (select (i.organization_id, i.branch_id) =
          (c.organization_id, c.branch_id)
     from public.workshop_invoices i
     join public.customers c on c.id = i.customer_id
    where i.id = 'c9000000-0000-4000-8000-000000000001')
  and
  (select (p.organization_id, p.branch_id) =
          (i.organization_id, i.branch_id)
     from public.invoice_payments p
     join public.workshop_invoices i on i.id = p.invoice_id
    where i.id = 'c9000000-0000-4000-8000-000000000001')
  as customer_workshop_finance_scope_inherited
\gset
\if :customer_workshop_finance_scope_inherited
  \echo "PASS: customer, device, work order, history, invoice and payment inherit matching scope"
\else
  \echo "FAIL: customer/workshop/finance child scope did not inherit its parent"
  \quit 1
\endif

select exists (
  select 1
    from public.work_orders w
    join public.customer_devices d
      on d.id = w.device_id
     and d.owner_id = w.owner_id
   where w.id = 'c3000000-0000-4000-8000-000000000001'
     and w.customer_id = d.customer_id
     and (w.organization_id, w.branch_id) =
         (d.organization_id, d.branch_id)
) as work_order_device_scope_consistent
\gset
\if :work_order_device_scope_consistent
  \echo "PASS: work order device belongs to the same customer and branch scope"
\else
  \echo "FAIL: work order device/customer scope mismatch"
  \quit 1
\endif

select
  (select (po.organization_id, po.branch_id) =
          (s.organization_id, s.branch_id)
     from public.purchase_orders po
     join public.workshop_suppliers s on s.id = po.supplier_id
    where po.id = 'c7000000-0000-4000-8000-000000000001')
  and
  (select (l.organization_id, l.branch_id) =
          (po.organization_id, po.branch_id)
     from public.purchase_order_lines l
     join public.purchase_orders po on po.id = l.purchase_order_id
    where l.id = 'c8000000-0000-4000-8000-000000000001')
  and
  (select (r.organization_id, r.branch_id) =
          (l.organization_id, l.branch_id)
     from public.purchase_order_receipts r
     join public.purchase_order_lines l on l.id = r.purchase_order_line_id
    where l.id = 'c8000000-0000-4000-8000-000000000001')
  and
  (select (m.organization_id, m.branch_id) =
          (p.organization_id, p.branch_id)
     from public.inventory_movements m
     join public.parts_inventory p on p.id = m.part_id
    where p.id = 'c5000000-0000-4000-8000-000000000001')
  and
  (select (e.organization_id, e.branch_id) =
          (s.organization_id, s.branch_id)
     from public.workshop_expenses e
     join public.workshop_suppliers s on s.id = e.supplier_id
    limit 1)
  as commerce_inventory_scope_inherited
\gset
\if :commerce_inventory_scope_inherited
  \echo "PASS: supplier, purchase order, lines, receipts, inventory and expenses retain matching scope"
\else
  \echo "FAIL: commerce/inventory child scope did not inherit its parent"
  \quit 1
\endif

select count(*) = 13 as all_branch_org_foreign_keys_validated
  from pg_constraint
 where conname in (
   'customers_branch_org_fk',
   'work_orders_branch_org_fk',
   'work_order_status_history_branch_org_fk',
   'parts_inventory_branch_org_fk',
   'customer_devices_branch_org_fk',
   'inventory_movements_branch_org_fk',
   'workshop_suppliers_branch_org_fk',
   'purchase_orders_branch_org_fk',
   'purchase_order_lines_branch_org_fk',
   'purchase_order_receipts_branch_org_fk',
   'workshop_invoices_branch_org_fk',
   'invoice_payments_branch_org_fk',
   'workshop_expenses_branch_org_fk'
 )
 and convalidated
\gset
\if :all_branch_org_foreign_keys_validated
  \echo "PASS: all 13 operational tables enforce validated branch-to-organization foreign keys"
\else
  \echo "FAIL: operational branch-to-organization constraints are missing or unvalidated"
  \quit 1
\endif
do $$
declare
  v_rejected boolean := false;
begin
  begin
    update public.customers
       set branch_id = 'd0000000-0000-4000-8000-00000000000d'
     where id = 'c1000000-0000-4000-8000-000000000002';
  exception when foreign_key_violation then
    v_rejected := true;
  end;
  if not v_rejected then
    raise exception 'Cross-organization branch assignment was not rejected';
  end if;
end;
$$;
\echo "PASS: operational row cannot reference a branch from another organization"

select count(*) = 15 as all_parent_scope_foreign_keys_validated
  from pg_constraint
 where conname in (
   'work_orders_customer_scope_fk',
   'customer_devices_customer_scope_fk',
   'work_orders_device_scope_fk',
   'work_order_status_history_work_order_scope_fk',
   'inventory_movements_part_scope_fk',
   'purchase_orders_supplier_scope_fk',
   'purchase_order_lines_order_scope_fk',
   'purchase_order_lines_part_scope_fk',
   'purchase_order_receipts_order_scope_fk',
   'purchase_order_receipts_line_scope_fk',
   'purchase_order_receipts_part_scope_fk',
   'workshop_invoices_customer_scope_fk',
   'workshop_invoices_order_scope_fk',
   'invoice_payments_invoice_scope_fk',
   'workshop_expenses_supplier_scope_fk'
 )
 and convalidated
\gset
\if :all_parent_scope_foreign_keys_validated
  \echo "PASS: all 15 operational parent-child scope foreign keys are validated"
\else
  \echo "FAIL: parent-child scope foreign keys are missing or unvalidated"
  \quit 1
\endif
do $$
declare
  v_rejected boolean := false;
begin
  begin
    update public.work_orders
       set customer_id = 'c1000000-0000-4000-8000-000000000004',
           device_id = null
     where id = 'c3000000-0000-4000-8000-000000000001';
  exception when foreign_key_violation then
    v_rejected := true;
  end;
  if not v_rejected then
    raise exception 'Cross-branch customer relationship was not rejected';
  end if;
end;
$$;
\echo "PASS: work order cannot be reassigned to a customer in another branch"

select exists (
  select 1 from public.customers
   where name = 'existing organization only'
     and organization_id = '30000000-0000-4000-8000-000000000003'
     and branch_id = '40000000-0000-4000-8000-000000000004'
) as partial_org_preserved
\gset
\if :partial_org_preserved
  \echo "PASS: existing organization preserved and default branch completed"
\else
  \echo "FAIL: partially scoped organization row changed incorrectly"
  \quit 1
\endif

select exists (
  select 1 from public.customers
   where name = 'existing branch only'
     and organization_id = '30000000-0000-4000-8000-000000000003'
     and branch_id = '40000000-0000-4000-8000-000000000004'
) as partial_branch_preserved
\gset
\if :partial_branch_preserved
  \echo "PASS: existing branch preserved and organization derived"
\else
  \echo "FAIL: branch-only row changed incorrectly"
  \quit 1
\endif

select set_config('test.personal_org',
  (select organization_id::text from private.legacy_owner_workspaces
    where owner_id = '10000000-0000-4000-8000-000000000001'), false);
select set_config('test.personal_branch',
  (select default_branch_id::text from private.legacy_owner_workspaces
    where owner_id = '10000000-0000-4000-8000-000000000001'), false);

-- Exercise server-authorized branch creation as the active organization owner.
set role authenticated;
select set_config('request.jwt.claim.sub',
  '10000000-0000-4000-8000-000000000001', false);
select public.create_organization_branch(
  '30000000-0000-4000-8000-000000000003',
  'CI-created service branch', 'CI-SVC'
);
reset role;
select exists (
  select 1 from public.branches
   where organization_id = '30000000-0000-4000-8000-000000000003'
     and name = 'CI-created service branch' and code = 'CI-SVC'
     and not is_default
) as branch_created_by_rpc
\gset
\if :branch_created_by_rpc
  \echo "PASS: authorized branch creation RPC persisted branch"
\else
  \echo "FAIL: branch creation RPC did not persist branch"
  \quit 1
\endif

-- Exercise the real SECURITY DEFINER assignment routine through its public
-- SECURITY INVOKER wrapper, under the authenticated database role.
set role authenticated;
select set_config('request.jwt.claim.sub',
  '10000000-0000-4000-8000-000000000001', false);
select public.set_organization_member_branches(
  '30000000-0000-4000-8000-000000000003',
  '20000000-0000-4000-8000-000000000002',
  array['40000000-0000-4000-8000-000000000004']::uuid[]
);
select public.set_organization_member_branches(
  '30000000-0000-4000-8000-000000000003',
  '70000000-0000-4000-8000-000000000007',
  array['40000000-0000-4000-8000-000000000004']::uuid[]
);
reset role;

select exists (
  select 1 from public.branch_members
   where organization_id = '30000000-0000-4000-8000-000000000003'
     and branch_id = '40000000-0000-4000-8000-000000000004'
     and user_id = '20000000-0000-4000-8000-000000000002'
) as branch_assignment_persisted
\gset
\if :branch_assignment_persisted
  \echo "PASS: branch assignment persisted"
\else
  \echo "FAIL: branch assignment RPC did not persist membership"
  \quit 1
\endif

select exists (
  select 1 from public.branch_member_events
   where organization_id = '30000000-0000-4000-8000-000000000003'
     and member_user_id = '20000000-0000-4000-8000-000000000002'
     and action = 'granted'
) as branch_grant_audited
\gset
\if :branch_grant_audited
  \echo "PASS: branch grant audited"
\else
  \echo "FAIL: branch assignment RPC did not append an audit event"
  \quit 1
\endif

-- Confirm assigned, unassigned and cross-organization access decisions.
set role authenticated;
select set_config('request.jwt.claim.sub',
  '20000000-0000-4000-8000-000000000002', false);

select private.can_access_org_branch(
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
) as assigned_branch_allowed
\gset
\if :assigned_branch_allowed
  \echo "PASS: assigned branch allowed"
\else
  \echo "FAIL: assigned technician denied assigned branch"
  \quit 1
\endif

select not private.can_access_org_branch(
  '30000000-0000-4000-8000-000000000003',
  '50000000-0000-4000-8000-000000000005'
) as unassigned_branch_denied
\gset
\if :unassigned_branch_denied
  \echo "PASS: unassigned branch denied"
\else
  \echo "FAIL: unassigned branch access was allowed"
  \quit 1
\endif

select not private.can_manage_org_branch(
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
) as technician_cannot_manage_assigned_branch
\gset
\if :technician_cannot_manage_assigned_branch
  \echo "PASS: technician cannot manage branch"
\else
  \echo "FAIL: technician unexpectedly manages branch"
  \quit 1
\endif

select not private.can_access_org_branch(
  current_setting('test.personal_org')::uuid,
  current_setting('test.personal_branch')::uuid
) as cross_org_denied
\gset
\if :cross_org_denied
  \echo "PASS: cross-organization branch denied"
\else
  \echo "FAIL: cross-organization branch access was allowed"
  \quit 1
\endif
reset role;

-- A manager may manage only the branch explicitly assigned to them.
set role authenticated;
select set_config('request.jwt.claim.sub',
  '70000000-0000-4000-8000-000000000007', false);
select private.can_manage_org_branch(
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
) as assigned_manager_can_manage
\gset
\if :assigned_manager_can_manage
  \echo "PASS: assigned manager can manage assigned branch"
\else
  \echo "FAIL: assigned manager cannot manage assigned branch"
  \quit 1
\endif

select not private.can_manage_org_branch(
  '30000000-0000-4000-8000-000000000003',
  '50000000-0000-4000-8000-000000000005'
) as manager_cannot_manage_unassigned
\gset
\if :manager_cannot_manage_unassigned
  \echo "PASS: manager cannot manage unassigned branch"
\else
  \echo "FAIL: manager managed an unassigned branch"
  \quit 1
\endif

select not private.can_manage_org_branch(
  '30000000-0000-4000-8000-000000000003',
  null
) as manager_cannot_manage_org_wide
\gset
\if :manager_cannot_manage_org_wide
  \echo "PASS: manager cannot manage organization-wide records"
\else
  \echo "FAIL: manager managed organization-wide records"
  \quit 1
\endif
reset role;

-- Verify the organization/member and branch-assignment read policies:
-- managers can inspect the organization; technicians can inspect only self.
set role authenticated;
select set_config('request.jwt.claim.sub',
  '70000000-0000-4000-8000-000000000007', false);
select count(*) = 6 as manager_can_read_members
  from public.organization_members
 where organization_id = '30000000-0000-4000-8000-000000000003'
\gset
\if :manager_can_read_members
  \echo "PASS: manager can read organization membership"
\else
  \echo "FAIL: manager cannot read organization membership"
  \quit 1
\endif

select count(*) = 2 as manager_can_read_assignments
  from public.branch_members
 where organization_id = '30000000-0000-4000-8000-000000000003'
\gset
\if :manager_can_read_assignments
  \echo "PASS: manager can inspect branch assignments"
\else
  \echo "FAIL: manager cannot inspect branch assignments"
  \quit 1
\endif

select count(*) >= 1 as manager_can_read_branch_audit
  from public.branch_member_events
 where organization_id = '30000000-0000-4000-8000-000000000003'
\gset
\if :manager_can_read_branch_audit
  \echo "PASS: manager can read branch audit events"
\else
  \echo "FAIL: manager cannot read branch audit events"
  \quit 1
\endif
reset role;

-- Create a real audit event in the second tenant, then ensure its manager
-- can see that event but cannot see the first tenant's events.
set role authenticated;
select set_config('request.jwt.claim.sub',
  '60000000-0000-4000-8000-000000000006', false);
select public.set_organization_member_branches(
  'c0000000-0000-4000-8000-00000000000c',
  'b0000000-0000-4000-8000-00000000000b',
  array['d0000000-0000-4000-8000-00000000000d']::uuid[]
);
reset role;

set role authenticated;
select set_config('request.jwt.claim.sub',
  'a0000000-0000-4000-8000-00000000000a', false);
select count(*) = 1 as second_org_manager_sees_own_audit
  from public.branch_member_events
 where organization_id = 'c0000000-0000-4000-8000-00000000000c'
\gset
\if :second_org_manager_sees_own_audit
  \echo "PASS: manager can read audit events in their own organization"
\else
  \echo "FAIL: manager cannot read audit events in their own organization"
  \quit 1
\endif

select count(*) = 0 as second_org_manager_cannot_read_other_org_audit
  from public.branch_member_events
 where organization_id = '30000000-0000-4000-8000-000000000003'
\gset
\if :second_org_manager_cannot_read_other_org_audit
  \echo "PASS: manager cannot read another organization's audit events"
\else
  \echo "FAIL: manager read another organization's audit events"
  \quit 1
\endif
select count(*) = 3 as second_org_manager_sees_own_members
  from public.organization_members
 where organization_id = 'c0000000-0000-4000-8000-00000000000c'
\gset
\if :second_org_manager_sees_own_members
  \echo "PASS: manager sees members in own organization"
\else
  \echo "FAIL: manager cannot see own organization members"
  \quit 1
\endif

select count(*) = 0 as second_org_manager_cannot_read_other_org_members
  from public.organization_members
 where organization_id = '30000000-0000-4000-8000-000000000003'
\gset
\if :second_org_manager_cannot_read_other_org_members
  \echo "PASS: manager cannot read another organization's members"
\else
  \echo "FAIL: manager read another organization's members"
  \quit 1
\endif

select count(*) = 1 as second_org_manager_sees_own_branch_assignments
  from public.branch_members
 where organization_id = 'c0000000-0000-4000-8000-00000000000c'
\gset
\if :second_org_manager_sees_own_branch_assignments
  \echo "PASS: manager sees branch assignments in own organization"
\else
  \echo "FAIL: manager cannot see own branch assignments"
  \quit 1
\endif

select count(*) = 0 as second_org_manager_cannot_read_other_org_assignments
  from public.branch_members
 where organization_id = '30000000-0000-4000-8000-000000000003'
\gset
\if :second_org_manager_cannot_read_other_org_assignments
  \echo "PASS: manager cannot read another organization's branch assignments"
\else
  \echo "FAIL: manager read another organization's branch assignments"
  \quit 1
\endif
reset role;

set role authenticated;
select set_config('request.jwt.claim.sub',
  '20000000-0000-4000-8000-000000000002', false);
select count(*) = 1 as technician_sees_own_membership
  from public.organization_members
 where organization_id = '30000000-0000-4000-8000-000000000003'
\gset
\if :technician_sees_own_membership
  \echo "PASS: technician sees only own organization membership row"
\else
  \echo "FAIL: technician membership read scope is not self-only"
  \quit 1
\endif

select count(*) = 1 as technician_sees_own_assignment
  from public.branch_members
 where organization_id = '30000000-0000-4000-8000-000000000003'
\gset
\if :technician_sees_own_assignment
  \echo "PASS: technician sees only own branch assignment"
\else
  \echo "FAIL: technician branch assignment read scope is not self-only"
  \quit 1
\endif

select count(*) = 0 as technician_cannot_read_branch_audit
  from public.branch_member_events
 where organization_id = '30000000-0000-4000-8000-000000000003'
\gset
\if :technician_cannot_read_branch_audit
  \echo "PASS: technician cannot read manager branch audit events"
\else
  \echo "FAIL: technician read manager-only branch audit events"
  \quit 1
\endif
reset role;

-- Revoke branch access and verify both deletion and the audit event.
set role authenticated;
select set_config('request.jwt.claim.sub',
  '10000000-0000-4000-8000-000000000001', false);
select public.set_organization_member_branches(
  '30000000-0000-4000-8000-000000000003',
  '20000000-0000-4000-8000-000000000002',
  array[]::uuid[]
);
reset role;

select not exists (
  select 1 from public.branch_members
   where organization_id = '30000000-0000-4000-8000-000000000003'
     and branch_id = '40000000-0000-4000-8000-000000000004'
     and user_id = '20000000-0000-4000-8000-000000000002'
) as branch_assignment_revoked
\gset
\if :branch_assignment_revoked
  \echo "PASS: branch assignment revoked"
\else
  \echo "FAIL: branch revocation did not remove assignment"
  \quit 1
\endif

select exists (
  select 1 from public.branch_member_events
   where organization_id = '30000000-0000-4000-8000-000000000003'
     and branch_id = '40000000-0000-4000-8000-000000000004'
     and member_user_id = '20000000-0000-4000-8000-000000000002'
     and action = 'revoked'
) as branch_revocation_audited
\gset
\if :branch_revocation_audited
  \echo "PASS: branch revocation audited"
\else
  \echo "FAIL: branch revocation audit event missing"
  \quit 1
\endif

-- Suspended memberships must lose every organization/branch capability.
-- Preserve the self-readable membership/assignment rows so the user can see
-- their own suspended status, while active authorization predicates deny use.
set role authenticated;
select set_config('request.jwt.claim.sub',
  '10000000-0000-4000-8000-000000000001', false);
select public.set_organization_member_branches(
  '30000000-0000-4000-8000-000000000003',
  '20000000-0000-4000-8000-000000000002',
  array['40000000-0000-4000-8000-000000000004']::uuid[]
);
reset role;

update public.organization_members
   set membership_status = 'suspended'
 where organization_id = '30000000-0000-4000-8000-000000000003'
   and user_id = '20000000-0000-4000-8000-000000000002';

set role authenticated;
select set_config('request.jwt.claim.sub',
  '20000000-0000-4000-8000-000000000002', false);
select not private.is_active_org_member(
  '30000000-0000-4000-8000-000000000003'
) as suspended_membership_inactive
\gset
\if :suspended_membership_inactive
  \echo "PASS: suspended membership is not active"
\else
  \echo "FAIL: suspended membership remained active"
  \quit 1
\endif

select not private.can_access_org_branch(
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
) as suspended_branch_access_denied
\gset
\if :suspended_branch_access_denied
  \echo "PASS: suspended member denied branch access"
\else
  \echo "FAIL: suspended member retained branch access"
  \quit 1
\endif

select not private.can_manage_org_branch(
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
) as suspended_branch_management_denied
\gset
\if :suspended_branch_management_denied
  \echo "PASS: suspended member denied branch management"
\else
  \echo "FAIL: suspended member retained branch management"
  \quit 1
\endif

select count(*) = 1 as suspended_member_can_read_own_status
  from public.organization_members
 where organization_id = '30000000-0000-4000-8000-000000000003'
\gset
\if :suspended_member_can_read_own_status
  \echo "PASS: suspended member can still read own membership status"
\else
  \echo "FAIL: suspended member cannot read own membership status"
  \quit 1
\endif

select count(*) = 1 as suspended_member_can_read_own_assignment
  from public.branch_members
 where organization_id = '30000000-0000-4000-8000-000000000003'
\gset
\if :suspended_member_can_read_own_assignment
  \echo "PASS: suspended member can inspect own branch assignment without access rights"
\else
  \echo "FAIL: suspended member cannot inspect own branch assignment"
  \quit 1
\endif

select count(*) = 0 as suspended_audit_hidden
  from public.branch_member_events
 where organization_id = '30000000-0000-4000-8000-000000000003'
\gset
\if :suspended_audit_hidden
  \echo "PASS: suspended member cannot read branch audit events"
\else
  \echo "FAIL: suspended member can still read branch audit events"
  \quit 1
\endif
reset role;

-- Restore fixture state so the shell-level negative RPC tests can continue
-- exercising the active-member branch-validation path independently.
update public.organization_members
   set membership_status = 'active'
 where organization_id = '30000000-0000-4000-8000-000000000003'
   and user_id = '20000000-0000-4000-8000-000000000002';

select 'PASS: PostgreSQL draft integration, tenant isolation and suspended-member checks completed' as result;


-- Apply the organization/branch RLS transition only after the complete legacy
-- backfill and all existing baseline membership tests have passed.
\ir ../supabase/schema/OPERATIONAL_MULTI_MEMBER_RELATIONS_DRAFT.sql
\ir ../supabase/schema/OPERATIONAL_SCOPE_RPCS_DRAFT.sql
\ir ../supabase/schema/OPERATIONAL_SCOPE_POLICIES_DRAFT.sql

-- Technician access is limited to explicitly assigned branches, even when
-- the row owner is another member of the same organization.
insert into public.branch_members (organization_id, branch_id, user_id)
values
  ('30000000-0000-4000-8000-000000000003',
   '40000000-0000-4000-8000-000000000004',
   '20000000-0000-4000-8000-000000000002')
on conflict (branch_id, user_id) do nothing;

set role authenticated;
select set_config('request.jwt.claim.sub',
  '20000000-0000-4000-8000-000000000002', false);
select count(*) = 1 as technician_reads_assigned_branch_customer
  from public.customers
 where id = 'c1000000-0000-4000-8000-000000000002'
\gset
\if :technician_reads_assigned_branch_customer
  \echo "PASS: technician reads customer in assigned branch"
\else
  \echo "FAIL: technician cannot read customer in assigned branch"
  \quit 1
\endif

select count(*) = 0 as technician_cannot_read_unassigned_branch_customer
  from public.customers
 where id = 'c1000000-0000-4000-8000-000000000004'
\gset
\if :technician_cannot_read_unassigned_branch_customer
  \echo "PASS: technician cannot read customer in unassigned branch"
\else
  \echo "FAIL: technician read customer in unassigned branch"
  \quit 1
\endif

insert into public.customers (
  id, owner_id, organization_id, branch_id, name
) values (
  'c9000000-0000-4000-8000-000000000001',
  '20000000-0000-4000-8000-000000000002',
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004',
  'Technician-created scoped customer'
);
select count(*) = 1 as technician_can_create_assigned_branch_customer
  from public.customers
 where id = 'c9000000-0000-4000-8000-000000000001'
\gset
\if :technician_can_create_assigned_branch_customer
  \echo "PASS: technician creates customer in assigned branch"
\else
  \echo "FAIL: technician cannot create customer in assigned branch"
  \quit 1
\endif

with changed as (
  update public.customers
     set name = 'Technician-updated scoped customer'
   where id = 'c9000000-0000-4000-8000-000000000001'
  returning id
)
select count(*) = 1 as technician_can_update_assigned_branch_customer
  from changed
\gset
\if :technician_can_update_assigned_branch_customer
  \echo "PASS: technician updates customer in assigned branch"
\else
  \echo "FAIL: technician cannot update customer in assigned branch"
  \quit 1
\endif

with removed as (
  delete from public.customers
   where id = 'c9000000-0000-4000-8000-000000000001'
  returning id
)
select count(*) = 0 as technician_cannot_delete_customer
  from removed
\gset
\if :technician_cannot_delete_customer
  \echo "PASS: technician cannot delete customer"
\else
  \echo "FAIL: technician deleted customer without manager role"
  \quit 1
\endif
reset role;

-- A member of a different organization cannot see any rows in this tenant.
set role authenticated;
select set_config('request.jwt.claim.sub',
  'a0000000-0000-4000-8000-00000000000a', false);
select count(*) = 0 as other_org_manager_cannot_read_operational_customers
  from public.customers
 where organization_id = '30000000-0000-4000-8000-000000000003'
\gset
\if :other_org_manager_cannot_read_operational_customers
  \echo "PASS: cross-organization operational customer reads are denied"
\else
  \echo "FAIL: another organization's manager read operational customers"
  \quit 1
\endif
reset role;

-- Confirm that the transition removed the legacy permissive policies rather
-- than leaving an OR-combined owner policy alongside the scoped policy.
select count(*) = 0 as no_legacy_customer_owner_policies
  from pg_policies
 where schemaname = 'public'
   and tablename = 'customers'
   and policyname like '%owner%'
\gset
\if :no_legacy_customer_owner_policies
  \echo "PASS: legacy customer owner policies were removed"
\else
  \echo "FAIL: a permissive legacy customer owner policy remains"
  \quit 1
\endif

select 'PASS: operational organization/branch RLS policy integration tests completed' as result;


-- Assert that the complete operational surface is RLS-enabled and has a
-- branch-aware SELECT policy, not only the customer table used above.
select count(*) = 13 as all_operational_tables_have_rls
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'public'
   and c.relname = any(array[
     'customers','work_orders','work_order_status_history','parts_inventory',
     'customer_devices','inventory_movements','workshop_suppliers',
     'purchase_orders','purchase_order_lines','purchase_order_receipts',
     'workshop_invoices','invoice_payments','workshop_expenses'
   ])
   and c.relrowsecurity
\gset
\if :all_operational_tables_have_rls
  \echo "PASS: RLS is enabled on all 13 operational tables"
\else
  \echo "FAIL: one or more operational tables lack RLS"
  \quit 1
\endif

select count(*) = 13 as all_operational_tables_have_scope_read_policy
  from pg_policies
 where schemaname = 'public'
   and tablename = any(array[
     'customers','work_orders','work_order_status_history','parts_inventory',
     'customer_devices','inventory_movements','workshop_suppliers',
     'purchase_orders','purchase_order_lines','purchase_order_receipts',
     'workshop_invoices','invoice_payments','workshop_expenses'
   ])
   and policyname like '%scope_read'
\gset
\if :all_operational_tables_have_scope_read_policy
  \echo "PASS: all 13 operational tables have branch-aware read policies"
\else
  \echo "FAIL: one or more operational tables lack a scoped read policy"
  \quit 1
\endif
select count(*) = 0 as no_legacy_owner_policies_remain
  from pg_policies
 where schemaname = 'public'
   and tablename = any(array[
     'customers','work_orders','work_order_status_history','parts_inventory',
     'customer_devices','inventory_movements','workshop_suppliers',
     'purchase_orders','purchase_order_lines','purchase_order_receipts',
     'workshop_invoices','invoice_payments','workshop_expenses'
   ])
   and policyname ilike '%owner%'
\gset
\if :no_legacy_owner_policies_remain
  \echo "PASS: no legacy owner-only permissive policies remain on operational tables"
\else
  \echo "FAIL: legacy owner-only policy remains on an operational table"
  \quit 1
\endif


-- Seed a part created by the organization owner in the same shared branch.
insert into public.parts_inventory (
  id, owner_id, organization_id, branch_id, name, quantity, reorder_level
) values (
  'c5000000-0000-4000-8000-000000000002',
  '10000000-0000-4000-8000-000000000001',
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004',
  'Shared branch stock item', 10, 2
);

-- Multi-member relation proof: a technician can create a device and repair
-- order for a customer originally entered by another organization member.
-- Parent identity is org+branch, while owner_id records the row creator.
set role authenticated;
select set_config('request.jwt.claim.sub',
  '20000000-0000-4000-8000-000000000002', false);
insert into public.customer_devices (
  id, owner_id, customer_id, organization_id, branch_id,
  device_type, brand, model
) values (
  'ca000000-0000-4000-8000-000000000001',
  '20000000-0000-4000-8000-000000000002',
  'c1000000-0000-4000-8000-000000000002',
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004',
  'CCTV', 'MemberBrand', 'MemberCamera'
);
insert into public.work_orders (
  owner_id, customer_id, device_id, organization_id, branch_id, title
) values (
  '20000000-0000-4000-8000-000000000002',
  'c1000000-0000-4000-8000-000000000002',
  'ca000000-0000-4000-8000-000000000001',
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004',
  'Technician-created repair for shared customer'
)
returning id as technician_work_order_id
\gset
select count(*) = 1 as technician_can_read_cross_creator_work_order
  from public.work_orders
 where id = :'technician_work_order_id'
\gset
\if :technician_can_read_cross_creator_work_order
  \echo "PASS: technician creates a work order for another member's customer"
\else
  \echo "FAIL: cross-creator work order was not visible in assigned branch"
  \quit 1
\endif

select public.transition_work_order_status_scoped(
  :'technician_work_order_id'::uuid,
  'diagnosing',
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
);
select count(*) = 1 as technician_scoped_status_history_written
  from public.work_order_status_history
 where work_order_id = :'technician_work_order_id'::uuid
   and new_status = 'diagnosing'
   and changed_by = '20000000-0000-4000-8000-000000000002'
   and organization_id = '30000000-0000-4000-8000-000000000003'
   and branch_id = '40000000-0000-4000-8000-000000000004'
\gset
\if :technician_scoped_status_history_written
  \echo "PASS: scoped status RPC writes actor-attributed history atomically"
\else
  \echo "FAIL: scoped status history row is missing or incorrectly scoped"
  \quit 1
\endif

select public.record_inventory_movement_scoped(
  'c5000000-0000-4000-8000-000000000002',
  'out',
  3,
  'Technician branch-scoped stock issue',
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
);
select count(*) = 1 as technician_scoped_stock_ledger_written
  from public.inventory_movements
 where part_id = 'c5000000-0000-4000-8000-000000000002'
   and owner_id = '20000000-0000-4000-8000-000000000002'
   and movement_type = 'out'
   and quantity = 3
   and organization_id = '30000000-0000-4000-8000-000000000003'
   and branch_id = '40000000-0000-4000-8000-000000000004'
\gset
\if :technician_scoped_stock_ledger_written
  \echo "PASS: technician records a scoped stock ledger movement"
\else
  \echo "FAIL: scoped stock ledger movement is missing"
  \quit 1
\endif
select count(*) = 1 as scoped_stock_balance_decreased
  from public.parts_inventory
 where id = 'c5000000-0000-4000-8000-000000000002'
   and quantity = 7
\gset
\if :scoped_stock_balance_decreased
  \echo "PASS: scoped stock movement updates balance atomically"
\else
  \echo "FAIL: scoped stock balance was not updated"
  \quit 1
\endif

select public.create_inventory_part_scoped(
  'Technician-created branch item',
  4,
  1,
  'TECH-SCOPE-1',
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
) as scoped_created_part_id
\gset
select count(*) = 1 as technician_created_part_in_assigned_branch
  from public.parts_inventory
 where id = :'scoped_created_part_id'::uuid
   and owner_id = '20000000-0000-4000-8000-000000000002'
   and quantity = 4
\gset
\if :technician_created_part_in_assigned_branch
  \echo "PASS: technician creates an inventory item in assigned branch"
\else
  \echo "FAIL: scoped inventory item was not created"
  \quit 1
\endif
select count(*) = 1 as opening_balance_ledger_created
  from public.inventory_movements
 where part_id = :'scoped_created_part_id'::uuid
   and movement_type = 'in'
   and quantity = 4
   and note = 'Opening balance'
\gset
\if :opening_balance_ledger_created
  \echo "PASS: opening inventory balance is recorded in ledger"
\else
  \echo "FAIL: opening inventory ledger entry is missing"
  \quit 1
\endif

select public.issue_part_to_work_order_scoped(
  :'technician_work_order_id'::uuid,
  'c5000000-0000-4000-8000-000000000002',
  2,
  'Technician issued parts to shared customer order',
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
);
select count(*) = 1 as scoped_work_order_part_issue_recorded
  from public.inventory_movements
 where part_id = 'c5000000-0000-4000-8000-000000000002'
   and work_order_id = :'technician_work_order_id'::uuid
   and owner_id = '20000000-0000-4000-8000-000000000002'
   and movement_type = 'out'
   and quantity = 2
\gset
\if :scoped_work_order_part_issue_recorded
  \echo "PASS: technician issues a part to another member's work order"
\else
  \echo "FAIL: scoped work-order part issue ledger row is missing"
  \quit 1
\endif
select count(*) = 1 as work_order_part_issue_decrements_stock
  from public.parts_inventory
 where id = 'c5000000-0000-4000-8000-000000000002'
   and quantity = 5
\gset
\if :work_order_part_issue_decrements_stock
  \echo "PASS: work-order part issue decrements stock atomically"
\else
  \echo "FAIL: work-order part issue did not decrement stock"
  \quit 1
\endif


DO $stock_guard$
BEGIN
  BEGIN
    PERFORM public.record_inventory_movement_scoped(
      'c5000000-0000-4000-8000-000000000002',
      'out', 6, 'Insufficient stock test',
      '30000000-0000-4000-8000-000000000003',
      '40000000-0000-4000-8000-000000000004'
    );
    RAISE EXCEPTION 'Scoped inventory movement unexpectedly made stock negative';
  EXCEPTION WHEN invalid_parameter_value THEN
    RAISE NOTICE 'PASS: scoped inventory movement rejects insufficient stock';
  END;
END;
$stock_guard$;

reset role;
insert into public.branch_members (organization_id, branch_id, user_id)
values (
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004',
  '70000000-0000-4000-8000-000000000007'
)
on conflict (branch_id, user_id) do nothing;
insert into public.workshop_suppliers (
  id, owner_id, organization_id, branch_id, name
) values (
  'c6000000-0000-4000-8000-000000000002',
  '10000000-0000-4000-8000-000000000001',
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004',
  'Shared branch supplier'
);

set role authenticated;
select set_config('request.jwt.claim.sub',
  '70000000-0000-4000-8000-000000000007', false);

-- The Flutter supplier form writes directly to workshop_suppliers. Prove that
-- the branch-scoped RLS policy admits managers/accountants, but not technicians.
insert into public.workshop_suppliers (
  id, owner_id, organization_id, branch_id, name
) values (
  'c6000000-0000-4000-8000-000000000003',
  '70000000-0000-4000-8000-000000000007',
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004',
  'Manager-created branch supplier'
);
select count(*) = 1 as manager_can_create_branch_supplier
  from public.workshop_suppliers
 where id = 'c6000000-0000-4000-8000-000000000003'
   and owner_id = '70000000-0000-4000-8000-000000000007'
   and organization_id = '30000000-0000-4000-8000-000000000003'
   and branch_id = '40000000-0000-4000-8000-000000000004'
\gset
\if :manager_can_create_branch_supplier
  \echo "PASS: manager can create a supplier in the assigned branch"
\else
  \echo "FAIL: manager supplier creation was denied"
  \quit 1
\endif

select set_config('request.jwt.claim.sub',
  '20000000-0000-4000-8000-000000000002', false);
DO $supplier_role_guard$
BEGIN
  BEGIN
    INSERT INTO public.workshop_suppliers (
      id, owner_id, organization_id, branch_id, name
    ) VALUES (
      'c6000000-0000-4000-8000-000000000004',
      '20000000-0000-4000-8000-000000000002',
      '30000000-0000-4000-8000-000000000003',
      '40000000-0000-4000-8000-000000000004',
      'Technician supplier must be rejected'
    );
    RAISE EXCEPTION 'Technician unexpectedly created a supplier';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS: supplier RLS denies technician create';
  END;
END;
$supplier_role_guard$;

select set_config('request.jwt.claim.sub',
  '70000000-0000-4000-8000-000000000007', false);

select public.create_workshop_invoice_scoped(
  'c1000000-0000-4000-8000-000000000002',
  :'technician_work_order_id'::uuid,
  1000,
  100,
  null,
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
) as scoped_invoice_id
\gset
select count(*) = 1 as manager_created_invoice_for_shared_customer
  from public.workshop_invoices
 where id = :'scoped_invoice_id'::uuid
   and owner_id = '70000000-0000-4000-8000-000000000007'
   and customer_id = 'c1000000-0000-4000-8000-000000000002'
\gset
\if :manager_created_invoice_for_shared_customer
  \echo "PASS: manager creates invoice for another member's customer and work order"
\else
  \echo "FAIL: scoped invoice creation failed across record creators"
  \quit 1
\endif

select public.record_invoice_payment_scoped(
  :'scoped_invoice_id'::uuid,
  400,
  'cash',
  'BRANCH-PAY-1',
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
) as scoped_payment_id
\gset
select count(*) = 1 as manager_payment_written
  from public.invoice_payments
 where id = :'scoped_payment_id'::uuid
   and owner_id = '70000000-0000-4000-8000-000000000007'
   and invoice_id = :'scoped_invoice_id'::uuid
\gset
\if :manager_payment_written
  \echo "PASS: manager records a payment on a shared branch invoice"
\else
  \echo "FAIL: scoped invoice payment was not written"
  \quit 1
\endif
select count(*) = 1 as invoice_status_partially_paid
  from public.workshop_invoices
 where id = :'scoped_invoice_id'::uuid
   and status = 'partially_paid'
\gset
\if :invoice_status_partially_paid
  \echo "PASS: payment atomically updates invoice status"
\else
  \echo "FAIL: invoice status did not update after payment"
  \quit 1
\endif

DO $overpay$
DECLARE
  v_invoice_id uuid;
BEGIN
  SELECT id INTO v_invoice_id
    FROM public.workshop_invoices
   WHERE organization_id = '30000000-0000-4000-8000-000000000003'
     AND branch_id = '40000000-0000-4000-8000-000000000004'
     AND status = 'partially_paid'
   ORDER BY created_at DESC
   LIMIT 1;
  BEGIN
    PERFORM public.record_invoice_payment_scoped(
      v_invoice_id, 800, 'cash', 'OVERPAY-TEST',
      '30000000-0000-4000-8000-000000000003',
      '40000000-0000-4000-8000-000000000004'
    );
    RAISE EXCEPTION 'Scoped payment unexpectedly exceeded invoice balance';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'PASS: scoped payment RPC rejects overpayment';
  END;
  BEGIN
    PERFORM public.void_workshop_invoice_scoped(
      v_invoice_id,
      '30000000-0000-4000-8000-000000000003',
      '40000000-0000-4000-8000-000000000004'
    );
    RAISE EXCEPTION 'Partially paid scoped invoice was unexpectedly voided';
  EXCEPTION WHEN invalid_parameter_value THEN
    RAISE NOTICE 'PASS: scoped invoice with payment cannot be voided';
  END;
END;
$overpay$;


select public.create_workshop_invoice_scoped(
  'c1000000-0000-4000-8000-000000000002',
  null,
  500,
  0,
  null,
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
) as scoped_void_invoice_id
\gset
select public.void_workshop_invoice_scoped(
  :'scoped_void_invoice_id'::uuid,
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
);
select count(*) = 1 as unpaid_invoice_voided
  from public.workshop_invoices
 where id = :'scoped_void_invoice_id'::uuid
   and status = 'void'
\gset
\if :unpaid_invoice_voided
  \echo "PASS: manager voids an unpaid invoice in assigned branch"
\else
  \echo "FAIL: unpaid invoice was not voided"
  \quit 1
\endif

select public.create_workshop_expense_scoped(
  'parts',
  'Shared branch repair supplies',
  250,
  'c6000000-0000-4000-8000-000000000002',
  'BRANCH-EXP-1',
  now(),
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
) as scoped_expense_id
\gset
select count(*) = 1 as manager_expense_written
  from public.workshop_expenses
 where id = :'scoped_expense_id'::uuid
   and owner_id = '70000000-0000-4000-8000-000000000007'
   and supplier_id = 'c6000000-0000-4000-8000-000000000002'
\gset
\if :manager_expense_written
  \echo "PASS: manager creates a supplier-linked branch expense"
\else
  \echo "FAIL: scoped branch expense was not written"
  \quit 1
\endif

select public.get_workshop_financial_summary_scoped(
  '2026-12-01T00:00:00Z',
  '2027-01-01T00:00:00Z',
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
) as scoped_summary_json
\gset
select
  (:'scoped_summary_json'::jsonb->>'invoiced_minor')::numeric = 2200
  and (:'scoped_summary_json'::jsonb->>'received_minor')::numeric = 900
  and (:'scoped_summary_json'::jsonb->>'outstanding_minor')::numeric = 1300
  and (:'scoped_summary_json'::jsonb->>'expenses_minor')::numeric = 250
  as scoped_financial_summary_correct
\gset
\if :scoped_financial_summary_correct
  \echo "PASS: financial summary aggregates only the selected branch"
\else
  \echo "FAIL: branch financial summary is incorrect"
  \quit 1
\endif

select public.create_purchase_order_scoped(
  'c6000000-0000-4000-8000-000000000002',
  'PO-SCOPE-1',
  'Branch-scoped purchase order test',
  '[{"part_id":"c5000000-0000-4000-8000-000000000002","description":"Shared stock item","quantity":5,"unit_cost_minor":50}]'::jsonb,
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
) as scoped_purchase_order_id
\gset
select public.submit_purchase_order_scoped(
  :'scoped_purchase_order_id'::uuid,
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
);
select id as scoped_purchase_order_line_id
  from public.purchase_order_lines
 where purchase_order_id = :'scoped_purchase_order_id'::uuid
\gset
DO $receipt_guard$
DECLARE
  v_line_id uuid;
BEGIN
  SELECT l.id INTO v_line_id
    FROM public.purchase_order_lines l
    JOIN public.purchase_orders po ON po.id = l.purchase_order_id
   WHERE po.reference = 'PO-SCOPE-1'
     AND po.organization_id = '30000000-0000-4000-8000-000000000003'
     AND po.branch_id = '40000000-0000-4000-8000-000000000004';
  BEGIN
    PERFORM public.receive_purchase_order_line_scoped(
      v_line_id, 6,
      '30000000-0000-4000-8000-000000000003',
      '40000000-0000-4000-8000-000000000004'
    );
    RAISE EXCEPTION 'Scoped receipt unexpectedly exceeded ordered quantity';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'PASS: scoped receipt rejects quantity above ordered amount';
  END;
END;
$receipt_guard$;

select public.receive_purchase_order_line_scoped(
  :'scoped_purchase_order_line_id'::uuid,
  2,
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
);
select count(*) = 1 as purchase_order_partial_receipt_state
  from public.purchase_orders
 where id = :'scoped_purchase_order_id'::uuid
   and status = 'partially_received'
\gset
\if :purchase_order_partial_receipt_state
  \echo "PASS: scoped purchase order moves to partially received"
\else
  \echo "FAIL: purchase order partial receipt status is incorrect"
  \quit 1
\endif
select public.receive_purchase_order_line_scoped(
  :'scoped_purchase_order_line_id'::uuid,
  3,
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
);
select count(*) = 1 as purchase_order_fully_received
  from public.purchase_orders
 where id = :'scoped_purchase_order_id'::uuid
   and status = 'received'
\gset
\if :purchase_order_fully_received
  \echo "PASS: scoped purchase order closes after all quantities received"
\else
  \echo "FAIL: fully received purchase order did not close"
  \quit 1
\endif
select exists (
  select 1
    from public.purchase_order_lines l
   where l.id = :'scoped_purchase_order_line_id'::uuid
     and l.quantity = 5
     and l.received_quantity = 5
     and (
       select coalesce(sum(r.quantity), 0)
         from public.purchase_order_receipts r
        where r.purchase_order_line_id = l.id
          and r.organization_id = l.organization_id
          and r.branch_id = l.branch_id
     ) = 5
) as purchase_receipts_and_stock_match
\gset
\if :purchase_receipts_and_stock_match
  \echo "PASS: purchase receipts reconcile ordered and received quantities"
\else
  \echo "FAIL: purchase receipt quantities do not reconcile"
  \quit 1
\endif
select count(*) = 1 as received_stock_balance_correct
  from public.parts_inventory
 where id = 'c5000000-0000-4000-8000-000000000002'
   and quantity = 10
\gset
\if :received_stock_balance_correct
  \echo "PASS: purchase receipts update branch stock atomically"
\else
  \echo "FAIL: stock balance does not match purchase receipts"
  \quit 1
\endif

select public.create_purchase_order_scoped(
  'c6000000-0000-4000-8000-000000000002',
  'PO-SCOPE-CANCEL',
  null,
  '[{"part_id":"c5000000-0000-4000-8000-000000000002","description":"Cancel test","quantity":1,"unit_cost_minor":50}]'::jsonb,
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
) as scoped_cancel_order_id
\gset
select public.cancel_purchase_order_scoped(
  :'scoped_cancel_order_id'::uuid,
  '30000000-0000-4000-8000-000000000003',
  '40000000-0000-4000-8000-000000000004'
);
select count(*) = 1 as draft_purchase_order_cancelled
  from public.purchase_orders
 where id = :'scoped_cancel_order_id'::uuid
   and status = 'cancelled'
\gset
\if :draft_purchase_order_cancelled
  \echo "PASS: manager cancels an unreceived draft purchase order"
\else
  \echo "FAIL: draft purchase order was not cancelled"
  \quit 1
\endif
reset role;

select not private.can_access_org_branch(
  '30000000-0000-4000-8000-000000000003',
  '50000000-0000-4000-8000-000000000005',
  array['owner','admin','manager','technician']::text[]
) as technician_scoped_status_denied_for_unassigned_branch
\gset
\if :technician_scoped_status_denied_for_unassigned_branch
  \echo "PASS: scoped status authorization rejects unassigned branch"
\else
  \echo "FAIL: technician authorization predicate allowed unassigned branch"
  \quit 1
\endif

reset role;

select count(*) = 16 as all_multi_member_relationship_fks_validated
  from pg_constraint
 where conname in ('work_orders_customer_org_branch_fk', 'customer_devices_customer_org_branch_fk', 'work_orders_device_customer_org_branch_fk', 'work_order_history_order_org_branch_fk', 'inventory_movements_part_org_branch_fk', 'inventory_movements_order_org_branch_fk', 'purchase_orders_supplier_org_branch_fk', 'purchase_order_lines_order_org_branch_fk', 'purchase_order_lines_part_org_branch_fk', 'purchase_order_receipts_order_org_branch_fk', 'purchase_order_receipts_line_org_branch_fk', 'purchase_order_receipts_part_org_branch_fk', 'workshop_invoices_customer_org_branch_fk', 'workshop_invoices_order_org_branch_fk', 'invoice_payments_invoice_org_branch_fk', 'workshop_expenses_supplier_org_branch_fk')
   and convalidated
\gset
\if :all_multi_member_relationship_fks_validated
  \echo "PASS: all 16 multi-member parent relationships are validated"
\else
  \echo "FAIL: multi-member parent relationship constraints are incomplete"
  \quit 1
\endif


select count(*) = 16 as multi_member_fks_do_not_bind_creator
  from pg_constraint
 where conname in (
  'work_orders_customer_org_branch_fk',
  'customer_devices_customer_org_branch_fk',
  'work_orders_device_customer_org_branch_fk',
  'work_order_history_order_org_branch_fk',
  'inventory_movements_part_org_branch_fk',
  'inventory_movements_order_org_branch_fk',
  'purchase_orders_supplier_org_branch_fk',
  'purchase_order_lines_order_org_branch_fk',
  'purchase_order_lines_part_org_branch_fk',
  'purchase_order_receipts_order_org_branch_fk',
  'purchase_order_receipts_line_org_branch_fk',
  'purchase_order_receipts_part_org_branch_fk',
  'workshop_invoices_customer_org_branch_fk',
  'workshop_invoices_order_org_branch_fk',
  'invoice_payments_invoice_org_branch_fk',
  'workshop_expenses_supplier_org_branch_fk'
 )
   and convalidated
   and pg_get_constraintdef(oid) not ilike '%owner_id%'
\gset
\if :multi_member_fks_do_not_bind_creator
  \echo "PASS: parent relationships use organization and branch, not creator identity"
\else
  \echo "FAIL: a parent relationship still binds owner_id"
  \quit 1
\endif

select count(*) = 13 as creator_account_deletion_is_restricted
  from pg_constraint
 where conname in ('customers_owner_id_fkey', 'work_orders_owner_id_fkey', 'work_order_status_history_owner_id_fkey', 'parts_inventory_owner_id_fkey', 'customer_devices_owner_id_fkey', 'inventory_movements_owner_id_fkey', 'workshop_suppliers_owner_id_fkey', 'purchase_orders_owner_id_fkey', 'purchase_order_lines_owner_id_fkey', 'purchase_order_receipts_owner_id_fkey', 'workshop_invoices_owner_id_fkey', 'invoice_payments_owner_id_fkey', 'workshop_expenses_owner_id_fkey')
   and contype = 'f'
   and confdeltype = 'r'
   and convalidated
\gset
\if :creator_account_deletion_is_restricted
  \echo "PASS: creator account deletion cannot cascade operational records"
\else
  \echo "FAIL: creator account foreign keys are not restrictive"
  \quit 1
\endif
