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

-- User-selected specialties are preferences, not paid entitlements.
-- They can be changed by the member but never create or modify subscription rows.
create table if not exists public.specialty_preferences (
  organization_id uuid not null,
  user_id uuid not null,
  specialty_id text not null check (specialty_id in (
    'smartphones', 'computers', 'screens_tv', 'home_appliances',
    'automotive', 'electronics', 'networking', 'printers',
    'electrical_energy', 'cctv', 'gaming', 'medical_noncritical',
    'industrial', 'audio_theater', 'wearables', 'hvac',
    'computer_accessories'
  )),
  created_at timestamptz not null default now(),
  primary key (organization_id, user_id, specialty_id),
  foreign key (organization_id, user_id)
    references public.organization_members(organization_id, user_id)
    on delete cascade
);
create index if not exists specialty_preferences_user_idx
  on public.specialty_preferences (user_id, organization_id);
alter table public.specialty_preferences enable row level security;
-- No direct table grants or policies: read/write is through self-scoped RPCs.

alter table public.organizations enable row level security;
alter table public.organization_members enable row level security;
alter table public.branches enable row level security;
alter table public.branch_members enable row level security;
alter table public.specialty_subscriptions enable row level security;

grant select on public.organizations to authenticated;
grant update (name) on public.organizations to authenticated;
grant select on public.organization_members to authenticated;
grant select on public.branches to authenticated;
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

-- Branch creation is routed through a server-side authorization boundary.
create or replace function private.create_organization_branch(
  p_organization_id uuid, p_name text, p_code text default null
)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_role text;
  v_branch public.branches%rowtype;
  v_name text;
  v_code text;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_organization_id is null or p_name is null then
    raise exception 'Organization and branch name are required' using errcode = '22023';
  end if;
  v_name := trim(p_name);
  v_code := nullif(trim(coalesce(p_code, '')), '');
  if length(v_name) not between 1 and 120 then
    raise exception 'Invalid branch name' using errcode = '22023';
  end if;
  if v_code is not null and length(v_code) > 40 then
    raise exception 'Invalid branch code' using errcode = '22023';
  end if;
  select m.role into v_role
    from public.organization_members m
   where m.organization_id = p_organization_id
     and m.user_id = v_actor
     and m.membership_status = 'active'
   for update;
  if not found or v_role not in ('owner', 'admin') then
    raise exception 'Only an active owner or admin may create branches' using errcode = '42501';
  end if;
  insert into public.branches (organization_id, name, code, is_default)
  values (p_organization_id, v_name, v_code, false)
  returning * into v_branch;
  return jsonb_build_object(
    'id', v_branch.id, 'organization_id', v_branch.organization_id,
    'name', v_branch.name, 'code', v_branch.code, 'is_default', v_branch.is_default
  );
end;
$$;
revoke all on function private.create_organization_branch(uuid, text, text) from public, anon;
grant execute on function private.create_organization_branch(uuid, text, text) to authenticated;

create or replace function public.create_organization_branch(
  p_organization_id uuid, p_name text, p_code text default null
)
returns jsonb language sql security invoker set search_path = ''
as $$
  select private.create_organization_branch(p_organization_id, p_name, p_code);
$$;
revoke all on function public.create_organization_branch(uuid, text, text) from public, anon;
grant execute on function public.create_organization_branch(uuid, text, text) to authenticated;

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

-- Server-side entitlement check. The private SECURITY DEFINER function is
-- necessary because subscription rows are intentionally not directly readable
-- by every technician's role; it still verifies auth.uid() and active membership.
create or replace function private.has_active_specialty_entitlement(
  p_organization_id uuid,
  p_specialty_id text
)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_organization_id is null
     or p_specialty_id is null
     or p_specialty_id not in (
       'smartphones', 'computers', 'screens_tv', 'home_appliances',
       'automotive', 'electronics', 'networking', 'printers',
       'electrical_energy', 'cctv', 'gaming', 'medical_noncritical',
       'industrial', 'audio_theater', 'wearables', 'hvac',
       'computer_accessories'
     ) then
    raise exception 'Invalid organization or specialty' using errcode = '22023';
  end if;

  return exists (
    select 1
    from public.organization_members m
    join public.specialty_subscriptions s
      on s.organization_id = m.organization_id
     and s.subscriber_user_id = m.user_id
    where m.organization_id = p_organization_id
      and m.user_id = v_user_id
      and m.membership_status = 'active'
      and s.specialty_id = p_specialty_id
      and (
        (s.status in ('trialing', 'active')
          and (s.starts_at is null or s.starts_at <= now())
          and (s.ends_at is null or s.ends_at > now()))
        or
        (s.status = 'grace_period'
          and s.grace_ends_at is not null
          and s.grace_ends_at > now())
      )
  );
end;
$$;

revoke all on function private.has_active_specialty_entitlement(uuid, text)
  from public, anon;
grant execute on function private.has_active_specialty_entitlement(uuid, text)
  to authenticated;

-- Exposed wrapper remains SECURITY INVOKER; the guarded implementation stays private.
create or replace function public.has_active_specialty_entitlement(
  p_organization_id uuid,
  p_specialty_id text
)
returns boolean
language sql
stable
security invoker
set search_path = ''
as $$
  select private.has_active_specialty_entitlement(
    p_organization_id,
    p_specialty_id
  );
$$;
revoke all on function public.has_active_specialty_entitlement(uuid, text)
  from public, anon;
grant execute on function public.has_active_specialty_entitlement(uuid, text)
  to authenticated;


-- Self-service specialty preferences. These are not subscription grants.
create or replace function private.get_my_specialty_preferences(
  p_organization_id uuid
)
returns text[]
language plpgsql
stable
security definer
set search_path = ''
as 'declare
  v_user_id uuid := auth.uid();
  v_preferences text[];
