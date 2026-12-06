-- DESIGN DRAFT ONLY — NOT A MIGRATION; NOT APPLIED TO SUPABASE.
-- Privileged implementation functions live in the non-exposed private schema.
create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;
-- Review, split into ordered migrations, and test with separate users before use.
-- Subscription status and roles must never be writable by the mobile client.

create table if not exists public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 1 and 160),
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  unique (id, created_by)
);

create table if not exists public.organization_members (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null check (role in ('owner', 'admin', 'manager', 'technician', 'accountant', 'viewer')),
  membership_status text not null default 'active'
    check (membership_status in ('invited', 'active', 'suspended', 'left')),
  created_at timestamptz not null default now(),
  unique (organization_id, user_id),
  unique (id, organization_id, user_id)
);

create index if not exists organization_members_user_status_idx
  on public.organization_members (user_id, membership_status, organization_id);

create table if not exists public.branches (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 120),
  code text,
  is_default boolean not null default false,
  created_at timestamptz not null default now(),
  unique (id, organization_id),
  unique (organization_id, code)
);

create unique index if not exists branches_one_default_per_org
  on public.branches (organization_id) where is_default;

create table if not exists public.branch_members (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  branch_id uuid not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  foreign key (branch_id, organization_id)
    references public.branches(id, organization_id) on delete cascade,
  -- A branch assignment must belong to an existing member of the same organization.
  foreign key (organization_id, user_id)
    references public.organization_members(organization_id, user_id) on delete cascade,
  unique (branch_id, user_id)
);

create index if not exists branch_members_user_idx
  on public.branch_members (user_id, branch_id);

-- One independent specialty subscription per technician and organization.
-- Payment provider events should update this table from trusted server code only.
create table if not exists public.specialty_subscriptions (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  subscriber_user_id uuid not null references auth.users(id) on delete restrict,
  specialty_id text not null check (specialty_id in (
    'smartphones', 'computers', 'screens_tv', 'home_appliances',
    'automotive', 'electronics', 'networking', 'printers',
    'electrical_energy', 'cctv', 'gaming', 'medical_noncritical',
    'industrial', 'audio_theater', 'wearables', 'hvac',
    'computer_accessories'
  )),
  status text not null default 'trialing'
    check (status in ('trialing', 'active', 'past_due', 'grace_period', 'expired', 'cancelled')),
  starts_at timestamptz,
  ends_at timestamptz,
  grace_ends_at timestamptz,
  provider text,
  provider_subscription_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (organization_id, subscriber_user_id)
    references public.organization_members(organization_id, user_id)
    on delete restrict,
  unique (organization_id, subscriber_user_id, specialty_id),
  check (ends_at is null or starts_at is null or ends_at > starts_at)
);

create index if not exists specialty_subscriptions_entitlement_idx
  on public.specialty_subscriptions
    (organization_id, subscriber_user_id, specialty_id, status, ends_at);

alter table public.organizations enable row level security;
alter table public.organization_members enable row level security;
alter table public.branches enable row level security;
alter table public.branch_members enable row level security;
alter table public.specialty_subscriptions enable row level security;

grant select on public.organizations to authenticated;
grant update (name) on public.organizations to authenticated;
grant select on public.organization_members to authenticated;
grant select, insert on public.branches to authenticated;
grant select on public.branch_members to authenticated;
grant select on public.specialty_subscriptions to authenticated;

-- Create the organization and its first owner membership in one transaction.
-- The mobile client cannot directly insert roles or assign membership rows.
create or replace function private.create_organization_with_owner(p_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_organization_id uuid;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_name is null or length(trim(p_name)) not between 1 and 160 then
    raise exception 'Invalid organization name' using errcode = '22023';
  end if;

  insert into public.organizations (name, created_by)
  values (trim(p_name), v_user_id)
  returning id into v_organization_id;

  insert into public.organization_members (
    organization_id, user_id, role, membership_status
  ) values (
    v_organization_id, v_user_id, 'owner', 'active'
  );

  insert into public.branches (organization_id, name, code, is_default)
  values (v_organization_id, 'الفرع الرئيسي', 'MAIN', true);

  return v_organization_id;
end;
$$;

revoke all on function private.create_organization_with_owner(text)
  from public, anon;
grant execute on function private.create_organization_with_owner(text)
  to authenticated;


-- Public RPC wrapper is SECURITY INVOKER; privileged implementation stays private.
create or replace function public.create_organization_with_owner(p_name text)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.create_organization_with_owner(p_name);
$$;
revoke all on function public.create_organization_with_owner(text) from public, anon;
grant execute on function public.create_organization_with_owner(text) to authenticated;

-- An organization creator may read it before the first membership row exists.
create policy organizations_read_member_or_creator
  on public.organizations for select to authenticated
  using (
    created_by = (select auth.uid())
    or exists (
      select 1 from public.organization_members m
      where m.organization_id = organizations.id
        and m.user_id = (select auth.uid())
        and m.membership_status = 'active'
    )
  );

create policy organizations_update_owner_admin
  on public.organizations for update to authenticated
  using (exists (
    select 1 from public.organization_members m
    where m.organization_id = organizations.id
      and m.user_id = (select auth.uid())
      and m.membership_status = 'active'
      and m.role in ('owner', 'admin')
  ))
  with check (exists (
    select 1 from public.organization_members m
    where m.organization_id = organizations.id
      and m.user_id = (select auth.uid())
      and m.membership_status = 'active'
      and m.role in ('owner', 'admin')
  ));

-- Direct self-enrolment is restricted to the creator's first owner row.
-- Inviting additional staff and changing roles must use trusted server workflows.
create policy organization_members_read_self
  on public.organization_members for select to authenticated
  using (user_id = (select auth.uid()));

create policy branches_read_member
  on public.branches for select to authenticated
  using (exists (
    select 1 from public.organization_members m
    where m.organization_id = branches.organization_id
      and m.user_id = (select auth.uid())
      and m.membership_status = 'active'
      and m.role in ('owner', 'admin', 'manager')
  ) or (
    exists (
      select 1 from public.organization_members m
      where m.organization_id = branches.organization_id
        and m.user_id = (select auth.uid())
        and m.membership_status = 'active'
    )
    and exists (
      select 1 from public.branch_members bm
      where bm.branch_id = branches.id
        and bm.organization_id = branches.organization_id
        and bm.user_id = (select auth.uid())
    )
  ));

create policy branches_insert_owner_admin
  on public.branches for insert to authenticated
  with check (exists (
    select 1 from public.organization_members m
    where m.organization_id = branches.organization_id
      and m.user_id = (select auth.uid())
      and m.membership_status = 'active'
      and m.role in ('owner', 'admin')
  ));

create policy branch_members_read_self
  on public.branch_members for select to authenticated
  using (user_id = (select auth.uid()));

-- No direct client writes to branch_members or subscription rows.
-- A trusted invite/assignment/payment backend must validate authority and append audit events.

create policy specialty_subscriptions_read_self_or_billing_admin
  on public.specialty_subscriptions for select to authenticated
  using (
    subscriber_user_id = (select auth.uid())
    or exists (
      select 1 from public.organization_members m
      where m.organization_id = specialty_subscriptions.organization_id
        and m.user_id = (select auth.uid())
        and m.membership_status = 'active'
        and m.role in ('owner', 'admin', 'accountant')
    )
  );

-- Deliberately no INSERT/UPDATE/DELETE policies for subscriptions:
-- never let a mobile client grant itself an active paid entitlement.
