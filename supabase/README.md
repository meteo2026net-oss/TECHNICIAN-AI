# Supabase setup

No Supabase project has been provisioned specifically for TECHNICIAN AI yet.
The only project visible in the connected account belongs to another product and
is inactive, so it must not be reused for this application.

The SQL under `schema/` is a design draft, not an applied migration. This now includes `COMMERCE_SCHEMA_DRAFT.sql` for suppliers, purchase orders, invoices, payments, and expenses. It uses owner-scoped RLS and restricted insert columns for financial records. It deliberately does not provide production posting/receipt RPCs, organization/branch scoping, or verified accounting settlement.

The current draft review has made these security boundaries explicit:
- Privileged database routines are implemented under the non-API `private` schema.
- The callable `public` RPC functions are `SECURITY INVOKER` wrappers only.
- Private routines validate `auth.uid()`, use an empty `search_path`, and have execution revoked from `public` and `anon`.
- Organization creation also creates its default main branch in the same transaction.

A static source guard remains in place, and GitHub Actions also applies the ordered SQL drafts to an ephemeral PostgreSQL 16 instance with seeded multi-account fixtures. CI tests now cover RLS on all 13 operational tables, 16 creator-independent parent relationships, scoped RPCs for workshop/inventory/finance/purchasing, and representative branch-isolation workflows. This is meaningful PostgreSQL execution evidence, but it is **not** a deployment to a dedicated Supabase project or a substitute for staging tests against the actual hosted environment.
When a dedicated project is ready:

1. Install and inspect the current Supabase CLI.
2. Run `supabase migration new workshop_core`.
3. Review the draft SQL and move the approved statements into the generated migration.
4. Link the dedicated project and apply migrations through the normal deployment flow.
5. Test RLS with two different authenticated users and the anon role.
6. Run Supabase Security Advisor and fix all relevant findings.

Never put the database password, secret key, or service-role key in this repository
or in a mobile build.


## Deployment procedure

Before converting any draft into a migration, follow [`DEPLOYMENT_RUNBOOK.md`](./DEPLOYMENT_RUNBOOK.md). It defines the staged migration order, legacy-data verification, organization/branch authorization matrix, concurrency checks, rollback expectations, and production release gates. A passing static guardrail check is not a substitute for applying and testing migrations against a dedicated staging database.


## Operational organization/branch policy drafts

Two additional design drafts now follow the legacy scope backfill:
- `schema/OPERATIONAL_SCOPE_POLICIES_DRAFT.sql` replaces known owner-only permissive policies with active-membership and assigned-branch RLS policies across all 13 operational tables.
- `schema/OPERATIONAL_MULTI_MEMBER_RELATIONS_DRAFT.sql` changes 16 parent-child relationships to match organization and branch rather than record creator, while keeping creator references restrictive on user deletion.

PostgreSQL 16 CI evidence: [run #654](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47721331783) passed the multi-member relation and operational RLS tests. These are still draft SQL files tested in an ephemeral database. Do not apply them directly to a production project. Flutter workshop and commerce repositories now pass the selected organization/branch into scoped reads and RPCs in source. Live Supabase deployment, staging verification, and production signing remain outstanding.


## Branch-scoped application integration — CI #711
The mobile workshop and commerce repositories now accept an active organization/branch scope. Scoped SQL RPC drafts cover work-order status, inventory creation and movements, part issue to work orders, invoices, payments, expenses, financial summaries, purchase-order lifecycle, and receipts. The workshop UI selects a permitted branch and passes it into both workspaces. PostgreSQL 16 CI #711 validates representative cross-member workflows and ledger reconciliation. CI #718 adds negative tests for overpayment, paid-invoice voiding, insufficient stock and over-receipt; CI #720 verifies that no owner-only policy remains on the 13 operational tables.

All of these SQL files remain design drafts tested in ephemeral CI PostgreSQL. They have not been deployed to Supabase. Provision a dedicated project, review migrations, run staging multi-account/RLS tests, and configure production signing before release.


## Migration handoff manifest

The ordered draft dependencies, PostgreSQL CI checks, and hosted deployment gates are tracked in [`MIGRATION_MANIFEST.md`](./MIGRATION_MANIFEST.md). This is not yet a timestamped Supabase migration set; no live project has been provisioned or changed.


## Organization-scoped specialty preferences
The organization model draft now includes `specialty_preferences`, a per-user/per-organization selection independent from paid entitlements. The Flutter workshop loads and saves these selections through authenticated self-scoped RPCs. The private routines require an active membership, validate the catalog identifiers, pin an empty `search_path`, and expose only SECURITY INVOKER wrappers. The table itself has no direct client grants; selecting a specialty never creates a subscription or unlocks paid features. PostgreSQL CI tests verify save, reload, clear, RPC-only table access, and separation from the paid entitlement check.

This remains a schema draft and has not been deployed to Supabase. Add it through the ordered organization migration only after the dedicated staging project is provisioned and reviewed.


## آخر تحقق CI — 7 ديسمبر 2026
CI [#47841442115](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47841442115) اجتاز PostgreSQL 16 المؤقت وSQL guard وFlutter Analyze/Tests وبناء حزم Android الثلاث. يتضمن هذا التحقق RPC محمية لإنشاء فروع المؤسسة بدلاً من INSERT مباشر من الهاتف.

**هذا لا يعني أن Backend مستضاف قد نُشر.** فحص قائمة المشاريع المتصلة لا يزال يُظهر مشروع Meteorology Science Academy فقط، وهو غير نشط ولا يجوز إعادة استخدامه. لا يوجد مشروع مخصص نشط لـ TECHNICIAN-AI، وجميع ملفات `schema/` لا تزال مسودات. لا تُمرر مفاتيح service_role إلى تطبيق Flutter.
