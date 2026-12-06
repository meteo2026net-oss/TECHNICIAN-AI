# TECHNICIAN AI — API Contracts (v1 draft)

> Status: design contract only. These routes are not deployed and do not imply a live backend. Implementations must be backed by Supabase migrations, RLS policies, and integration tests before being marked available.

## 1. Runtime and trust boundaries

- Mobile client: Flutter. Admin client: planned web application.
- Identity: Supabase Auth JWT.
- Data plane: PostgreSQL with RLS. Every tenant-owned query is scoped by database policies, not by trusting client-supplied IDs.
- Edge Functions: privileged workflows, AI provider calls, invitations, file processing, and payment webhooks.
- Never ship a service-role key, provider API key, signing secret, or webhook secret to either client.
- The client may send an active organization/branch selector as context. The server must verify membership and branch access on every request.

## 2. Common response envelope

Success:
```json
{ "data": {}, "meta": { "request_id": "uuid" } }
```

Error:
```json
{
  "error": {
    "code": "FORBIDDEN",
    "message": "You do not have permission to perform this action.",
    "fields": {}
  },
  "meta": { "request_id": "uuid" }
}
```

Use stable machine-readable codes. Do not return SQL errors, stack traces, secrets, or provider responses to clients.

## 3. Tenant context

- Personal workspace: `organization_id` may be absent only for explicitly personal records.
- Organization workspace: require a verified `organization_id`.
- Branch-scoped operations: require a `branch_id` belonging to the selected organization and a membership with access to that branch.
- The database derives the actor from `auth.uid()`; client-supplied owner/user IDs are never authoritative.
- Membership roles and capabilities are checked server-side. UI visibility is not authorization.

## 4. Identity and workspace

| Operation | Contract | Authorization |
|---|---|---|
| Read profile | `GET /v1/me` | Authenticated user |
| Update profile | `PATCH /v1/me` | Own profile |
| List workspaces | `GET /v1/organizations` | Current memberships |
| Create workspace | `POST /v1/organizations` | Authenticated user; create owner membership atomically |
| List branches | `GET /v1/organizations/{orgId}/branches` | Organization member |
| Create branch | `POST /v1/organizations/{orgId}/branches` | Owner/admin capability |
| Invite employee | `POST /v1/organizations/{orgId}/invitations` | Invite capability |
| Change membership | `PATCH /v1/organizations/{orgId}/members/{memberId}` | Owner/admin; protect last owner |

Organization creation must create the organization and its initial owner membership in one transaction. Invitation acceptance must be idempotent and bind the invitation to the authenticated email/user.

## 5. Workshop operations

All list endpoints support bounded pagination and deterministic ordering. All writes validate lengths, enum values, ownership, and referenced records server-side.

| Resource | Read | Create | Update |
|---|---|---|---|
| Customers | `GET /v1/customers` | `POST /v1/customers` | `PATCH /v1/customers/{id}` |
| Devices | `GET /v1/devices` | `POST /v1/devices` | `PATCH /v1/devices/{id}` |
| Work orders | `GET /v1/work-orders` | `POST /v1/work-orders` | `PATCH /v1/work-orders/{id}` |
| Inventory items | `GET /v1/inventory/items` | `POST /v1/inventory/items` | `PATCH /v1/inventory/items/{id}` |
| Stock movements | `GET /v1/inventory/movements` | `POST /v1/inventory/movements` | Append-only; correction via reversal |

Work-order status transitions must be validated against an explicit transition graph and recorded in an immutable history table. Inventory changes must be transactional, idempotent where retried, and reject negative stock unless a tenant setting and explicit permission allow it.

## 6. Commercial operations

Planned contracts:
- `/v1/suppliers`, `/v1/purchase-orders`, `/v1/goods-receipts`
- `/v1/quotes`, `/v1/invoices`, `/v1/payments`, `/v1/expenses`
- `/v1/reports/sales`, `/v1/reports/inventory`, `/v1/reports/financial-summary`

Financial documents need immutable numbering rules per organization/branch, currency and tax snapshots, audit events, and explicit void/reversal flows. Never silently overwrite a posted invoice or payment.

## 7. Specialty subscriptions and entitlements

- `GET /v1/specialties`: catalog.
- `GET /v1/me/entitlements`: active entitlements for the authenticated user/workspace.
- `POST /v1/subscriptions/checkout`: create a server-side checkout session.
- `POST /v1/webhooks/billing/{provider}`: verify provider signature, deduplicate event IDs, and update subscription state transactionally.

A user may hold multiple specialty subscriptions. Entitlements are separate from organization employee roles. Never grant paid features based only on client state.

## 8. AI assistant gateway

- `POST /v1/ai/diagnostics`: accept device category, symptoms, observed error codes, and relevant context.
- The function selects an approved provider/model, applies rate limits and tenant quotas, redacts unnecessary personal data, and logs usage metadata without storing secrets.
- Return uncertainty, evidence, and safe next checks. Do not present a guess as a confirmed diagnosis.
- Medical scope is limited to non-critical equipment; do not provide clinical diagnosis or instructions that could compromise patient safety.
- Hazardous, high-voltage, automotive safety, and industrial tasks require safety gating and escalation language.

## 9. Required database invariants

1. RLS enabled on every tenant-owned table.
2. Policies cover SELECT, INSERT, UPDATE, and DELETE independently.
3. Cross-tenant references are rejected by constraints or transaction checks.
4. Organization/branch membership and role checks are server-derived.
5. Audit events are append-only for privileged/business-critical actions.
6. Inventory movement and resulting balance update are atomic.
7. Work-order history is append-only.
8. Webhook event IDs are unique and processing is idempotent.
9. Index tenant and branch foreign keys used by policies.
10. No production readiness claim before automated RLS tests cover two isolated tenants and unauthorized roles.

## 10. Delivery gates

- Gate A — Schema: reviewed migrations apply cleanly to a fresh Supabase project.
- Gate B — Security: RLS tests prove tenant and branch isolation for at least two organizations.
- Gate C — Domain: transactional tests cover work-order transitions, stock movements, invoices, and subscription webhook replay.
- Gate D — Clients: Flutter and admin UI use these contracts and handle loading, empty, validation, permission, and offline/error states.
- Gate E — Release: secrets configured server-side, production signing configured outside Git, backup/restore plan tested, and release artifacts verified.

Until those gates pass, this document remains a target contract, not a statement that the backend is implemented.
