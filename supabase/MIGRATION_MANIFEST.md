# TECHNICIAN-AI database migration manifest

**Status: preparation only.** These source files remain design drafts under `supabase/schema/`; this manifest does not convert them into deployable migrations and does not authorize applying them to any database.

## Required order

The order below matches the `\\ir` sequence exercised by `scripts/test_supabase_drafts_postgres.sql`. CI statically checks that the test harness and this manifest do not drift apart.

| Order | Draft source | Purpose | Depends on |
|---:|---|---|---|
| 1 | `schema/ORGANIZATION_MODEL_DRAFT.sql` | Organizations, branches, memberships, invitations, audit events, specialty preferences and server-side entitlement checks | Supabase Auth |
| 2 | `schema/WORKSHOP_SCHEMA_DRAFT.sql` | Workshop customers, work orders, devices, inventory, status history and base RPCs | Auth; organization model |
| 3 | `schema/COMMERCE_SCHEMA_DRAFT.sql` | Suppliers, purchase orders, invoices, payments and expenses | Workshop core |
| 4 | `schema/COMMERCE_TRANSACTIONS_RPC_DRAFT.sql` | Receipt tables, work-order stock link, atomic purchase/receipt/payment/expense routines | Workshop + commerce schemas |
| 5 | `schema/COMMERCE_PRIVILEGE_HARDENING_DRAFT.sql` | Least-privilege grants and removal of unsafe direct writes | Commerce transaction routines |
| 6 | `schema/ORGANIZATION_DATA_ACCESS_DRAFT.sql` | Private membership/branch authorization helpers and public invoker wrappers | Organization model |
| 7 | `schema/WORKSHOP_ORGANIZATION_BACKFILL_DRAFT.sql` | Transactional legacy organization/branch mapping and branch/org FKs | Workshop + organization + commerce tables; access helpers |
| 8 | `schema/OPERATIONAL_MULTI_MEMBER_RELATIONS_DRAFT.sql` | Replace same-creator parent FKs with organization+branch relationships; make creator deletion restrictive | Backfill complete |
| 9 | `schema/OPERATIONAL_SCOPE_RPCS_DRAFT.sql` | Branch-scoped work-order, inventory, invoice, payment, expense, financial-summary and purchase-order RPCs | Access helpers + multi-member relations |
| 10 | `schema/OPERATIONAL_SCOPE_POLICIES_DRAFT.sql` | Replace legacy owner-only permissive policies with branch-aware RLS on 13 operational tables | Access helpers + multi-member relations + scoped RPC definitions |

## Regression verification

Run the ephemeral PostgreSQL 16 suite before preparing hosted migrations:

```bash
scripts/test_supabase_drafts_postgres.sh
python scripts/check_supabase_drafts.py
```

The CI suite seeds separate organizations, branches, owners, managers and technicians. It verifies branch RLS, cross-member record creation, all 16 multi-member relationship FKs, scoped inventory and financial ledgers, invoice overpayment/void protections, purchase-order receipt reconciliation, and rejection of insufficient stock and over-receipt.

## Hosted deployment gates

1. Provision a dedicated Supabase project for TECHNICIAN-AI; do not reuse another product's project.
2. Capture a baseline schema/policy/grant snapshot and backup.
3. Convert each reviewed draft into timestamped migration files in the exact order above. Preserve the original drafts for traceability and resolve environment-specific assumptions.
4. Apply to staging first, then repeat the full multi-account RLS and concurrency matrix against the hosted project.
5. Verify Supabase Security Advisor findings, backup/restore, logs, and rollback.
6. Only then approve production deployment and sign the Android release with the owner's production key.

No production migration has been applied by this work. A passing ephemeral CI database is not proof of a hosted Supabase deployment.
