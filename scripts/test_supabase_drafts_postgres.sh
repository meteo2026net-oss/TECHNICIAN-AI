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

# Verify the database-side role check rejects a technician attempting to
# assign branches. Match the expected error to avoid accepting unrelated fails.
denial_output="$(psql -v ON_ERROR_STOP=1 -c "set role authenticated; select set_config('request.jwt.claim.sub', '20000000-0000-4000-8000-000000000002', false); select public.set_organization_member_branches('30000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000002', array[]::uuid[]);" 2>&1)" && {
  echo "FAIL: technician unexpectedly changed branch assignments"
  exit 1
}
if ! grep -Fq "Only an owner or admin may assign branches" <<<"$denial_output"; then
  printf '%s\n' "$denial_output"
  echo "FAIL: unauthorized branch assignment failed for an unexpected reason"
  exit 1
fi
echo "PASS: technician branch assignment denied by backend"
