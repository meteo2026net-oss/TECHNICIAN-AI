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
  ('20000000-0000-4000-8000-000000000002', 'member-b@example.test', now())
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
   '20000000-0000-4000-8000-000000000002', 'technician', 'active');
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

-- Simulate a staged rollout where some rows already carry one half of scope.
alter table public.customers
  add column if not exists organization_id uuid,
  add column if not exists branch_id uuid;

insert into public.customers (owner_id, name)
values
  ('10000000-0000-4000-8000-000000000001', 'legacy private row'),
  ('10000000-0000-4000-8000-000000000001', 'existing organization only'),
  ('10000000-0000-4000-8000-000000000001', 'existing branch only'),
  ('20000000-0000-4000-8000-000000000002', 'second owner legacy row');

update public.customers
   set organization_id = '30000000-0000-4000-8000-000000000003'
 where name = 'existing organization only';
update public.customers
   set branch_id = '40000000-0000-4000-8000-000000000004'
 where name = 'existing branch only';

\ir ../supabase/schema/WORKSHOP_ORGANIZATION_BACKFILL_DRAFT.sql

do language plpgsql $$
declare
  v_personal_a uuid;
  v_personal_b uuid;
  v_shared uuid;
  v_personal_branch uuid;
  v_scope_org uuid;
  v_scope_branch uuid;
begin
  select organization_id, default_branch_id
    into v_personal_a, v_personal_branch
    from private.legacy_owner_workspaces
   where owner_id = '10000000-0000-4000-8000-000000000001';
  select organization_id into v_personal_b
    from private.legacy_owner_workspaces
   where owner_id = '20000000-0000-4000-8000-000000000002';
  v_shared := '30000000-0000-4000-8000-000000000003';

  if v_personal_a is null or v_personal_b is null or
     v_personal_a = v_personal_b or v_personal_a = v_shared then
    raise exception 'Personal workspaces were not isolated per legacy owner';
  end if;

  select organization_id, branch_id into v_scope_org, v_scope_branch
    from public.customers where name = 'legacy private row';
  if v_scope_org <> v_personal_a or v_scope_branch <> v_personal_branch then
    raise exception 'Fully unscoped row did not map to the personal workspace';
  end if;

  select organization_id, branch_id into v_scope_org, v_scope_branch
    from public.customers where name = 'existing organization only';
  if v_scope_org <> v_shared or v_scope_branch <>
     '40000000-0000-4000-8000-000000000004'::uuid then
    raise exception 'Partially scoped organization row was not preserved';
  end if;

  select organization_id, branch_id into v_scope_org, v_scope_branch
    from public.customers where name = 'existing branch only';
  if v_scope_org <> v_shared or v_scope_branch <>
     '40000000-0000-4000-8000-000000000004'::uuid then
    raise exception 'Branch-only row did not derive its owning organization';
  end if;
end;
$;

select set_config('test.personal_org',
  (select organization_id::text from private.legacy_owner_workspaces
    where owner_id = '10000000-0000-4000-8000-000000000001'), false);
select set_config('test.personal_branch',
  (select default_branch_id::text from private.legacy_owner_workspaces
    where owner_id = '10000000-0000-4000-8000-000000000001'), false);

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
reset role;

do language plpgsql $$
begin
  if not exists (
    select 1 from public.branch_members
     where organization_id = '30000000-0000-4000-8000-000000000003'
       and branch_id = '40000000-0000-4000-8000-000000000004'
       and user_id = '20000000-0000-4000-8000-000000000002'
  ) then
    raise exception 'Branch assignment RPC did not persist membership';
  end if;
  if not exists (
    select 1 from public.branch_member_events
     where organization_id = '30000000-0000-4000-8000-000000000003'
       and member_user_id = '20000000-0000-4000-8000-000000000002'
       and action = 'granted'
  ) then
    raise exception 'Branch assignment RPC did not append an audit event';
  end if;
end;
$$;

-- Confirm an unassigned technician is denied and an assigned technician is
-- allowed by the branch helper, and that membership in one organization does
-- not authorize access to another owner's personal workspace.
set role authenticated;
select set_config('request.jwt.claim.sub',
  '20000000-0000-4000-8000-000000000002', false);
do language plpgsql $$
begin
  if not private.can_access_org_branch(
    '30000000-0000-4000-8000-000000000003',
    '40000000-0000-4000-8000-000000000004'
  ) then
    raise exception 'Assigned technician should access assigned branch';
  end if;
  if private.can_access_org_branch(
    '30000000-0000-4000-8000-000000000003',
    '50000000-0000-4000-8000-000000000005'
  ) then
    raise exception 'Unassigned branch access must be denied';
  end if;
  if private.can_access_org_branch(
    current_setting('test.personal_org')::uuid,
    current_setting('test.personal_branch')::uuid
  ) then
    raise exception 'Cross-organization branch access must be denied';
  end if;
end;
$$;
reset role;

-- A technician must not be able to assign branches, even to themselves.
set role authenticated;
select set_config('request.jwt.claim.sub',
  '20000000-0000-4000-8000-000000000002', false);
do language plpgsql $$
begin
  begin
    perform public.set_organization_member_branches(
      '30000000-0000-4000-8000-000000000003',
      '20000000-0000-4000-8000-000000000002',
      array[]::uuid[]
    );
    raise exception 'Unauthorized branch assignment unexpectedly succeeded';
  exception
    when insufficient_privilege then
      null;
  end;
end;
$$;
reset role;

-- Owners can revoke branch access atomically; the audit trail must record it.
set role authenticated;
select set_config('request.jwt.claim.sub',
  '10000000-0000-4000-8000-000000000001', false);
select public.set_organization_member_branches(
  '30000000-0000-4000-8000-000000000003',
  '20000000-0000-4000-8000-000000000002',
  array[]::uuid[]
);
reset role;

do $
begin
  if exists (
    select 1 from public.branch_members
     where organization_id = '30000000-0000-4000-8000-000000000003'
       and branch_id = '40000000-0000-4000-8000-000000000004'
       and user_id = '20000000-0000-4000-8000-000000000002'
  ) then
    raise exception 'Branch revocation RPC did not remove the assignment';
  end if;
  if not exists (
    select 1 from public.branch_member_events
     where organization_id = '30000000-0000-4000-8000-000000000003'
       and branch_id = '40000000-0000-4000-8000-000000000004'
       and member_user_id = '20000000-0000-4000-8000-000000000002'
       and action = 'revoked'
  ) then
    raise exception 'Branch revocation RPC did not append a revoke event';
  end if;
end;
$;

select 'PASS: PostgreSQL draft integration and legacy scope checks completed' as result;