begin
  if v_user_id is null then
    raise exception ''Authentication required'' using errcode = ''42501'';
  end if;
  if p_organization_id is null or not exists (
    select 1 from public.organization_members m
     where m.organization_id = p_organization_id
       and m.user_id = v_user_id
       and m.membership_status = ''active''
  ) then
    raise exception ''Active organization membership required'' using errcode = ''42501'';
  end if;
  select coalesce(array_agg(p.specialty_id order by p.specialty_id), array[]::text[])
    into v_preferences
    from public.specialty_preferences p
   where p.organization_id = p_organization_id
     and p.user_id = v_user_id;
  return v_preferences;
end;';
revoke all on function private.get_my_specialty_preferences(uuid)
  from public, anon;
grant execute on function private.get_my_specialty_preferences(uuid)
  to authenticated;

create or replace function public.get_my_specialty_preferences(
  p_organization_id uuid
)
returns text[]
language sql
stable
security invoker
set search_path = ''
as 'select private.get_my_specialty_preferences(p_organization_id);';
revoke all on function public.get_my_specialty_preferences(uuid)
  from public, anon;
grant execute on function public.get_my_specialty_preferences(uuid)
  to authenticated;

create or replace function private.set_my_specialty_preferences(
  p_organization_id uuid,
  p_specialty_ids text[]
)
returns text[]
language plpgsql
security definer
set search_path = ''
as 'declare
  v_user_id uuid := auth.uid();
  v_result text[];
begin
  if v_user_id is null then
    raise exception ''Authentication required'' using errcode = ''42501'';
  end if;
  if p_organization_id is null or p_specialty_ids is null then
    raise exception ''Organization and specialty list are required'' using errcode = ''22023'';
  end if;
  if cardinality(p_specialty_ids) > 17
     or cardinality(p_specialty_ids) <> (
       select count(distinct requested.specialty_id)
         from unnest(p_specialty_ids) as requested(specialty_id)
     ) then
    raise exception ''Invalid or duplicate specialty selection'' using errcode = ''22023'';
  end if;
  if exists (
    select 1 from unnest(p_specialty_ids) as requested(specialty_id)
     where requested.specialty_id not in (
       ''smartphones'', ''computers'', ''screens_tv'', ''home_appliances'',
       ''automotive'', ''electronics'', ''networking'', ''printers'',
       ''electrical_energy'', ''cctv'', ''gaming'', ''medical_noncritical'',
       ''industrial'', ''audio_theater'', ''wearables'', ''hvac'',
       ''computer_accessories''
     )
  ) then
    raise exception ''Unknown specialty identifier'' using errcode = ''22023'';
  end if;
  if not exists (
    select 1 from public.organization_members m
     where m.organization_id = p_organization_id
       and m.user_id = v_user_id
       and m.membership_status = ''active''
  ) then
    raise exception ''Active organization membership required'' using errcode = ''42501'';
  end if;

  delete from public.specialty_preferences
   where organization_id = p_organization_id
     and user_id = v_user_id;
  insert into public.specialty_preferences (
    organization_id, user_id, specialty_id
  )
  select p_organization_id, v_user_id, requested.specialty_id
    from unnest(p_specialty_ids) as requested(specialty_id);

  select coalesce(array_agg(p.specialty_id order by p.specialty_id), array[]::text[])
    into v_result
    from public.specialty_preferences p
   where p.organization_id = p_organization_id
     and p.user_id = v_user_id;
  return v_result;
end;';
revoke all on function private.set_my_specialty_preferences(uuid, text[])
  from public, anon;
grant execute on function private.set_my_specialty_preferences(uuid, text[])
  to authenticated;

create or replace function public.set_my_specialty_preferences(
  p_organization_id uuid,
  p_specialty_ids text[]
)
returns text[]
language sql
security invoker
set search_path = ''
as 'select private.set_my_specialty_preferences(p_organization_id, p_specialty_ids);';
revoke all on function public.set_my_specialty_preferences(uuid, text[])
  from public, anon;
grant execute on function public.set_my_specialty_preferences(uuid, text[])
  to authenticated;



-- Organization invitations: invitations are bound to a verified email address.
-- The invitation UUID is a one-time acceptance reference; no client may write
-- membership roles or invitation status directly.
create table if not exists public.organization_invitations (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  invited_email text not null check (
    length(trim(invited_email)) between 5 and 320
    and invited_email = lower(trim(invited_email))
    and invited_email like '%@%.%'
  ),
  role text not null check (
    role in ('admin', 'manager', 'technician', 'accountant', 'viewer')
  ),
  branch_id uuid,
  invited_by uuid not null references auth.users(id) on delete restrict,
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'revoked', 'expired')),
  expires_at timestamptz not null default (now() + interval '7 days'),
  accepted_by uuid references auth.users(id) on delete restrict,
  accepted_at timestamptz,
  created_at timestamptz not null default now(),
  foreign key (branch_id, organization_id)
    references public.branches(id, organization_id) on delete cascade,
  check (
    (status = 'accepted' and accepted_by is not null and accepted_at is not null)
    or status <> 'accepted'
  )
);
create index if not exists organization_invitations_org_status_idx
  on public.organization_invitations (organization_id, status, created_at desc);
create unique index if not exists organization_invitations_one_pending_email
  on public.organization_invitations (organization_id, invited_email)
  where status = 'pending';

alter table public.organization_invitations enable row level security;
grant select on public.organization_invitations to authenticated;

