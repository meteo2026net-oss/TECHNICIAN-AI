#!/usr/bin/env bash
set -euo pipefail

: "${PGHOST:=127.0.0.1}"
: "${PGPORT:=5432}"
: "${PGUSER:=postgres}"
: "${PGPASSWORD:=postgres}"
: "${PGDATABASE:=technician_ai_test}"
export PGHOST PGPORT PGUSER PGPASSWORD PGDATABASE

psql -v ON_ERROR_STOP=1 -f scripts/postgres_test_bootstrap.sql
psql -v ON_ERROR_STOP=1 -f scripts/test_supabase_drafts_postgres.sql

# Verify the backend rejects unauthorized and malformed branch assignment calls.
expect_denied() {
  local expected="$1"
  local statement="$2"
  local output
  if output="$(psql -v ON_ERROR_STOP=1 -c "$statement" 2>&1)"; then
    echo "FAIL: operation unexpectedly succeeded; expected: $expected"
    exit 1
  fi
  if ! grep -Fq "$expected" <<<"$output"; then
    printf '%s\n' "$output"
    echo "FAIL: expected denial was not returned: $expected"
    exit 1
  fi
  echo "PASS: backend rejected operation: $expected"
}

expect_denied "Only an active owner or admin may create branches" \
  "set role authenticated; select set_config('request.jwt.claim.sub', '20000000-0000-4000-8000-000000000002', false); select public.create_organization_branch('30000000-0000-4000-8000-000000000003', 'Unauthorized branch', null);"

expect_denied "Only an owner or admin may assign branches" \
  "set role authenticated; select set_config('request.jwt.claim.sub', '20000000-0000-4000-8000-000000000002', false); select public.set_organization_member_branches('30000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000002', array[]::uuid[]);"

expect_denied "You cannot change your own branch scope" \
  "set role authenticated; select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000001', false); select public.set_organization_member_branches('30000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000001', array[]::uuid[]);"

expect_denied "Owner branch scope is protected" \
  "set role authenticated; select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000001', false); select public.set_organization_member_branches('30000000-0000-4000-8000-000000000003', '60000000-0000-4000-8000-000000000006', array[]::uuid[]);"

legacy_branch_id="$(psql -At -c "select default_branch_id from private.legacy_owner_workspaces where owner_id = '10000000-0000-4000-8000-000000000001'")"
expect_denied "A requested branch does not belong to this organization" \
  "set role authenticated; select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000001', false); select public.set_organization_member_branches('30000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000002', array['${legacy_branch_id}']::uuid[]);"

expect_denied "Duplicate branch assignment supplied" \
  "set role authenticated; select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000001', false); select public.set_organization_member_branches('30000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000002', array['40000000-0000-4000-8000-000000000004','40000000-0000-4000-8000-000000000004']::uuid[]);"

expect_denied "Only an owner or admin may assign branches" \
  "set role authenticated; select set_config('request.jwt.claim.sub', '70000000-0000-4000-8000-000000000007', false); select public.set_organization_member_branches('30000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000002', array[]::uuid[]);"

expect_denied "Admins cannot change another admin branch scope" \
  "set role authenticated; select set_config('request.jwt.claim.sub', '80000000-0000-4000-8000-000000000008', false); select public.set_organization_member_branches('30000000-0000-4000-8000-000000000003', '90000000-0000-4000-8000-000000000009', array[]::uuid[]);"
