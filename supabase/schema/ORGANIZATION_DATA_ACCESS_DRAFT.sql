-- DESIGN DRAFT ONLY — NOT A MIGRATION; NOT APPLIED TO SUPABASE.
-- Shared authorization predicates for future organization_id / branch_id
-- columns on workshop, inventory, purchasing and accounting records.
-- Do not enable these policies until the data migration and client scope
-- propagation are deployed together and tested with distinct user accounts.

create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

-- Organization-wide membership check. Suspended/left/invited memberships
-- never authorize data access.
create or replace function private.is_active_org_member(
  p_organization_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p_organization_id is not null and exists (
    select 1
      from public.organization_members m
     where m.organization_id = p_organization_id
       and m.user_id = auth.uid()
       and m.membership_status = 'active'
  );
$$;
revoke all on function private.is_active_org_member(uuid) from public, anon;
grant execute on function private.is_active_org_member(uuid) to authenticated;

-- Branch-scoped access. Owners and admins can access every branch in their
-- organization; other roles must have an explicit branch_members assignment.
-- A null branch is organization-wide data and is available to active members.
create or replace function private.can_access_org_branch(
  p_organization_id uuid,
  p_branch_id uuid,
  p_allowed_roles text[] default null
)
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
       and (p_allowed_roles is null or m.role = any(p_allowed_roles))
       and (
         p_branch_id is null
         or m.role in ('owner', 'admin')
         or exists (
           select 1
             from public.branch_members bm
            where bm.organization_id = m.organization_id
              and bm.branch_id = p_branch_id
              and bm.user_id = m.user_id
         )
       )
  );
$$;
revoke all on function private.can_access_org_branch(uuid, uuid, text[])
  from public, anon;
grant execute on function private.can_access_org_branch(uuid, uuid, text[])
  to authenticated;

-- Management is narrower than read access. A manager must be assigned to
-- the branch being managed; owner/admin can manage any branch.
create or replace function private.can_manage_org_branch(
  p_organization_id uuid,
  p_branch_id uuid
)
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
       and (
         m.role in ('owner', 'admin')
         or (
           m.role = 'manager'
           and p_branch_id is not null
           and exists (
             select 1
               from public.branch_members bm
              where bm.organization_id = m.organization_id
                and bm.branch_id = p_branch_id
                and bm.user_id = m.user_id
           )
         )
       )
  );
$$;
revoke all on function private.can_manage_org_branch(uuid, uuid)
  from public, anon;
grant execute on function private.can_manage_org_branch(uuid, uuid)
  to authenticated;

-- Policy templates (apply only after adding and backfilling organization_id
-- and branch_id on the target table):
--
-- CREATE POLICY customers_org_branch_read ON public.customers
--   FOR SELECT TO authenticated
--   USING (private.can_access_org_branch(organization_id, branch_id, null));
--
-- CREATE POLICY customers_org_branch_insert ON public.customers
--   FOR INSERT TO authenticated
--   WITH CHECK (private.can_manage_org_branch(organization_id, branch_id));
--
-- Do not leave old permissive owner-only policies in place as a substitute
-- for the organization policy. PostgreSQL permissive policies are OR-ed.
-- Before enabling org access, explicitly review/drop/replace each legacy
-- owner policy and revoke direct writes that should pass through RPCs.
--
-- Required migration order:
-- 1. Add nullable organization_id and branch_id columns + composite FKs.
-- 2. Backfill each legacy owner dataset to a personal organization and default
--    branch without changing owner_id or losing history.
-- 3. Add indexes and NOT NULL only after backfill validation.
-- 4. Replace RLS policies table-by-table, preserving owner access during cutover.
-- 5. Update every repository query/RPC to use selected organization and branch.
-- 6. Test cross-org denial, unassigned-branch denial, suspended-member denial,
--    role restrictions, and owner/admin cross-branch access with separate users.