create policy organization_members_read_managed_org
  on public.organization_members for select to authenticated
  using (exists (
    select 1 from public.organization_members actor
    where actor.organization_id = organization_members.organization_id
      and actor.user_id = (select auth.uid())
      and actor.membership_status = 'active'
      and actor.role in ('owner', 'admin', 'manager')
  ));

create policy organization_invitations_read_managed_org
  on public.organization_invitations for select to authenticated
  using (exists (
    select 1 from public.organization_members actor
    where actor.organization_id = organization_invitations.organization_id
      and actor.user_id = (select auth.uid())
      and actor.membership_status = 'active'
      and actor.role in ('owner', 'admin', 'manager')
  ));

create or replace function private.create_organization_invitation(
  p_organization_id uuid,
  p_invited_email text,
  p_role text,
  p_branch_id uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_email text := lower(trim(coalesce(p_invited_email, '')));
  v_actor_role text;
  v_invitation_id uuid;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'
     or p_role is null
     or p_role not in ('admin', 'manager', 'technician', 'accountant', 'viewer') then
    raise exception 'Invalid invitation details' using errcode = '22023';
  end if;
  -- Every non-admin member needs an explicit branch assignment. Otherwise
  -- the invitation could be accepted into a membership with no usable scope.
  if p_role <> 'admin' and p_branch_id is null then
    raise exception 'A branch assignment is required for this invitation'
      using errcode = '22023';
  end if;

  select m.role into v_actor_role
    from public.organization_members m
   where m.organization_id = p_organization_id
     and m.user_id = v_actor
     and m.membership_status = 'active'
   for update;

  if not found or v_actor_role not in ('owner', 'admin', 'manager') then
    raise exception 'Insufficient organization role' using errcode = '42501';
  end if;
  if v_actor_role = 'manager' and p_role not in ('technician', 'viewer') then
    raise exception 'Managers may invite technicians or viewers only'
      using errcode = '42501';
  end if;
  if p_branch_id is not null and not exists (
    select 1 from public.branches b
     where b.id = p_branch_id and b.organization_id = p_organization_id
  ) then
    raise exception 'Branch does not belong to organization' using errcode = '23514';
  end if;
  if exists (
    select 1 from auth.users u
    join public.organization_members m on m.user_id = u.id
    where m.organization_id = p_organization_id
      and lower(u.email) = v_email
      and m.membership_status = 'active'
  ) then
    raise exception 'User is already an active organization member'
      using errcode = '23505';
  end if;

  insert into public.organization_invitations (
    organization_id, invited_email, role, branch_id, invited_by
  ) values (
    p_organization_id, v_email, p_role, p_branch_id, v_actor
  ) returning id into v_invitation_id;

  return v_invitation_id;
end;
$$;
revoke all on function private.create_organization_invitation(uuid, text, text, uuid)
  from public, anon;
grant execute on function private.create_organization_invitation(uuid, text, text, uuid)
  to authenticated;

create or replace function public.create_organization_invitation(
  p_organization_id uuid,
  p_invited_email text,
  p_role text,
  p_branch_id uuid default null
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.create_organization_invitation(
    p_organization_id, p_invited_email, p_role, p_branch_id
  );
$$;
revoke all on function public.create_organization_invitation(uuid, text, text, uuid)
  from public, anon;
grant execute on function public.create_organization_invitation(uuid, text, text, uuid)
  to authenticated;

create or replace function private.accept_organization_invitation(
  p_invitation_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_email text;
  v_org_id uuid;
  v_role text;
  v_branch_id uuid;
  v_status text;
  v_expires_at timestamptz;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select lower(u.email) into v_email
    from auth.users u
   where u.id = v_user_id and u.email_confirmed_at is not null;
  if v_email is null then
    raise exception 'A verified account email is required' using errcode = '42501';
  end if;

  select i.organization_id, i.role, i.branch_id, i.status, i.expires_at
    into v_org_id, v_role, v_branch_id, v_status, v_expires_at
    from public.organization_invitations i
   where i.id = p_invitation_id
     and i.invited_email = v_email
   for update;

  if not found then
    raise exception 'Invitation not found for this verified email'
      using errcode = 'P0002';
  end if;
  if v_status <> 'pending' or v_expires_at <= now() then
    if v_status = 'pending' and v_expires_at <= now() then
      update public.organization_invitations
         set status = 'expired'
       where id = p_invitation_id;
    end if;
    raise exception 'Invitation is no longer active' using errcode = '22023';
  end if;
  if exists (
    select 1 from public.organization_members m
     where m.organization_id = v_org_id and m.user_id = v_user_id
  ) then
    raise exception 'User already has an organization membership'
      using errcode = '23505';
  end if;

  insert into public.organization_members (
    organization_id, user_id, role, membership_status
  ) values (v_org_id, v_user_id, v_role, 'active');

  if v_branch_id is not null then
    insert into public.branch_members (organization_id, branch_id, user_id)
    values (v_org_id, v_branch_id, v_user_id);
  end if;

  update public.organization_invitations
     set status = 'accepted', accepted_by = v_user_id, accepted_at = now()
   where id = p_invitation_id;

  return v_org_id;
end;
$$;
revoke all on function private.accept_organization_invitation(uuid) from public, anon;
grant execute on function private.accept_organization_invitation(uuid) to authenticated;

create or replace function public.accept_organization_invitation(p_invitation_id uuid)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.accept_organization_invitation(p_invitation_id);
$$;
revoke all on function public.accept_organization_invitation(uuid) from public, anon;
grant execute on function public.accept_organization_invitation(uuid) to authenticated;



-- Avoid recursive RLS evaluation on organization_members by centralizing
-- the manager lookup in a narrowly scoped SECURITY DEFINER predicate.
create or replace function private.is_active_org_manager(p_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
      from public.organization_members m
     where m.organization_id = p_organization_id
       and m.user_id = auth.uid()
       and m.membership_status = 'active'
       and m.role in ('owner', 'admin', 'manager')
  );
$$;
revoke all on function private.is_active_org_manager(uuid) from public, anon;
grant execute on function private.is_active_org_manager(uuid) to authenticated;

drop policy if exists organization_members_read_managed_org
  on public.organization_members;
create policy organization_members_read_managed_org
  on public.organization_members for select to authenticated
  using (private.is_active_org_manager(organization_id));

drop policy if exists organization_invitations_read_managed_org
  on public.organization_invitations;
create policy organization_invitations_read_managed_org
  on public.organization_invitations for select to authenticated
  using (private.is_active_org_manager(organization_id));



create or replace function private.revoke_organization_invitation(
  p_invitation_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_org_id uuid;
  v_invited_by uuid;
  v_status text;
  v_role text;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select i.organization_id, i.invited_by, i.status
    into v_org_id, v_invited_by, v_status
    from public.organization_invitations i
   where i.id = p_invitation_id
   for update;

  if not found then
    raise exception 'Invitation not found' using errcode = 'P0002';
  end if;

  select m.role into v_role
    from public.organization_members m
   where m.organization_id = v_org_id
     and m.user_id = v_actor
     and m.membership_status = 'active';

  if v_role is null
     or (
       v_role not in ('owner', 'admin')
       and not (v_role = 'manager' and v_invited_by = v_actor)
     ) then
    raise exception 'Insufficient organization role' using errcode = '42501';
  end if;
  if v_status <> 'pending' then
    raise exception 'Only pending invitations can be revoked'
      using errcode = '22023';
  end if;

  update public.organization_invitations
     set status = 'revoked'
   where id = p_invitation_id;

  return p_invitation_id;
end;
$$;
revoke all on function private.revoke_organization_invitation(uuid)
  from public, anon;
grant execute on function private.revoke_organization_invitation(uuid)
  to authenticated;

create or replace function public.revoke_organization_invitation(
  p_invitation_id uuid
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.revoke_organization_invitation(p_invitation_id);
$$;
revoke all on function public.revoke_organization_invitation(uuid)
  from public, anon;
grant execute on function public.revoke_organization_invitation(uuid)
  to authenticated;



-- Auditable member administration. The mobile client cannot write membership
-- roles or statuses directly; all changes pass through this guarded routine.
create table if not exists public.organization_member_events (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  member_user_id uuid not null references auth.users(id) on delete restrict,
  actor_user_id uuid not null references auth.users(id) on delete restrict,
  event_type text not null check (event_type in ('role_changed', 'suspended', 'reactivated')),
  old_role text not null,
  new_role text not null,
  old_status text not null,
  new_status text not null,
  created_at timestamptz not null default now()
);
create index if not exists organization_member_events_org_created_idx
  on public.organization_member_events (organization_id, created_at desc);
alter table public.organization_member_events enable row level security;
grant select on public.organization_member_events to authenticated;

create policy organization_member_events_read_managers
  on public.organization_member_events for select to authenticated
  using (private.is_active_org_manager(organization_id));

create or replace function private.manage_organization_member(
  p_organization_id uuid,
  p_member_user_id uuid,
  p_new_role text default null,
  p_new_status text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_actor_role text;
  v_old_role text;
  v_old_status text;
  v_new_role text;
  v_new_status text;
  v_event_type text;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_member_user_id = v_actor then
    raise exception 'You cannot change your own membership' using errcode = '42501';
  end if;
  if p_new_role is null and p_new_status is null then
    raise exception 'No membership change supplied' using errcode = '22023';
  end if;

  select m.role into v_actor_role
    from public.organization_members m
   where m.organization_id = p_organization_id
     and m.user_id = v_actor
     and m.membership_status = 'active'
   for update;
  if not found or v_actor_role not in ('owner', 'admin') then
    raise exception 'Only an owner or admin may manage members'
      using errcode = '42501';
  end if;

  select m.role, m.membership_status
    into v_old_role, v_old_status
    from public.organization_members m
   where m.organization_id = p_organization_id
     and m.user_id = p_member_user_id
   for update;
  if not found then
    raise exception 'Organization member not found' using errcode = 'P0002';
  end if;
  if v_old_role = 'owner' then
    raise exception 'Owner membership is protected' using errcode = '42501';
  end if;
  if v_actor_role = 'admin' and v_old_role = 'admin' then
    raise exception 'Admins cannot manage another admin' using errcode = '42501';
  end if;

  v_new_role := coalesce(p_new_role, v_old_role);
  v_new_status := coalesce(p_new_status, v_old_status);
  if v_new_role not in ('admin', 'manager', 'technician', 'accountant', 'viewer')
     or v_new_status not in ('active', 'suspended') then
    raise exception 'Invalid role or membership status' using errcode = '22023';
  end if;
  if v_actor_role = 'admin' and v_new_role = 'admin' then
    raise exception 'Only the owner may assign admin role' using errcode = '42501';
  end if;
  if v_new_status = 'suspended' and v_old_status <> 'suspended'
     and v_old_role = 'owner' then
    raise exception 'Owner cannot be suspended' using errcode = '42501';
  end if;

  if v_new_role = v_old_role and v_new_status = v_old_status then
    raise exception 'Membership is already in the requested state'
      using errcode = '22023';
  end if;

  update public.organization_members
     set role = v_new_role,
         membership_status = v_new_status
   where organization_id = p_organization_id
     and user_id = p_member_user_id;

  v_event_type := case
    when v_new_status = 'suspended' and v_old_status <> 'suspended'
      then 'suspended'
    when v_new_status = 'active' and v_old_status = 'suspended'
      then 'reactivated'
    else 'role_changed'
  end;

  insert into public.organization_member_events (
    organization_id, member_user_id, actor_user_id, event_type,
    old_role, new_role, old_status, new_status
  ) values (
    p_organization_id, p_member_user_id, v_actor, v_event_type,
    v_old_role, v_new_role, v_old_status, v_new_status
  );

  return p_member_user_id;
end;
$$;
revoke all on function private.manage_organization_member(uuid, uuid, text, text)
  from public, anon;
grant execute on function private.manage_organization_member(uuid, uuid, text, text)
  to authenticated;

create or replace function public.manage_organization_member(
  p_organization_id uuid,
  p_member_user_id uuid,
  p_new_role text default null,
  p_new_status text default null
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.manage_organization_member(
    p_organization_id, p_member_user_id, p_new_role, p_new_status
  );
$$;
revoke all on function public.manage_organization_member(uuid, uuid, text, text)
  from public, anon;
grant execute on function public.manage_organization_member(uuid, uuid, text, text)
  to authenticated;


-- Audited branch-scope assignment for existing organization members.
-- This is still a design draft: deploy only as part of reviewed migrations.
create table if not exists public.branch_member_events (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  branch_id uuid not null,
  member_user_id uuid not null references auth.users(id) on delete restrict,
  actor_user_id uuid not null references auth.users(id) on delete restrict,
  action text not null check (action in ('granted', 'revoked')),
  created_at timestamptz not null default now(),
  foreign key (branch_id, organization_id)
    references public.branches(id, organization_id) on delete cascade
);
create index if not exists branch_member_events_org_created_idx
  on public.branch_member_events (organization_id, created_at desc);
alter table public.branch_member_events enable row level security;
grant select on public.branch_member_events to authenticated;

-- Managers can inspect branch assignments only within organizations they manage.
create policy branch_members_read_managers
  on public.branch_members for select to authenticated
  using (private.is_active_org_manager(organization_id));

create policy branch_member_events_read_managers
  on public.branch_member_events for select to authenticated
  using (private.is_active_org_manager(organization_id));

create or replace function private.set_organization_member_branches(
  p_organization_id uuid,
  p_member_user_id uuid,
  p_branch_ids uuid[]
)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_actor_role text;
  v_member_role text;
  v_member_status text;
  v_branch_id uuid;
  v_changed integer := 0;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_organization_id is null or p_member_user_id is null
     or p_branch_ids is null then
    raise exception 'Organization, member and branch list are required'
      using errcode = '22023';
  end if;
  if cardinality(p_branch_ids) <> (
    select count(distinct x) from unnest(p_branch_ids) as x
  ) then
    raise exception 'Duplicate branch assignment supplied' using errcode = '22023';
  end if;

  select m.role into v_actor_role
    from public.organization_members m
   where m.organization_id = p_organization_id
     and m.user_id = v_actor
     and m.membership_status = 'active'
   for update;
  if not found or v_actor_role not in ('owner', 'admin') then
    raise exception 'Only an owner or admin may assign branches'
      using errcode = '42501';
  end if;
  if p_member_user_id = v_actor then
    raise exception 'You cannot change your own branch scope'
      using errcode = '42501';
  end if;

  select m.role, m.membership_status
    into v_member_role, v_member_status
    from public.organization_members m
   where m.organization_id = p_organization_id
     and m.user_id = p_member_user_id
   for update;
  if not found or v_member_status <> 'active' then
    raise exception 'Active organization member not found'
      using errcode = 'P0002';
  end if;
  if v_member_role = 'owner' then
    raise exception 'Owner branch scope is protected' using errcode = '42501';
  end if;
  if v_actor_role = 'admin' and v_member_role = 'admin' then
    raise exception 'Admins cannot change another admin branch scope'
      using errcode = '42501';
  end if;

  if exists (
    select 1
      from unnest(p_branch_ids) as requested(branch_id)
     where not exists (
       select 1 from public.branches b
        where b.id = requested.branch_id
          and b.organization_id = p_organization_id
     )
  ) then
    raise exception 'A requested branch does not belong to this organization'
      using errcode = '23514';
  end if;

  with removed as (
    delete from public.branch_members bm
     where bm.organization_id = p_organization_id
       and bm.user_id = p_member_user_id
       and not (bm.branch_id = any(p_branch_ids))
    returning bm.branch_id
  )
  insert into public.branch_member_events (
    organization_id, branch_id, member_user_id, actor_user_id, action
  )
  select p_organization_id, removed.branch_id, p_member_user_id, v_actor, 'revoked'
    from removed;
  get diagnostics v_changed = row_count;

  for v_branch_id in
    select requested.branch_id
      from unnest(p_branch_ids) as requested(branch_id)
  loop
    insert into public.branch_members (organization_id, branch_id, user_id)
    values (p_organization_id, v_branch_id, p_member_user_id)
    on conflict (branch_id, user_id) do nothing;
    if found then
      insert into public.branch_member_events (
        organization_id, branch_id, member_user_id, actor_user_id, action
      ) values (
        p_organization_id, v_branch_id, p_member_user_id, v_actor, 'granted'
      );
      v_changed := v_changed + 1;
    end if;
  end loop;

  return v_changed;
end;
$$;
revoke all on function private.set_organization_member_branches(uuid, uuid, uuid[])
  from public, anon;
grant execute on function private.set_organization_member_branches(uuid, uuid, uuid[])
  to authenticated;

create or replace function public.set_organization_member_branches(
  p_organization_id uuid,
  p_member_user_id uuid,
  p_branch_ids uuid[]
)
returns integer
language sql
security invoker
set search_path = ''
as $$
  select private.set_organization_member_branches(
    p_organization_id, p_member_user_id, p_branch_ids
  );
$$;
revoke all on function public.set_organization_member_branches(uuid, uuid, uuid[])
  from public, anon;
grant execute on function public.set_organization_member_branches(uuid, uuid, uuid[])
  to authenticated;

     or p_role is null
     or p_role not in ('admin', 'manager', 'technician', 'accountant', 'viewer') then
    raise exception 'Invalid invitation details' using errcode = '22023';
  end if;
  -- Every non-admin member needs an explicit branch assignment. Otherwise
  -- the invitation could be accepted into a membership with no usable scope.
  if p_role <> 'admin' and p_branch_id is null then
    raise exception 'A branch assignment is required for this invitation'
      using errcode = '22023';
  end if;

  select m.role into v_actor_role
    from public.organization_members m
   where m.organization_id = p_organization_id
     and m.user_id = v_actor
     and m.membership_status = 'active'
   for update;

  if not found or v_actor_role not in ('owner', 'admin', 'manager') then
    raise exception 'Insufficient organization role' using errcode = '42501';
  end if;
  if v_actor_role = 'manager' and p_role not in ('technician', 'viewer') then
    raise exception 'Managers may invite technicians or viewers only'
      using errcode = '42501';
  end if;
  if p_branch_id is not null and not exists (
    select 1 from public.branches b
     where b.id = p_branch_id and b.organization_id = p_organization_id
  ) then
    raise exception 'Branch does not belong to organization' using errcode = '23514';
  end if;
  if exists (
    select 1 from auth.users u
    join public.organization_members m on m.user_id = u.id
    where m.organization_id = p_organization_id
      and lower(u.email) = v_email
      and m.membership_status = 'active'
  ) then
    raise exception 'User is already an active organization member'
      using errcode = '23505';
  end if;

  insert into public.organization_invitations (
    organization_id, invited_email, role, branch_id, invited_by
  ) values (
    p_organization_id, v_email, p_role, p_branch_id, v_actor
  ) returning id into v_invitation_id;

  return v_invitation_id;
end;
$$;
revoke all on function private.create_organization_invitation(uuid, text, text, uuid)
  from public, anon;
grant execute on function private.create_organization_invitation(uuid, text, text, uuid)
  to authenticated;

create or replace function public.create_organization_invitation(
  p_organization_id uuid,
  p_invited_email text,
  p_role text,
  p_branch_id uuid default null
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.create_organization_invitation(
    p_organization_id, p_invited_email, p_role, p_branch_id
  );
$$;
revoke all on function public.create_organization_invitation(uuid, text, text, uuid)
  from public, anon;
grant execute on function public.create_organization_invitation(uuid, text, text, uuid)
  to authenticated;

create or replace function private.accept_organization_invitation(
  p_invitation_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_email text;
  v_org_id uuid;
  v_role text;
  v_branch_id uuid;
  v_status text;
  v_expires_at timestamptz;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select lower(u.email) into v_email
    from auth.users u
   where u.id = v_user_id and u.email_confirmed_at is not null;
  if v_email is null then
    raise exception 'A verified account email is required' using errcode = '42501';
  end if;

  select i.organization_id, i.role, i.branch_id, i.status, i.expires_at
    into v_org_id, v_role, v_branch_id, v_status, v_expires_at
    from public.organization_invitations i
   where i.id = p_invitation_id
     and i.invited_email = v_email
   for update;

  if not found then
    raise exception 'Invitation not found for this verified email'
      using errcode = 'P0002';
  end if;
  if v_status <> 'pending' or v_expires_at <= now() then
    if v_status = 'pending' and v_expires_at <= now() then
      update public.organization_invitations
         set status = 'expired'
       where id = p_invitation_id;
    end if;
    raise exception 'Invitation is no longer active' using errcode = '22023';
  end if;
  if exists (
    select 1 from public.organization_members m
     where m.organization_id = v_org_id and m.user_id = v_user_id
  ) then
    raise exception 'User already has an organization membership'
      using errcode = '23505';
  end if;

  insert into public.organization_members (
    organization_id, user_id, role, membership_status
  ) values (v_org_id, v_user_id, v_role, 'active');

  if v_branch_id is not null then
    insert into public.branch_members (organization_id, branch_id, user_id)
    values (v_org_id, v_branch_id, v_user_id);
  end if;

  update public.organization_invitations
     set status = 'accepted', accepted_by = v_user_id, accepted_at = now()
   where id = p_invitation_id;

  return v_org_id;
end;
$$;
revoke all on function private.accept_organization_invitation(uuid) from public, anon;
grant execute on function private.accept_organization_invitation(uuid) to authenticated;

create or replace function public.accept_organization_invitation(p_invitation_id uuid)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.accept_organization_invitation(p_invitation_id);
$$;
revoke all on function public.accept_organization_invitation(uuid) from public, anon;
grant execute on function public.accept_organization_invitation(uuid) to authenticated;



-- Avoid recursive RLS evaluation on organization_members by centralizing
-- the manager lookup in a narrowly scoped SECURITY DEFINER predicate.
create or replace function private.is_active_org_manager(p_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
      from public.organization_members m
     where m.organization_id = p_organization_id
       and m.user_id = auth.uid()
       and m.membership_status = 'active'
       and m.role in ('owner', 'admin', 'manager')
  );
$$;
revoke all on function private.is_active_org_manager(uuid) from public, anon;
grant execute on function private.is_active_org_manager(uuid) to authenticated;

drop policy if exists organization_members_read_managed_org
  on public.organization_members;
create policy organization_members_read_managed_org
  on public.organization_members for select to authenticated
  using (private.is_active_org_manager(organization_id));

drop policy if exists organization_invitations_read_managed_org
  on public.organization_invitations;
create policy organization_invitations_read_managed_org
  on public.organization_invitations for select to authenticated
  using (private.is_active_org_manager(organization_id));



create or replace function private.revoke_organization_invitation(
  p_invitation_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_org_id uuid;
  v_invited_by uuid;
  v_status text;
  v_role text;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select i.organization_id, i.invited_by, i.status
    into v_org_id, v_invited_by, v_status
    from public.organization_invitations i
   where i.id = p_invitation_id
   for update;

  if not found then
    raise exception 'Invitation not found' using errcode = 'P0002';
  end if;

  select m.role into v_role
    from public.organization_members m
   where m.organization_id = v_org_id
     and m.user_id = v_actor
     and m.membership_status = 'active';

  if v_role is null
     or (
       v_role not in ('owner', 'admin')
       and not (v_role = 'manager' and v_invited_by = v_actor)
     ) then
    raise exception 'Insufficient organization role' using errcode = '42501';
  end if;
  if v_status <> 'pending' then
    raise exception 'Only pending invitations can be revoked'
      using errcode = '22023';
  end if;

  update public.organization_invitations
     set status = 'revoked'
   where id = p_invitation_id;

  return p_invitation_id;
end;
$$;
revoke all on function private.revoke_organization_invitation(uuid)
  from public, anon;
grant execute on function private.revoke_organization_invitation(uuid)
  to authenticated;

create or replace function public.revoke_organization_invitation(
  p_invitation_id uuid
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.revoke_organization_invitation(p_invitation_id);
$$;
revoke all on function public.revoke_organization_invitation(uuid)
  from public, anon;
grant execute on function public.revoke_organization_invitation(uuid)
  to authenticated;



-- Auditable member administration. The mobile client cannot write membership
-- roles or statuses directly; all changes pass through this guarded routine.
create table if not exists public.organization_member_events (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  member_user_id uuid not null references auth.users(id) on delete restrict,
  actor_user_id uuid not null references auth.users(id) on delete restrict,
  event_type text not null check (event_type in ('role_changed', 'suspended', 'reactivated')),
  old_role text not null,
  new_role text not null,
  old_status text not null,
  new_status text not null,
  created_at timestamptz not null default now()
);
create index if not exists organization_member_events_org_created_idx
  on public.organization_member_events (organization_id, created_at desc);
alter table public.organization_member_events enable row level security;
grant select on public.organization_member_events to authenticated;

create policy organization_member_events_read_managers
  on public.organization_member_events for select to authenticated
  using (private.is_active_org_manager(organization_id));

create or replace function private.manage_organization_member(
  p_organization_id uuid,
  p_member_user_id uuid,
  p_new_role text default null,
  p_new_status text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_actor_role text;
  v_old_role text;
  v_old_status text;
  v_new_role text;
  v_new_status text;
  v_event_type text;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_member_user_id = v_actor then
    raise exception 'You cannot change your own membership' using errcode = '42501';
  end if;
  if p_new_role is null and p_new_status is null then
    raise exception 'No membership change supplied' using errcode = '22023';
  end if;

  select m.role into v_actor_role
    from public.organization_members m
   where m.organization_id = p_organization_id
     and m.user_id = v_actor
     and m.membership_status = 'active'
   for update;
  if not found or v_actor_role not in ('owner', 'admin') then
    raise exception 'Only an owner or admin may manage members'
      using errcode = '42501';
  end if;

  select m.role, m.membership_status
    into v_old_role, v_old_status
    from public.organization_members m
   where m.organization_id = p_organization_id
     and m.user_id = p_member_user_id
   for update;
  if not found then
    raise exception 'Organization member not found' using errcode = 'P0002';
  end if;
  if v_old_role = 'owner' then
    raise exception 'Owner membership is protected' using errcode = '42501';
  end if;
  if v_actor_role = 'admin' and v_old_role = 'admin' then
    raise exception 'Admins cannot manage another admin' using errcode = '42501';
  end if;

  v_new_role := coalesce(p_new_role, v_old_role);
  v_new_status := coalesce(p_new_status, v_old_status);
  if v_new_role not in ('admin', 'manager', 'technician', 'accountant', 'viewer')
     or v_new_status not in ('active', 'suspended') then
    raise exception 'Invalid role or membership status' using errcode = '22023';
  end if;
  if v_actor_role = 'admin' and v_new_role = 'admin' then
    raise exception 'Only the owner may assign admin role' using errcode = '42501';
  end if;
  if v_new_status = 'suspended' and v_old_status <> 'suspended'
     and v_old_role = 'owner' then
    raise exception 'Owner cannot be suspended' using errcode = '42501';
  end if;

  if v_new_role = v_old_role and v_new_status = v_old_status then
    raise exception 'Membership is already in the requested state'
      using errcode = '22023';
  end if;

  update public.organization_members
     set role = v_new_role,
         membership_status = v_new_status
   where organization_id = p_organization_id
     and user_id = p_member_user_id;

  v_event_type := case
    when v_new_status = 'suspended' and v_old_status <> 'suspended'
      then 'suspended'
    when v_new_status = 'active' and v_old_status = 'suspended'
      then 'reactivated'
    else 'role_changed'
  end;

  insert into public.organization_member_events (
    organization_id, member_user_id, actor_user_id, event_type,
    old_role, new_role, old_status, new_status
  ) values (
    p_organization_id, p_member_user_id, v_actor, v_event_type,
    v_old_role, v_new_role, v_old_status, v_new_status
  );

  return p_member_user_id;
end;
$$;
revoke all on function private.manage_organization_member(uuid, uuid, text, text)
  from public, anon;
grant execute on function private.manage_organization_member(uuid, uuid, text, text)
  to authenticated;

create or replace function public.manage_organization_member(
  p_organization_id uuid,
  p_member_user_id uuid,
  p_new_role text default null,
  p_new_status text default null
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.manage_organization_member(
    p_organization_id, p_member_user_id, p_new_role, p_new_status
  );
$$;
revoke all on function public.manage_organization_member(uuid, uuid, text, text)
  from public, anon;
grant execute on function public.manage_organization_member(uuid, uuid, text, text)
  to authenticated;


-- Audited branch-scope assignment for existing organization members.
-- This is still a design draft: deploy only as part of reviewed migrations.
create table if not exists public.branch_member_events (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  branch_id uuid not null,
  member_user_id uuid not null references auth.users(id) on delete restrict,
  actor_user_id uuid not null references auth.users(id) on delete restrict,
  action text not null check (action in ('granted', 'revoked')),
  created_at timestamptz not null default now(),
  foreign key (branch_id, organization_id)
    references public.branches(id, organization_id) on delete cascade
);
create index if not exists branch_member_events_org_created_idx
  on public.branch_member_events (organization_id, created_at desc);
alter table public.branch_member_events enable row level security;
grant select on public.branch_member_events to authenticated;

-- Managers can inspect branch assignments only within organizations they manage.
create policy branch_members_read_managers
  on public.branch_members for select to authenticated
  using (private.is_active_org_manager(organization_id));

create policy branch_member_events_read_managers
  on public.branch_member_events for select to authenticated
  using (private.is_active_org_manager(organization_id));

create or replace function private.set_organization_member_branches(
  p_organization_id uuid,
  p_member_user_id uuid,
  p_branch_ids uuid[]
)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_actor_role text;
  v_member_role text;
  v_member_status text;
  v_branch_id uuid;
  v_changed integer := 0;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_organization_id is null or p_member_user_id is null
     or p_branch_ids is null then
    raise exception 'Organization, member and branch list are required'
      using errcode = '22023';
  end if;
  if cardinality(p_branch_ids) <> (
    select count(distinct x) from unnest(p_branch_ids) as x
  ) then
    raise exception 'Duplicate branch assignment supplied' using errcode = '22023';
  end if;

  select m.role into v_actor_role
    from public.organization_members m
   where m.organization_id = p_organization_id
     and m.user_id = v_actor
     and m.membership_status = 'active'
   for update;
  if not found or v_actor_role not in ('owner', 'admin') then
    raise exception 'Only an owner or admin may assign branches'
      using errcode = '42501';
  end if;
  if p_member_user_id = v_actor then
    raise exception 'You cannot change your own branch scope'
      using errcode = '42501';
  end if;

  select m.role, m.membership_status
    into v_member_role, v_member_status
    from public.organization_members m
   where m.organization_id = p_organization_id
     and m.user_id = p_member_user_id
   for update;
  if not found or v_member_status <> 'active' then
    raise exception 'Active organization member not found'
      using errcode = 'P0002';
  end if;
  if v_member_role = 'owner' then
    raise exception 'Owner branch scope is protected' using errcode = '42501';
  end if;
  if v_actor_role = 'admin' and v_member_role = 'admin' then
    raise exception 'Admins cannot change another admin branch scope'
      using errcode = '42501';
  end if;

  if exists (
    select 1
      from unnest(p_branch_ids) as requested(branch_id)
     where not exists (
       select 1 from public.branches b
        where b.id = requested.branch_id
          and b.organization_id = p_organization_id
     )
  ) then
    raise exception 'A requested branch does not belong to this organization'
      using errcode = '23514';
  end if;

  with removed as (
    delete from public.branch_members bm
     where bm.organization_id = p_organization_id
       and bm.user_id = p_member_user_id
       and not (bm.branch_id = any(p_branch_ids))
    returning bm.branch_id
  )
  insert into public.branch_member_events (
    organization_id, branch_id, member_user_id, actor_user_id, action
  )
  select p_organization_id, removed.branch_id, p_member_user_id, v_actor, 'revoked'
    from removed;
  get diagnostics v_changed = row_count;

  for v_branch_id in
    select requested.branch_id
      from unnest(p_branch_ids) as requested(branch_id)
  loop
    insert into public.branch_members (organization_id, branch_id, user_id)
    values (p_organization_id, v_branch_id, p_member_user_id)
    on conflict (branch_id, user_id) do nothing;
    if found then
      insert into public.branch_member_events (
        organization_id, branch_id, member_user_id, actor_user_id, action
      ) values (
        p_organization_id, v_branch_id, p_member_user_id, v_actor, 'granted'
      );
      v_changed := v_changed + 1;
    end if;
  end loop;

  return v_changed;
end;
$$;
revoke all on function private.set_organization_member_branches(uuid, uuid, uuid[])
  from public, anon;
grant execute on function private.set_organization_member_branches(uuid, uuid, uuid[])
  to authenticated;

create or replace function public.set_organization_member_branches(
  p_organization_id uuid,
  p_member_user_id uuid,
  p_branch_ids uuid[]
)
returns integer
language sql
security invoker
set search_path = ''
as $$
  select private.set_organization_member_branches(
    p_organization_id, p_member_user_id, p_branch_ids
  );
$$;
revoke all on function public.set_organization_member_branches(uuid, uuid, uuid[])
  from public, anon;
grant execute on function public.set_organization_member_branches(uuid, uuid, uuid[])
  to authenticated;
