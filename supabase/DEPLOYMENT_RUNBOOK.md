# Supabase deployment runbook — TECHNICIAN AI

## Current state

The SQL files in `schema/` are design drafts. They are not migrations and must not be applied directly to a production database. No dedicated Supabase project has been provisioned for this application. Do not reuse another product's project.

## Non-negotiable prerequisites

- A dedicated Supabase project owned by the application owner.
- A verified project reference and an approved backup/restore plan.
- A reviewed migration set generated from the drafts; preserve the original drafts for traceability.
- Secrets supplied through the deployment environment only. Never commit database passwords, secret keys, or service-role keys, and never place them in a mobile build.
- A staging environment and at least two separate authenticated test accounts representing different organizations, plus an anonymous session.

## Migration sequence

See [`MIGRATION_MANIFEST.md`](./MIGRATION_MANIFEST.md) for the ordered source-draft dependency list and CI verification command. It is a handoff manifest, not a deployable migration set.


1. **Inventory and baseline:** export the current schema, enumerate existing tables/policies/grants, and record row counts and owner identifiers. Stop if any legacy rows cannot be mapped unambiguously.
2. **Core schema:** create workshop tables, organization/member/branch tables, invitations and audit events. Add constraints and indexes without removing existing owner-based access.
3. **Backfill:** run the organization/branch backfill in a transaction on a staging clone first. Verify every legacy row has exactly one intended organization and branch; compare pre/post row counts and preserve pre-existing non-null scope values.
4. **Authorization helpers:** deploy private helper routines with pinned empty search paths and explicit least-privilege EXECUTE grants. Confirm anonymous and PUBLIC roles cannot execute privileged helpers.
5. **Multi-member relationship refactor:** after the initial owner-based commerce transaction schema and organization/branch backfill, apply the reviewed equivalent of `OPERATIONAL_MULTI_MEMBER_RELATIONS_DRAFT.sql`. Replace parent-child `owner_id` equality with organization+branch keys while preserving restrictive creator references. Verify all 16 relationship constraints and all 13 creator foreign keys.
6. **RLS transition:** apply the reviewed equivalent of `OPERATIONAL_SCOPE_POLICIES_DRAFT.sql`. Remove known legacy permissive owner policies before adding the branch-aware policies. PostgreSQL permissive policies are OR-combined; adding a restrictive-looking policy does not neutralize a broader legacy permissive policy.
7. **Scoped RPCs:** apply the reviewed equivalent of `OPERATIONAL_SCOPE_RPCS_DRAFT.sql` only after base schema, backfill, multi-member keys and RLS helpers are in place. It covers work-order status, inventory create/move/issue, invoices, payments, expenses, financial summary, purchase-order lifecycle and receipts. The older commerce transaction draft adds `inventory_movements.work_order_id` and owner-matched constraints; the multi-member refactor must replace those parent links before scoped staff workflows are enabled.
8. **Client integration:** the Flutter workshop and commerce repositories now accept the selected organization/branch and use scoped reads and RPC calls in the source tree. Verify the exact deployed RPC signatures and policies against a dedicated staging project. Client filters and UI role checks are not security boundaries.
9. **Staging verification:** execute the matrix below with real separate accounts, test concurrency and rollback, and inspect Supabase Security Advisor findings. PostgreSQL 16 CI runs in an ephemeral database are valuable regression evidence, not a substitute for staging tests.
10. **Production rollout:** take a fresh backup, apply the reviewed migrations in order, verify health and audit records, then release a production-signed app only after the backend gates pass.

## Required authorization test matrix

| Scenario | Expected result |
|---|---|
| Anonymous user reads or writes protected workshop data | Denied |
| User A accesses User B's personal organization | Denied |
| Active member reads an assigned branch | Allowed according to role |
| Technician accesses an unassigned branch | Denied |
| Branch manager modifies a different branch | Denied |
| Suspended member performs organization operations | Denied |
| Organization-wide record with NULL branch | Only visible to authorized organization roles |
| User changes their own role or suspends themselves | Denied |
| Invitation accepted with a different or unverified email | Denied |
| Direct mobile write changes invoice/payment/receipt workflow state | Denied; use approved RPC |
| Two concurrent receipts exceed ordered quantity | At most the valid remaining quantity is committed |
| Two concurrent payments exceed invoice balance | At most the remaining balance is committed |

## Rollback and evidence

- Prefer additive migrations. Do not drop legacy columns or policies in the same release that introduces organization scope.
- If verification fails, stop rollout and restore the staging/production backup or apply a reviewed compensating migration. Do not attempt an improvised rollback of financial records.
- Keep migration output, policy/grant snapshots, test account identities (non-secret identifiers only), test results, and deployment commit SHA in the release record.
- A passing static script or Flutter test suite is not evidence that PostgreSQL syntax, RLS, transaction isolation, or live backend integration works.

## Release gate

Production release is blocked until all of the following are evidenced: dedicated backend exists; reviewed migrations apply cleanly; cross-organization and branch-isolation tests pass; commerce concurrency tests pass; Flutter repositories use organization/branch context; backup/restore is rehearsed; and Android release artifacts are signed with the owner's production key.
