#!/usr/bin/env python3
"""Static SQL draft and atomic commerce RPC guardrails; not a PostgreSQL test."""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
SCHEMA = ROOT / "supabase" / "schema"
FILES = {
    "workshop": SCHEMA / "WORKSHOP_SCHEMA_DRAFT.sql",
    "organizations": SCHEMA / "ORGANIZATION_MODEL_DRAFT.sql",
    "commerce": SCHEMA / "COMMERCE_SCHEMA_DRAFT.sql",
    "commerce_transactions": SCHEMA / "COMMERCE_TRANSACTIONS_RPC_DRAFT.sql",
    "commerce_hardening": SCHEMA / "COMMERCE_PRIVILEGE_HARDENING_DRAFT.sql",
    "organization_access": SCHEMA / "ORGANIZATION_DATA_ACCESS_DRAFT.sql",
    "organization_backfill": SCHEMA / "WORKSHOP_ORGANIZATION_BACKFILL_DRAFT.sql",
    "operational_scope": SCHEMA / "OPERATIONAL_SCOPE_POLICIES_DRAFT.sql",
    "multi_member_relations": SCHEMA / "OPERATIONAL_MULTI_MEMBER_RELATIONS_DRAFT.sql",
    "operational_scope_rpcs": SCHEMA / "OPERATIONAL_SCOPE_RPCS_DRAFT.sql",
}
EXPECTED_TABLES = {
    "workshop": (
        "customers", "work_orders", "work_order_status_history",
        "parts_inventory", "customer_devices", "inventory_movements",
    ),
    "organizations": (
        "organizations", "organization_members", "branches",
        "branch_members", "branch_member_events", "specialty_subscriptions", "organization_invitations",
        "organization_member_events",
    ),
    "commerce": (
        "workshop_suppliers", "purchase_orders", "purchase_order_lines",
        "workshop_invoices", "invoice_payments", "workshop_expenses",
    ),
    "commerce_transactions": (),
    "commerce_hardening": (),
    "organization_access": (),
    "organization_backfill": (),
    "multi_member_relations": (),
    "operational_scope_rpcs": (),
    "operational_scope": (
        "customers", "work_orders", "work_order_status_history",
        "parts_inventory", "customer_devices", "inventory_movements",
        "workshop_suppliers", "purchase_orders", "purchase_order_lines",
        "purchase_order_receipts", "workshop_invoices", "invoice_payments",
        "workshop_expenses",
    ),
}

def fail(message: str) -> None:
    print(f"FAIL: {message}")
    sys.exit(1)

def read(name: str) -> str:
    path = FILES[name]
    if not path.is_file():
        fail(f"missing SQL draft: {path.relative_to(ROOT)}")
    return path.read_text(encoding="utf-8")

EXPECTED_APPLY_ORDER = (
    "ORGANIZATION_MODEL_DRAFT.sql",
    "WORKSHOP_SCHEMA_DRAFT.sql",
    "COMMERCE_SCHEMA_DRAFT.sql",
    "COMMERCE_TRANSACTIONS_RPC_DRAFT.sql",
    "COMMERCE_PRIVILEGE_HARDENING_DRAFT.sql",
    "ORGANIZATION_DATA_ACCESS_DRAFT.sql",
    "WORKSHOP_ORGANIZATION_BACKFILL_DRAFT.sql",
    "OPERATIONAL_MULTI_MEMBER_RELATIONS_DRAFT.sql",
    "OPERATIONAL_SCOPE_RPCS_DRAFT.sql",
    "OPERATIONAL_SCOPE_POLICIES_DRAFT.sql",
)


def verify_migration_order() -> None:
    test_sql = (ROOT / "scripts" / "test_supabase_drafts_postgres.sql").read_text(
        encoding="utf-8"
    )
    actual = re.findall(r"^\s*\\ir\s+(\S+)\s*$", test_sql, re.M)
    expected = [f"../supabase/schema/{name}" for name in EXPECTED_APPLY_ORDER]
    if actual != expected:
        fail("PostgreSQL test include order differs from the reviewed migration manifest")

    manifest = (ROOT / "supabase" / "MIGRATION_MANIFEST.md").read_text(
        encoding="utf-8"
    )
    for index, name in enumerate(EXPECTED_APPLY_ORDER, start=1):
        expected_source = f"`schema/{name}`"
        row = r"^\|\s*" + str(index) + r"\s*\|\s*" + re.escape(expected_source) + r"\s*\|"
        if not re.search(row, manifest, re.M):
            fail(f"migration manifest order {index} is missing or incorrect: {name}")


def main() -> None:
    verify_migration_order()
    drafts = {name: read(name) for name in FILES}
    for name, sql in drafts.items():
        if "DESIGN DRAFT ONLY" not in sql and "DESIGN DRAFT" not in sql:
            fail(f"{name} SQL must remain clearly marked as a draft")
        if re.search(r"^\s*(?:as|do)\s+\$(?!\$)\s*$|^\s*\$;\s*$", sql, re.I | re.M):
            fail(f"{name} SQL contains a malformed single-dollar function delimiter")
        if sql.count("$$") % 2:
            fail(f"{name} SQL has an unmatched dollar-quote delimiter")
        if re.search(r"grant\s+all\s+privileges", sql, re.I):
            fail(f"{name} SQL contains an unrestricted ALL PRIVILEGES grant")
        for table in EXPECTED_TABLES[name]:
            if not re.search(
                rf"alter\s+table\s+(?:if\s+exists\s+)?public\.{table}\s+enable\s+row\s+level\s+security",
                sql,
                re.I,
            ):
                fail(f"{name}: RLS is not explicitly enabled for public.{table}")
            if not re.search(
                rf"create\s+policy\s+[\w\"]+\s+on\s+public\.{table}\b",
                sql,
                re.I,
            ):
                fail(f"{name}: no explicit policy found for public.{table}")

    multi_member_relations = drafts["multi_member_relations"]
    if re.search(
        r"foreign\s+key\s*\([^)]*owner_id[^)]*\)\s*references\s+public\.",
        multi_member_relations, re.I | re.S,
    ):
        fail("multi-member relations must not bind parent-child foreign keys to owner_id")
    if len(re.findall(
        r"foreign\s+key\s*\(owner_id\)\s+references\s+auth\.users\(id\)\s+on\s+delete\s+restrict",
        multi_member_relations, re.I,
    )) != 13:
        fail("multi-member relations must preserve creator references without cascading deletes")

    scoped_status_rpc = drafts["operational_scope_rpcs"]
    scoped_status_body = re.search(
        r"create\s+or\s+replace\s+function\s+private\.transition_work_order_status_scoped[\s\S]*?\$\$;",
        scoped_status_rpc, re.I,
    )
    if not scoped_status_body:
        fail("operational scope RPC: scoped work-order status routine is missing")
    for pattern, message in (
        (r"security\s+definer", "scoped status RPC must be private SECURITY DEFINER"),
        (r"set\s+search_path\s*=\s*''", "scoped status RPC must pin an empty search_path"),
        (r"auth\.uid\(\)", "scoped status RPC must derive actor from auth.uid()"),
        (r"can_access_org_branch", "scoped status RPC must validate active branch membership"),
        (r"for\s+update", "scoped status RPC must lock the work order"),
        (r"organization_id\s*=\s*p_organization_id[\s\S]*?branch_id\s*=\s*p_branch_id",
         "scoped status RPC must match the exact organization and branch"),
        (r"update\s+public\.work_orders", "scoped status RPC must update the work order"),
        (r"insert\s+into\s+public\.work_order_status_history",
         "scoped status RPC must append an atomic history event"),
    ):
        if not re.search(pattern, scoped_status_body.group(0), re.I | re.S):
            fail(message)
    if not re.search(
        r"create\s+or\s+replace\s+function\s+public\.transition_work_order_status_scoped[\s\S]*?security\s+invoker",
        scoped_status_rpc, re.I | re.S,
    ):
        fail("operational scope RPC: public SECURITY INVOKER wrapper is missing")

    scoped_stock_body = re.search(
        r"create\s+or\s+replace\s+function\s+private\.record_inventory_movement_scoped[\s\S]*?\$\$;",
        scoped_status_rpc, re.I,
    )
    if not scoped_stock_body:
        fail("operational scope RPC: scoped inventory movement routine is missing")
    for pattern, message in (
        (r"security\s+definer", "scoped inventory RPC must be SECURITY DEFINER"),
        (r"set\s+search_path\s*=\s*''", "scoped inventory RPC must pin an empty search_path"),
        (r"auth\.uid\(\)", "scoped inventory RPC must derive actor from auth.uid()"),
        (r"can_access_org_branch", "scoped inventory RPC must validate active branch membership"),
        (r"for\s+update", "scoped inventory RPC must lock the part row"),
        (r"update\s+public\.parts_inventory", "scoped inventory RPC must update the balance"),
        (r"insert\s+into\s+public\.inventory_movements",
         "scoped inventory RPC must append the ledger row"),
    ):
        if not re.search(pattern, scoped_stock_body.group(0), re.I | re.S):
            fail(message)
    if not re.search(
        r"create\s+or\s+replace\s+function\s+public\.record_inventory_movement_scoped[\s\S]*?security\s+invoker",
        scoped_status_rpc, re.I | re.S,
    ):
        fail("operational scope RPC: public scoped inventory SECURITY INVOKER wrapper is missing")

    for routine, table, required in (
        ("create_inventory_part_scoped", "public.parts_inventory", (
            r"security\s+definer", r"set\s+search_path\s*=\s*''",
            r"auth\.uid\(\)", r"can_access_org_branch",
            r"insert\s+into\s+public\.parts_inventory",
            r"insert\s+into\s+public\.inventory_movements",
        )),
        ("issue_part_to_work_order_scoped", "public.inventory_movements", (
            r"security\s+definer", r"set\s+search_path\s*=\s*''",
            r"auth\.uid\(\)", r"can_access_org_branch",
            r"for\s+update", r"insufficient stock",
            r"update\s+public\.parts_inventory",
            r"insert\s+into\s+public\.inventory_movements",
        )),
    ):
        body = re.search(
            rf"create\s+or\s+replace\s+function\s+private\.{routine}[\s\S]*?\$\$;",
            scoped_status_rpc, re.I,
        )
        if not body:
            fail(f"operational scope RPC: {routine} is missing")
        for pattern in required:
            if not re.search(pattern, body.group(0), re.I | re.S):
                fail(f"operational scope RPC: {routine} missing required guard {pattern}")
        if not re.search(
            rf"create\s+or\s+replace\s+function\s+public\.{routine}[\s\S]*?security\s+invoker",
            scoped_status_rpc, re.I | re.S,
        ):
            fail(f"operational scope RPC: public SECURITY INVOKER wrapper missing for {routine}")

    for routine, required in (
        ("create_workshop_invoice_scoped", (
            r"security\s+definer", r"set\s+search_path\s*=\s*''",
            r"auth\.uid\(\)", r"can_access_org_branch",
            r"organization_id\s*=\s*p_organization_id",
            r"branch_id\s*=\s*p_branch_id",
            r"insert\s+into\s+public\.workshop_invoices",
        )),
        ("record_invoice_payment_scoped", (
            r"security\s+definer", r"set\s+search_path\s*=\s*''",
            r"auth\.uid\(\)", r"can_access_org_branch",
            r"for\s+update", r"payment exceeds invoice balance",
            r"insert\s+into\s+public\.invoice_payments",
            r"update\s+public\.workshop_invoices",
        )),
        ("void_workshop_invoice_scoped", (
            r"security\s+definer", r"set\s+search_path\s*=\s*''",
            r"auth\.uid\(\)", r"can_access_org_branch",
            r"for\s+update", r"invoice_payments",
            r"update\s+public\.workshop_invoices",
        )),
        ("create_workshop_expense_scoped", (
            r"security\s+definer", r"set\s+search_path\s*=\s*''",
            r"auth\.uid\(\)", r"can_access_org_branch",
            r"organization_id\s*=\s*p_organization_id",
            r"branch_id\s*=\s*p_branch_id",
            r"insert\s+into\s+public\.workshop_expenses",
        )),
        ("get_workshop_financial_summary_scoped", (
            r"security\s+definer", r"set\s+search_path\s*=\s*''",
            r"auth\.uid\(\)", r"can_access_org_branch",
            r"organization_id\s*=\s*p_organization_id",
            r"branch_id\s*=\s*p_branch_id",
            r"jsonb_build_object",
        )),
    ):
        body = re.search(
            rf"create\s+or\s+replace\s+function\s+private\.{routine}[\s\S]*?\$\$;",
            scoped_status_rpc, re.I,
        )
        if not body:
            fail(f"operational scope RPC: {routine} is missing")
        for pattern in required:
            if not re.search(pattern, body.group(0), re.I | re.S):
                fail(f"operational scope RPC: {routine} missing required guard {pattern}")
        if not re.search(
            rf"create\s+or\s+replace\s+function\s+public\.{routine}[\s\S]*?security\s+invoker",
            scoped_status_rpc, re.I | re.S,
        ):
            fail(f"operational scope RPC: public SECURITY INVOKER wrapper missing for {routine}")

    for routine, required in (
        ("create_purchase_order_scoped", (
            r"security\s+definer", r"set\s+search_path\s*=\s*''",
            r"auth\.uid\(\)", r"can_access_org_branch",
            r"organization_id\s*=\s*p_organization_id",
            r"branch_id\s*=\s*p_branch_id",
            r"duplicate inventory item", r"insert\s+into\s+public\.purchase_orders",
            r"insert\s+into\s+public\.purchase_order_lines",
        )),
        ("submit_purchase_order_scoped", (
            r"security\s+definer", r"set\s+search_path\s*=\s*''",
            r"auth\.uid\(\)", r"can_access_org_branch",
            r"for\s+update", r"status\s*<>\s*'draft'",
            r"update\s+public\.purchase_orders",
        )),
        ("cancel_purchase_order_scoped", (
            r"security\s+definer", r"set\s+search_path\s*=\s*''",
            r"auth\.uid\(\)", r"can_access_org_branch",
            r"for\s+update", r"purchase_order_receipts",
            r"update\s+public\.purchase_orders",
        )),
        ("receive_purchase_order_line_scoped", (
            r"security\s+definer", r"set\s+search_path\s*=\s*''",
            r"auth\.uid\(\)", r"can_access_org_branch",
            r"for\s+update", r"receipt exceeds remaining quantity",
            r"update\s+public\.purchase_order_lines",
            r"update\s+public\.parts_inventory",
            r"insert\s+into\s+public\.inventory_movements",
            r"insert\s+into\s+public\.purchase_order_receipts",
            r"update\s+public\.purchase_orders",
        )),
    ):
        body = re.search(
            rf"create\s+or\s+replace\s+function\s+private\.{routine}[\s\S]*?\$\$;",
            scoped_status_rpc, re.I,
        )
        if not body:
            fail(f"operational scope RPC: {routine} is missing")
        for pattern in required:
            if not re.search(pattern, body.group(0), re.I | re.S):
                fail(f"operational scope RPC: {routine} missing required guard {pattern}")
        if not re.search(
            rf"create\s+or\s+replace\s+function\s+public\.{routine}[\s\S]*?security\s+invoker",
            scoped_status_rpc, re.I | re.S,
        ):
            fail(f"operational scope RPC: public SECURITY INVOKER wrapper missing for {routine}")

    operational_scope = drafts["operational_scope"]
    operational_scope_lower = operational_scope.lower()
    for legacy_name in (
        "customers_owner_select", "work_orders_owner_select",
        "customer_devices_owner_select", "parts_owner_select",
        "inventory_movements_owner_select", "purchase_orders_owner_all",
        "workshop_invoices_owner_select", "invoice_payments_owner_select",
    ):
        if f"create policy {legacy_name}" in operational_scope_lower:
            fail(f"operational scope: legacy permissive policy {legacy_name} must not be recreated")
    for table in EXPECTED_TABLES["operational_scope"]:
        if f"drop policy if exists" not in operational_scope_lower or f"on public.{table}" not in operational_scope_lower:
            fail(f"operational scope: legacy policy for {table} must be explicitly removed")

    workshop = drafts["workshop"]
    transition = re.search(
        r"create\s+or\s+replace\s+function\s+private\.transition_work_order_status[\s\S]*?\$\$;",
        workshop, re.I,
    )
    if not transition:
        fail("workshop: private atomic work-order transition routine missing")
    for pattern, message in (
        (r"security\s+definer", "work-order transition must be a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "work-order transition must pin an empty search_path"),
        (r"auth\.uid\(\)", "work-order transition must derive the owner from auth.uid()"),
        (r"for\s+update", "work-order transition must lock the target work order"),
        (r"w\.id\s*=\s*p_work_order_id[\s\S]*?w\.owner_id\s*=\s*v_owner_id[\s\S]*?for\s+update", "work-order transition must lock only a record owned by the authenticated user"),
        (r"changed_by\s*,?\s*\)[\s\S]*?v_owner_id", "work-order audit event must attribute the authenticated actor"),
        (r"old_status\s*,\s*new_status\s*,\s*changed_by", "work-order audit event must record both transition states and actor"),
        (r"not\s+\(p_new_status\s*=\s*any\(v_allowed\)\)", "work-order transition must enforce the allowed transition graph"),
        (r"update\s+public\.work_orders", "work-order transition must update the work order atomically"),
        (r"insert\s+into\s+public\.work_order_status_history", "work-order transition must append an audit event atomically"),
    ):
        if not re.search(pattern, transition.group(0), re.I | re.S):
            fail(message)
    if not re.search(
        r"revoke\s+all\s+on\s+function\s+private\.transition_work_order_status",
        workshop, re.I,
    ) or not re.search(r"from\s+public\s*,\s*anon", workshop, re.I):
        fail("workshop: work-order transition must revoke PUBLIC/anon execution")
    if not re.search(
        r"grant\s+execute\s+on\s+function\s+private\.transition_work_order_status",
        workshop, re.I,
    ) or not re.search(r"to\s+authenticated", workshop, re.I):
        fail("workshop: work-order transition must grant execution only to authenticated callers")
    if not re.search(
        r"create\s+or\s+replace\s+function\s+public\.transition_work_order_status[\s\S]*?security\s+invoker",
        workshop, re.I | re.S,
    ):
        fail("workshop: public invoker wrapper missing for work-order transition")
    if re.search(
        r"grant\s+(?:insert|update|delete)[^;]*on\s+public\.work_order_status_history",
        workshop, re.I | re.S,
    ):
        fail("workshop: clients must not directly mutate work-order status history")
    if re.search(
        r"create\s+policy\s+\w+\s+on\s+public\.work_order_status_history\s+for\s+(?:insert|update|delete|all)\b",
        workshop, re.I,
    ):
        fail("workshop: direct work-order status history mutation policies are forbidden")

    if re.search(
        r"grant\s+(?:update|all)\b[^;]*\bon\s+public\.work_orders",
        workshop, re.I | re.S,
    ):
        fail("workshop: clients must not directly update work orders; use the atomic transition RPC")
    if re.search(
        r"create\s+policy\s+\w+\s+on\s+public\.work_orders\s+for\s+(?:update|all)\b",
        workshop, re.I,
    ):
        fail("workshop: direct work-order update policies are forbidden")

    commerce = drafts["commerce"]
    # Direct client writes must not change workflow/accounting state or stock.
    forbidden_column_grants = (
        (r"grant\s+insert\s*\([^)]*\bstatus\b[^)]*\)\s+on\s+public\.workshop_invoices", "invoice status"),
        (r"grant\s+insert\s*\([^)]*\breceived_quantity\b[^)]*\)\s+on\s+public\.purchase_order_lines", "received quantity"),
        (r"grant\s+update\s+[^;]*\bon\s+public\.parts_inventory", "inventory balance"),
    )
    for pattern, label in forbidden_column_grants:
        if re.search(pattern, commerce, re.I | re.S):
            fail(f"commerce grants allow direct client modification of {label}")

    # Financial writes should be append-only from the mobile client's perspective.
    if not re.search(
        r"grant\s+insert\s*\([^)]*\)\s+on\s+public\.invoice_payments\s+to\s+authenticated",
        commerce,
        re.I | re.S,
    ):
        fail("invoice_payments must use a restricted INSERT column grant")
    if re.search(
        r"grant\s+insert\s*\([^)]*\)\s+on\s+public\.workshop_expenses\s+to\s+authenticated",
        commerce,
        re.I | re.S,
    ):
        fail("workshop_expenses inserts must be restricted to the trusted RPC")

    # Privileged routines belong only in private; public entry points are invoker wrappers.
    for name in ("workshop", "organizations"):
        sql = drafts[name]
        public_functions = re.finditer(
            r"create\s+or\s+replace\s+function\s+public\.[\s\S]*?as\s+(?:\$\$|')",
            sql,
            re.I,
        )
        for function in public_functions:
            if re.search(r"security\s+definer", function.group(0), re.I):
                fail(f"{name}: SECURITY DEFINER must not be exposed in public")
        if "create schema if not exists private" not in sql.lower():
            fail(f"{name}: private schema declaration missing")

    workshop = drafts["workshop"]
    inventory_receipt = re.search(
        r"create\s+or\s+replace\s+function\s+private\.record_inventory_movement[\s\S]*?\$\$;",
        workshop,
        re.I,
    )
    if not inventory_receipt:
        fail("workshop: inventory movement RPC body missing")
    for pattern, message in (
        (r"security\s+definer", "inventory movement must be a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "inventory movement must pin an empty search_path"),
        (r"length\s*\(\s*trim\s*\(\s*coalesce\s*\(p_note,\s*''\)\)\s*\)\s*>\s*500", "inventory movement note must be limited to 500 characters"),
        (r"for\s+update", "inventory movement must lock the stock row"),
        (r"p_movement_type\s*=\s*'in'[\s\S]*?2147483647\s*-\s*p_quantity", "stock-in must reject integer overflow"),
        (r"p_movement_type\s*=\s*'out'[\s\S]*?v_current_quantity\s*<\s*p_quantity", "stock-out must prevent negative inventory"),
    ):
        if not re.search(pattern, inventory_receipt.group(0), re.I | re.S):
            fail(message)

    if not re.search(
        r"p_quantity\s+is\s+null\s+or\s+p_quantity\s*<=\s*0",
        inventory_receipt.group(0),
        re.I,
    ):
        fail("inventory movement must reject null and non-positive quantities")

    inventory_part = re.search(
        r"create\s+or\s+replace\s+function\s+private\.create_inventory_part[\s\S]*?\$\$;",
        workshop,
        re.I,
    )
    if not inventory_part:
        fail("workshop: create inventory part RPC body missing")
    for pattern, message in (
        (r"security\s+definer", "inventory creation must be a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "inventory creation must pin an empty search_path"),
        (r"p_quantity\s+is\s+null\s+or\s+p_quantity\s*<\s*0", "opening stock must reject null and negative quantities"),
        (r"p_reorder_level\s+is\s+null\s+or\s+p_reorder_level\s*<\s*0", "reorder level must reject null and negative quantities"),
        (r"insert\s+into\s+public\.inventory_movements", "opening stock must append an inventory ledger entry"),
    ):
        if not re.search(pattern, inventory_part.group(0), re.I | re.S):
            fail(message)

    if not re.search(
        r"grant\s+insert\s*\(\s*owner_id\s*,\s*customer_id\s*,\s*device_id\s*,\s*title\s*,\s*description\s*\)\s+on\s+public\.work_orders\s+to\s+authenticated",
        workshop,
        re.I,
    ):
        fail("workshop: authenticated work-order INSERT grant must include optional device_id")

    device_column_position = workshop.lower().find(
        "alter table public.work_orders"
    )
    device_column_statement = workshop.lower().find(
        "add column if not exists device_id uuid"
    )
    device_insert_grant = workshop.lower().find(
        "grant insert (owner_id, customer_id, device_id, title, description)"
    )
    if (
        device_column_position < 0
        or device_column_statement < device_column_position
        or device_insert_grant < 0
        or device_column_statement > device_insert_grant
    ):
        fail("workshop: device_id column must be added before its column-level INSERT grant")

    for pattern, message in (
        (r"device_id\s+uuid", "work orders must support an optional registered device"),
        (r"unique\s*\(id,\s*owner_id,\s*customer_id\)", "customer devices must expose the composite ownership key"),
        (r"foreign\s+key\s*\(device_id,\s*owner_id,\s*customer_id\)[\s\S]*?references\s+public\.customer_devices\s*\(id,\s*owner_id,\s*customer_id\)", "repair orders must bind the selected device to the same customer and owner"),
    ):
        if not re.search(pattern, workshop, re.I | re.S):
            fail(message)

    organizations = drafts["organizations"]
    invitation_table = re.search(
        r"create\s+table\s+if\s+not\s+exists\s+public\.organization_invitations\s*\([\s\S]*?\);",
        organizations,
        re.I,
    )
    if not invitation_table:
        fail("organizations: invitation table definition missing")
    for pattern, message in (
        (r"invited_email\s+text\s+not\s+null", "invitations must bind to an email"),
        (r"role\s+in\s*\('admin',\s*'manager',\s*'technician',\s*'accountant',\s*'viewer'\)", "invitations must not grant owner role"),
        (r"expires_at\s+timestamptz\s+not\s+null", "invitations must expire"),
    ):
        if not re.search(pattern, invitation_table.group(0), re.I | re.S):
            fail(message)

    invite_create = re.search(
        r"create\s+or\s+replace\s+function\s+private\.create_organization_invitation[\s\S]*?\$\$;",
        organizations,
        re.I,
    )
    if not invite_create:
        fail("organizations: invitation creation RPC missing")
    if not re.search(
        r"p_role\s*<>\s*'admin'[\s\S]*?p_branch_id\s+is\s+null",
        invite_create.group(0),
        re.I,
    ):
        fail("organizations: non-admin invitations must require an explicit branch")

    if not re.search(
        r"v_actor_role\s*=\s*'manager'[\s\S]*?public\.branch_members[\s\S]*?bm\.branch_id\s*=\s*p_branch_id[\s\S]*?bm\.user_id\s*=\s*v_actor",
        invite_create.group(0),
        re.I,
    ):
        fail("organizations: managers must invite members only to assigned branches")

    invite_accept = re.search(
        r"create\s+or\s+replace\s+function\s+private\.accept_organization_invitation[\s\S]*?\$\$;",
        organizations,
        re.I,
    )
    if not invite_accept:
        fail("organizations: invitation acceptance RPC missing")
    for pattern, message in (
        (r"security\s+definer", "invitation acceptance must be private SECURITY DEFINER"),
        (r"set\s+search_path\s*=\s*''", "invitation acceptance must pin empty search_path"),
        (r"auth\.uid\(\)", "invitation acceptance must derive caller identity"),
        (r"email_confirmed_at\s+is\s+not\s+null", "invitation acceptance must require verified email"),
        (r"invited_email\s*=\s*v_email", "invitation acceptance must match the verified email"),
        (r"for\s+update", "invitation acceptance must lock the invitation"),
        (r"expires_at\s*<=\s*now\(\)", "invitation acceptance must enforce expiry"),
        (r"insert\s+into\s+public\.organization_members", "invitation acceptance must create membership"),
        (r"update\s+public\.organization_invitations[\s\S]*?status\s*=\s*'accepted'", "invitation acceptance must consume the invitation"),
    ):
        if not re.search(pattern, invite_accept.group(0), re.I | re.S):
            fail(message)

    invite_revoke = re.search(
        r"create\s+or\s+replace\s+function\s+private\.revoke_organization_invitation[\s\S]*?\$\$;",
        organizations,
        re.I,
    )
    if not invite_revoke:
        fail("organizations: invitation revocation RPC missing")
    for pattern, message in (
        (r"security\s+definer", "invitation revocation must be private SECURITY DEFINER"),
        (r"set\s+search_path\s*=\s*''", "invitation revocation must pin empty search_path"),
        (r"auth\.uid\(\)", "invitation revocation must derive caller identity"),
        (r"for\s+update", "invitation revocation must lock the invitation"),
        (r"v_role\s+is\s+null", "invitation revocation must reject non-members"),
        (r"v_status\s*<>\s*'pending'", "invitation revocation must only revoke pending invitations"),
        (r"set\s+status\s*=\s*'revoked'", "invitation revocation must persist revoked state"),
    ):
        if not re.search(pattern, invite_revoke.group(0), re.I | re.S):
            fail(message)

    if not re.search(
        r"create\s+or\s+replace\s+function\s+private\.is_active_org_manager[\s\S]*?security\s+definer[\s\S]*?set\s+search_path\s*=\s*''",
        organizations,
        re.I | re.S,
    ):
        fail("organizations: non-recursive manager RLS helper missing")

    member_management = re.search(
        r"create\s+or\s+replace\s+function\s+private\.manage_organization_member[\s\S]*?\$\$;",
        organizations,
        re.I,
    )
    if not member_management:
        fail("organizations: guarded member management RPC missing")
    for pattern, message in (
        (r"security\s+definer", "member management must be SECURITY DEFINER"),
        (r"set\s+search_path\s*=\s*''", "member management must pin empty search_path"),
        (r"auth\.uid\(\)", "member management must derive actor from auth.uid()"),
        (r"p_member_user_id\s*=\s*v_actor", "member management must prevent self privilege changes"),
        (r"for\s+update", "member management must lock actor and target membership rows"),
        (r"v_old_role\s*=\s*'owner'", "member management must protect owner membership"),
        (r"v_actor_role\s*=\s*'admin'\s+and\s+v_old_role\s*=\s*'admin'", "admins must not manage peer admins"),
        (r"v_new_role\s+not\s+in", "member management must allowlist roles"),
        (r"v_new_status\s+not\s+in", "member management must allowlist membership statuses"),
        (r"insert\s+into\s+public\.organization_member_events", "member changes must append an audit event"),
    ):
        if not re.search(pattern, member_management.group(0), re.I | re.S):
            fail(message)
    if not re.search(
        r"create\s+or\s+replace\s+function\s+public\.manage_organization_member[\s\S]*?security\s+invoker",
        organizations,
        re.I | re.S,
    ):
        fail("organizations: public invoker wrapper missing for member management")
    if not re.search(
        r"create\s+policy\s+organization_member_events_read_managers\s+on\s+public\.organization_member_events",
        organizations,
        re.I,
    ):
        fail("organizations: member audit log read policy missing")

    hardening = drafts["commerce_hardening"]
    for table in ("purchase_orders", "purchase_order_lines", "workshop_invoices", "invoice_payments"):
        if not re.search(
            rf"revoke\s+insert\s*,\s*update\s*,\s*delete\s+on\s+public\.{table}\s+from\s+authenticated",
            hardening,
            re.I,
        ):
            fail(f"commerce hardening: direct authenticated writes remain enabled for {table}")
        if not re.search(
            rf"grant\s+select\s+on\s+public\.{table}\s+to\s+authenticated",
            hardening,
            re.I,
        ):
            fail(f"commerce hardening: authenticated read access missing for {table}")
    for table, columns in (
        ("purchase_orders", r"owner_id\s*,\s*supplier_id\s*,\s*reference\s*,\s*notes"),
        ("purchase_order_lines", r"owner_id\s*,\s*purchase_order_id\s*,\s*part_id\s*,\s*description\s*,\s*quantity\s*,\s*unit_cost_minor"),
        ("workshop_invoices", r"owner_id\s*,\s*customer_id\s*,\s*work_order_id\s*,\s*subtotal_minor\s*,\s*tax_minor\s*,\s*total_minor\s*,\s*due_at"),
        ("invoice_payments", r"owner_id\s*,\s*invoice_id\s*,\s*amount_minor\s*,\s*method\s*,\s*reference"),
    ):
        if not re.search(
            rf"revoke\s+insert\s*\(\s*{columns}\s*\)\s+on\s+public\.{table}\s+from\s+authenticated",
            hardening,
            re.I | re.S,
        ):
            fail(f"commerce hardening: column-level INSERT privilege not revoked for {table}")

    for routine in (
        "create_purchase_order", "submit_purchase_order",
        "receive_purchase_order_line", "create_workshop_invoice",
        "record_invoice_payment", "cancel_purchase_order", "void_workshop_invoice",
    ):
        if not re.search(
            rf"grant\s+execute\s+on\s+function\s+public\.{routine}\s*\(",
            hardening,
            re.I,
        ):
            fail(f"commerce hardening: authenticated RPC execute grant missing for {routine}")

    transactions = drafts["commerce_transactions"]
    payment_rpc = re.search(
        r"create\s+or\s+replace\s+function\s+private\.record_invoice_payment[\s\S]*?\$\$;",
        transactions,
        re.I,
    )
    if not payment_rpc:
        fail("commerce transactions: invoice payment RPC body missing")
    for pattern, message in (
        (r"security\s+definer", "invoice payment must use a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "invoice payment must pin an empty search_path"),
        (r"auth\.uid\(\)", "invoice payment must derive identity from auth.uid()"),
        (r"p_amount_minor\s+is\s+null\s+or\s+p_amount_minor\s*<=\s*0", "invoice payment must reject null/non-positive amounts"),
        (r"length\(trim\(p_method\)\)\s+not\s+between\s+1\s+and\s+40", "invoice payment must bound the normalized method length"),
        (r"length\(coalesce\(p_reference,\s*''\)\)\s*>\s*120", "invoice payment must bound the optional reference length"),
        (r"nullif\(trim\(coalesce\(p_reference,\s*''\)\),\s*''\)", "invoice payment must normalize blank references to NULL"),
        (r"v_status\s+not\s+in\s*\('issued',\s*'overdue',\s*'partially_paid'\)", "invoice payment must fail closed to explicitly payable invoice statuses"),
        (r"v_total\s+is\s+null\s+or\s+v_total\s*<=\s*0", "invoice payment must reject invalid invoice totals"),
        (r"for\s+update", "invoice payment must lock the invoice against concurrent payment/void operations"),
        (r"sum\(p\.amount_minor\)", "invoice payment must reconcile the existing payment ledger"),
        (r"v_paid\s*\+\s*p_amount_minor::numeric\s*>\s*v_total::numeric", "invoice payment must prevent overpayment using numeric arithmetic"),
        (r"insert\s+into\s+public\.invoice_payments", "invoice payment must append a payment ledger row"),
        (r"update\s+public\.workshop_invoices[\s\S]*?set\s+status\s*=\s*case", "invoice payment must update settlement status atomically"),
    ):
        if not re.search(pattern, payment_rpc.group(0), re.I | re.S):
            fail(message)

    if "DESIGN DRAFT ONLY" not in transactions:
        fail("commerce transaction routines must remain clearly marked as a draft")
    if not re.search(r"alter\s+table\s+public\.purchase_order_receipts\s+enable\s+row\s+level\s+security", transactions, re.I):
        fail("commerce transactions: receipt ledger RLS is not enabled")
    if not re.search(r"create\s+policy\s+[\w\"]+\s+on\s+public\.purchase_order_receipts\b", transactions, re.I):
        fail("commerce transactions: receipt ledger owner policy is missing")
    for routine in ("create_purchase_order", "submit_purchase_order", "cancel_purchase_order", "create_workshop_invoice", "receive_purchase_order_line", "record_invoice_payment", "void_workshop_invoice"):
        if not re.search(r"create\s+or\s+replace\s+function\s+private\." + routine, transactions, re.I):
            fail(f"commerce transactions: private implementation missing for {routine}")
        public_wrapper = re.search(r"create\s+or\s+replace\s+function\s+public\." + routine + r"[\s\S]*?as\s+\$\$", transactions, re.I)
        if not public_wrapper or not re.search(r"security\s+invoker", public_wrapper.group(0), re.I):
            fail(f"commerce transactions: public invoker wrapper missing for {routine}")
    if re.search(r"grant\s+insert\s*\([^)]*\)\s+on\s+public\.purchase_order_receipts", transactions, re.I | re.S):
        fail("commerce transactions: clients must not insert receipt ledger rows directly")


    receipt_rpc = re.search(
        r"create\s+or\s+replace\s+function\s+private\.receive_purchase_order_line[\s\S]*?\$\$;",
        transactions,
        re.I,
    )
    if not receipt_rpc:
        fail("commerce transactions: purchase receipt RPC body missing")
    for pattern, message in (
        (r"security\s+definer", "purchase receipt must be a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "purchase receipt must pin an empty search_path"),
        (r"auth\.uid\(\)", "purchase receipt must derive identity from auth.uid()"),
        (r"p_quantity\s+is\s+null\s+or\s+p_quantity\s*<=\s*0", "purchase receipt must reject null/non-positive quantity"),
        (r"v_order_status\s+not\s+in\s*\('submitted',\s*'partially_received'\)", "purchase receipt must reject closed orders"),
        (r"p_quantity\s*>\s*v_ordered\s*-\s*v_received", "purchase receipt must bound receipt by remaining quantity without integer addition"),
        (r"v_stock\s*>\s*2147483647\s*-\s*p_quantity", "purchase receipt must prevent stock integer overflow"),
        (r"update\s+public\.purchase_order_lines[\s\S]*?received_quantity\s*=\s*received_quantity\s*\+\s*p_quantity", "purchase receipt must update received quantity atomically"),
        (r"update\s+public\.parts_inventory[\s\S]*?quantity\s*=\s*quantity\s*\+\s*p_quantity", "purchase receipt must update inventory atomically"),
        (r"insert\s+into\s+public\.inventory_movements", "purchase receipt must append an inventory ledger movement"),
        (r"insert\s+into\s+public\.purchase_order_receipts", "purchase receipt must append a receipt audit record"),
        (r"set\s+status\s*=\s*case[\s\S]*?then\s+'received'[\s\S]*?else\s+'partially_received'", "purchase receipt must derive order status from all received lines"),
    ):
        if not re.search(pattern, receipt_rpc.group(0), re.I | re.S):
            fail(message)
    if len(re.findall(r"\bfor\s+update\b", receipt_rpc.group(0), re.I)) < 3:
        fail("purchase receipt must lock order, line, and inventory rows")
    if not re.search(
        r"revoke\s+all\s+on\s+function\s+private\.receive_purchase_order_line\s*\(uuid,\s*integer\)[\s\S]*?from\s+public,\s*anon",
        transactions,
        re.I,
    ) or not re.search(
        r"grant\s+execute\s+on\s+function\s+private\.receive_purchase_order_line\s*\(uuid,\s*integer\)[\s\S]*?to\s+authenticated",
        transactions,
        re.I,
    ):
        fail("purchase receipt private RPC must revoke PUBLIC/anon and grant authenticated execution")

    issue_part = re.search(
        r"create\s+or\s+replace\s+function\s+private\.issue_part_to_work_order[\s\S]*?\$\$;",
        transactions,
        re.I,
    )
    if not issue_part:
        fail("commerce transactions: work-order part issue RPC body missing")
    for pattern, message in (
        (r"security\s+definer", "part issue must be a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "part issue must pin an empty search_path"),
        (r"auth\.uid\(\)", "part issue must derive identity from auth.uid()"),
        (r"for\s+update", "part issue must lock work order and inventory item"),
        (r"v_order_status\s+in\s*\('delivered'\s*,\s*'cancelled'\)", "part issue must reject closed work orders"),
        (r"v_current_quantity\s*<\s*p_quantity", "part issue must prevent negative inventory"),
        (r"update\s+public\.parts_inventory", "part issue must update inventory atomically"),
        (r"insert\s+into\s+public\.inventory_movements", "part issue must write an inventory ledger row"),
        (r"work_order_id", "part issue must link the ledger to its work order"),
    ):
        if not re.search(pattern, issue_part.group(0), re.I | re.S):
            fail(message)

    if not re.search(
        r"alter\s+table\s+public\.inventory_movements\s+add\s+column\s+if\s+not\s+exists\s+work_order_id",
        transactions,
        re.I,
    ):
        fail("commerce transactions: inventory movement work-order link missing")
    if not re.search(
        r"create\s+or\s+replace\s+function\s+public\.issue_part_to_work_order[\s\S]*?security\s+invoker",
        transactions,
        re.I | re.S,
    ):
        fail("commerce transactions: public invoker wrapper missing for part issue")

    if len(re.findall(r"\bfor\s+update\b", issue_part.group(0), re.I)) < 2:
        fail("part issue must lock both the work order and inventory item")
    if not re.search(
        r"foreign\s+key\s*\(\s*work_order_id\s*,\s*owner_id\s*\)[\s\S]*?references\s+public\.work_orders\s*\(\s*id\s*,\s*owner_id\s*\)",
        transactions,
        re.I | re.S,
    ):
        fail("commerce transactions: work-order movement link must enforce matching ownership")

    if not re.search(
        r"create\s+index\s+if\s+not\s+exists\s+inventory_movements_work_order_idx[\s\S]*?on\s+public\.inventory_movements\s*\(\s*work_order_id\s*,\s*created_at\s+desc\s*\)",
        transactions,
        re.I,
    ):
        fail("commerce transactions: work-order movement history index is missing")

    cancellation = re.search(
        r"create\s+or\s+replace\s+function\s+private\.cancel_purchase_order[\s\S]*?\$\$;",
        transactions,
        re.I,
    )
    if not cancellation:
        fail("commerce transactions: cancellation RPC body missing")
    for pattern, message in (
        (r"security\s+definer", "cancellation must be a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "cancellation must pin an empty search_path"),
        (r"auth\.uid\(\)", "cancellation must derive identity from auth.uid()"),
        (r"v_owner_id\s+is\s+null", "cancellation must reject unauthenticated calls"),
        (r"for\s+update", "cancellation must lock the purchase order"),
        (r"v_status\s+not\s+in\s*\('draft'\s*,\s*'submitted'\)", "cancellation must reject received or terminal orders"),
        (r"if\s+exists\s*\([\s\S]*?from\s+public\.purchase_order_receipts", "cancellation must reject orders with receipt history"),
        (r"set\s+status\s*=\s*'cancelled'", "cancellation must persist the cancelled state"),
    ):
        if not re.search(pattern, cancellation.group(0), re.I | re.S):
            fail(message)

    overdue_refresh = re.search(
        r"create\s+or\s+replace\s+function\s+private\.refresh_overdue_workshop_invoices[\s\S]*?\$\$;",
        transactions,
        re.I,
    )
    if not overdue_refresh:
        fail("commerce transactions: overdue refresh RPC body missing")
    for pattern, message in (
        (r"security\s+definer", "overdue refresh must be a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "overdue refresh must pin an empty search_path"),
        (r"auth\.uid\(\)", "overdue refresh must derive identity from auth.uid()"),
        (r"v_owner_id\s+is\s+null", "overdue refresh must reject unauthenticated calls"),
        (r"owner_id\s*=\s*v_owner_id", "overdue refresh must only update the caller's invoices"),
        (r"due_at\s*<\s*now\(\)", "overdue refresh must compare due dates to current time"),
        (r"status\s+in\s*\('issued'\s*,\s*'partially_paid'\)", "overdue refresh must only transition open invoices"),
        (r"set\s+status\s*=\s*'overdue'", "overdue refresh must persist overdue status"),
    ):
        if not re.search(pattern, overdue_refresh.group(0), re.I | re.S):
            fail(message)

    if not re.search(
        r"revoke\s+all\s+on\s+function\s+private\.refresh_overdue_workshop_invoices\s*\(\s*\)\s+from\s+public\s*,\s*anon",
        transactions,
        re.I,
    ):
        fail("commerce transactions: overdue refresh private execution must be revoked from PUBLIC/anon")
    if not re.search(
        r"grant\s+execute\s+on\s+function\s+private\.refresh_overdue_workshop_invoices\s*\(\s*\)[\s\S]*?to\s+authenticated",
        transactions,
        re.I,
    ):
        fail("commerce transactions: authenticated private overdue refresh grant missing")
    overdue_wrapper = re.search(
        r"create\s+or\s+replace\s+function\s+public\.refresh_overdue_workshop_invoices[\s\S]*?\$\$;",
        transactions,
        re.I,
    )
    if not overdue_wrapper or not re.search(r"security\s+invoker", overdue_wrapper.group(0), re.I):
        fail("commerce transactions: public overdue refresh wrapper must be SECURITY INVOKER")
    if not re.search(
        r"revoke\s+all\s+on\s+function\s+public\.refresh_overdue_workshop_invoices\s*\(\s*\)\s+from\s+public\s*,\s*anon",
        transactions,
        re.I,
    ):
        fail("commerce transactions: overdue refresh public execution must be revoked from PUBLIC/anon")
    if not re.search(
        r"grant\s+execute\s+on\s+function\s+public\.refresh_overdue_workshop_invoices\s*\(\s*\)[\s\S]*?to\s+authenticated",
        transactions,
        re.I,
    ):
        fail("commerce transactions: authenticated public overdue refresh grant missing")

    invoice_void = re.search(
        r"create\s+or\s+replace\s+function\s+private\.void_workshop_invoice[\s\S]*?\$\$;",
        transactions,
        re.I,
    )
    if not invoice_void:
        fail("commerce transactions: invoice void RPC body missing")
    for pattern, message in (
        (r"security\s+definer", "invoice void must be a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "invoice void must pin an empty search_path"),
        (r"auth\.uid\(\)", "invoice void must derive identity from auth.uid()"),
        (r"v_owner_id\s+is\s+null", "invoice void must reject unauthenticated calls"),
        (r"for\s+update", "invoice void must lock the invoice against concurrent payments"),
        (r"v_status\s+not\s+in\s*\('issued'\s*,\s*'overdue'\)", "invoice void must reject paid, partial, draft and terminal invoices"),
        (r"if\s+exists\s*\([\s\S]*?from\s+public\.invoice_payments", "invoice void must reject invoices with payment history"),
        (r"set\s+status\s*=\s*'void'", "invoice void must persist the void state"),
    ):
        if not re.search(pattern, invoice_void.group(0), re.I | re.S):
            fail(message)

    # Verify the commerce RPCs enforce atomicity and caller ownership, not just their names.
    for routine in ("receive_purchase_order_line", "record_invoice_payment"):
        body_match = re.search(
            rf"create\s+or\s+replace\s+function\s+private\.{routine}[\s\S]*?\$\$;",
            transactions,
            re.I,
        )
        if not body_match:
            fail(f"commerce transactions: cannot isolate private body for {routine}")
        body = body_match.group(0)
        for pattern, message in (
            (r"security\s+definer", f"{routine} must be a private SECURITY DEFINER routine"),
            (r"set\s+search_path\s*=\s*''", f"{routine} must pin an empty search_path"),
            (r"auth\.uid\(\)", f"{routine} must derive identity from auth.uid()"),
            (r"v_owner_id\s+is\s+null", f"{routine} must reject unauthenticated calls"),
            (r"owner_id\s*=\s*v_owner_id", f"{routine} must scope row access to the caller"),
        ):
            require = re.search(pattern, body, re.I | re.S)
            if not require:
                fail(message)


    payment_rpc = re.search(
        r"create\s+or\s+replace\s+function\s+private\.record_invoice_payment[\s\S]*?\$\$;",
        transactions,
        re.I,
    )
    if not payment_rpc:
        fail("commerce transactions: invoice payment RPC body missing")
    for pattern, message in (
        (r"p_amount_minor\s+is\s+null\s+or\s+p_amount_minor\s*<=\s*0", "invoice payment must reject null/non-positive amounts"),
        (r"select\s+i\.total_minor\s*,\s*i\.status[\s\S]*?for\s+update", "invoice payment must lock the caller-owned invoice before reading its ledger"),
        (r"v_status\s+not\s+in\s*\('issued'\s*,\s*'overdue'\s*,\s*'partially_paid'\s*\)", "invoice payment must fail closed to explicitly payable statuses"),
        (r"sum\(p\.amount_minor\)", "invoice payment must aggregate the existing payment ledger"),
        (r"v_paid\s*\+\s*p_amount_minor::numeric\s*>\s*v_total::numeric", "invoice payment must prevent overpayment without bigint addition overflow"),
        (r"insert\s+into\s+public\.invoice_payments", "invoice payment must append a ledger row"),
        (r"set\s+status\s*=\s*case[\s\S]*?then\s+'paid'[\s\S]*?else\s+'partially_paid'", "invoice payment must atomically update paid/partially-paid status"),
    ):
        if not re.search(pattern, payment_rpc.group(0), re.I | re.S):
            fail(message)

    purchase_creation = re.search(
        r"create\s+or\s+replace\s+function\s+private\.create_purchase_order[\s\S]*?\$\$;",
        transactions,
        re.I,
    )
    if not purchase_creation:
        fail("commerce transactions: purchase-order creation RPC body missing")
    for pattern, message in (
        (r"security\s+definer", "purchase creation must be a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "purchase creation must pin an empty search_path"),
        (r"auth\.uid\(\)", "purchase creation must derive identity from auth.uid()"),
        (r"v_owner_id\s+is\s+null", "purchase creation must reject unauthenticated calls"),
        (r"owner_id\s*=\s*v_owner_id", "purchase creation must scope supplier and inventory to caller"),
        (r"jsonb_array_elements", "purchase creation must create every supplied line"),
        (r"v_part_id\s*=\s*any\(v_seen_part_ids\)", "purchase creation must reject duplicate inventory items server-side"),
        (r"v_order_total_minor\s*>\s*9223372036854775807", "purchase creation must bound aggregate monetary totals"),
    ):
        if not re.search(pattern, purchase_creation.group(0), re.I | re.S):
            fail(message)

    purchase_submission = re.search(
        r"create\s+or\s+replace\s+function\s+private\.submit_purchase_order[\s\S]*?\$\$;",
        transactions,
        re.I,
    )
    if not purchase_submission:
        fail("commerce transactions: purchase-order submission RPC body missing")
    for pattern, message in (
        (r"security\s+definer", "purchase submission must be a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "purchase submission must pin an empty search_path"),
        (r"auth\.uid\(\)", "purchase submission must derive identity from auth.uid()"),
        (r"owner_id\s*=\s*v_owner_id", "purchase submission must scope order access to caller"),
        (r"for\s+update", "purchase submission must lock the order"),
        (r"v_status\s*<>\s*'draft'", "purchase submission must only accept draft orders"),
        (r"purchase_order_lines", "purchase submission must reject orders without lines"),
    ):
        if not re.search(pattern, purchase_submission.group(0), re.I | re.S):
            fail(message)

    invoice_creation = re.search(
        r"create\s+or\s+replace\s+function\s+private\.create_workshop_invoice[\s\S]*?\$\$;",
        transactions,
        re.I,
    )
    if not invoice_creation:
        fail("commerce transactions: invoice creation RPC body missing")
    for pattern, message in (
        (r"security\s+definer", "invoice creation must be a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "invoice creation must pin an empty search_path"),
        (r"auth\.uid\(\)", "invoice creation must derive identity from auth.uid()"),
        (r"v_owner_id\s+is\s+null", "invoice creation must reject unauthenticated calls"),
        (r"customers[\s\S]*?owner_id\s*=\s*v_owner_id", "invoice creation must verify customer ownership"),
        (r"work_orders[\s\S]*?customer_id\s*=\s*p_customer_id", "invoice creation must scope work order to selected customer"),
        (r"insert\s+into\s+public\.workshop_invoices", "invoice creation must persist the invoice"),
        (r"p_subtotal_minor\s*\+\s*p_tax_minor", "invoice creation must derive total from subtotal and tax"),
    ):
        if not re.search(pattern, invoice_creation.group(0), re.I | re.S):
            fail(message)

    receiving = re.search(
        r"create\s+or\s+replace\s+function\s+private\.receive_purchase_order_line[\s\S]*?\$\$;",
        transactions,
        re.I,
    )
    if not receiving:
        fail("commerce transactions: receiving RPC body missing")
    for pattern, message in (
        (r"purchase_orders[\s\S]*?for\s+update", "receiving must lock the purchase order"),
        (r"purchase_order_lines[\s\S]*?for\s+update", "receiving must lock the purchase line"),
        (r"parts_inventory[\s\S]*?for\s+update", "receiving must lock the inventory row"),
        (r"p_quantity\s*>\s*v_ordered\s*-\s*v_received", "receiving must reject excess quantity without integer overflow"),
        (r"v_stock\s*>\s*2147483647\s*-\s*p_quantity", "receiving must prevent inventory integer overflow"),
        (r"update\s+public\.parts_inventory[\s\S]*?quantity\s*=\s*quantity\s*\+\s*p_quantity", "receiving must update stock"),
        (r"insert\s+into\s+public\.inventory_movements", "receiving must append an inventory movement"),
        (r"insert\s+into\s+public\.purchase_order_receipts", "receiving must append receipt history"),
        (r"update\s+public\.purchase_orders[\s\S]*?status\s*=", "receiving must derive purchase-order status"),
    ):
        if not re.search(pattern, receiving.group(0), re.I | re.S):
            fail(message)

    invoice_creation = re.search(
        r"create\s+or\s+replace\s+function\s+private\.create_workshop_invoice[\s\S]*?\$\$;",
        transactions,
        re.I,
    )
    if not invoice_creation:
        fail("commerce transactions: invoice creation RPC body missing")
    for pattern, message in (
        (r"security\s+definer", "invoice creation must be a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "invoice creation must pin an empty search_path"),
        (r"auth\.uid\(\)", "invoice creation must derive identity from auth.uid()"),
        (r"p_subtotal_minor\s*=\s*0\s+and\s+p_tax_minor\s*=\s*0", "invoice creation must reject a zero-value invoice"),
        (r"p_subtotal_minor\s*>\s*9000000000000000\s*-\s*p_tax_minor", "invoice creation must prevent bigint total overflow"),
    ):
        if not re.search(pattern, invoice_creation.group(0), re.I | re.S):
            fail(message)

    payment = re.search(
        r"create\s+or\s+replace\s+function\s+private\.record_invoice_payment[\s\S]*?\$\$;",
        transactions,
        re.I,
    )
    if not payment:
        fail("commerce transactions: payment RPC body missing")
    for pattern, message in (
        (r"workshop_invoices[\s\S]*?for\s+update", "payments must lock the invoice row"),
        (r"v_status\s+not\s+in\s*\('issued',\s*'overdue',\s*'partially_paid'\s*\)", "payments must fail closed to explicitly payable invoice statuses"),
        (r"sum\s*\(p\.amount_minor\)", "payments must total prior payments"),
        (r"length\(coalesce\(p_reference,\s*''\)\)\s*>\s*120", "payment reference must be length-bounded"),
        (r"v_paid\s+numeric", "payment aggregation must use a wide numeric accumulator"),
        (r"v_paid\s*\+\s*p_amount_minor::numeric\s*>\s*v_total::numeric", "payments must reject overpayment without bigint overflow"),
        (r"insert\s+into\s+public\.invoice_payments", "payments must append a payment record"),
        (r"update\s+public\.workshop_invoices[\s\S]*?status\s*=", "payments must derive invoice status"),
    ):
        if not re.search(pattern, payment.group(0), re.I | re.S):
            fail(message)

    issue_parts_start = transactions.lower().find(
        "create or replace function private.issue_part_to_work_order("
    )
    issue_parts_end = (
        transactions.find("$;", issue_parts_start)
        if issue_parts_start >= 0 else -1
    )
    if issue_parts_start < 0 or issue_parts_end < 0:
        fail("commerce transactions: issue-part-to-work-order RPC body missing")
    issue_parts_body = transactions[issue_parts_start:issue_parts_end + 3]
    for pattern, message in (
        (r"security\s+definer", "part issuing must be a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "part issuing must pin an empty search_path"),
        (r"auth\.uid\(\)", "part issuing must derive identity from auth.uid()"),
        (r"v_owner_id\s+is\s+null", "part issuing must reject unauthenticated calls"),
        (r"work_orders[\s\S]*?owner_id\s*=\s*v_owner_id[\s\S]*?for\s+update", "part issuing must lock an owned work order"),
        (r"parts_inventory[\s\S]*?owner_id\s*=\s*v_owner_id[\s\S]*?for\s+update", "part issuing must lock owned stock"),
        (r"v_order_status\s+in\s*\('delivered',\s*'cancelled'\)", "part issuing must reject closed work orders"),
        (r"v_current_quantity\s*<\s*p_quantity", "part issuing must reject insufficient stock"),
        (r"update\s+public\.parts_inventory[\s\S]*?quantity\s*=\s*quantity\s*-\s*p_quantity", "part issuing must decrement inventory atomically"),
        (r"insert\s+into\s+public\.inventory_movements", "part issuing must append an inventory movement"),
        (r"work_order_id", "part issuing must link the movement to its work order"),
    ):
        if not re.search(pattern, issue_parts_body, re.I | re.S):
            fail(message)
    if not re.search(
        r"revoke\s+all\s+on\s+function\s+private\.issue_part_to_work_order\s*\(\s*uuid\s*,\s*uuid\s*,\s*integer\s*,\s*text\s*\)\s+from\s+public\s*,\s*anon",
        transactions,
        re.I,
    ):
        fail("commerce transactions: PUBLIC/anon execution not revoked for part issuing")
    if not re.search(
        r"grant\s+execute\s+on\s+function\s+private\.issue_part_to_work_order\s*\(\s*uuid\s*,\s*uuid\s*,\s*integer\s*,\s*text\s*\)[\s\S]*?to\s+authenticated",
        transactions,
        re.I,
    ):
        fail("commerce transactions: authenticated EXECUTE grant missing for part issuing")

    financial_summary = re.search(
        r"create\s+or\s+replace\s+function\s+private\.get_workshop_financial_summary[\s\S]*?\$\$;",
        transactions,
        re.I,
    )
    if not financial_summary:
        fail("commerce transactions: financial summary RPC body missing")
    for pattern, message in (
        (r"security\s+definer", "financial summary must be a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "financial summary must pin an empty search_path"),
        (r"auth\.uid\(\)", "financial summary must derive identity from auth.uid()"),
        (r"v_owner_id\s+is\s+null", "financial summary must reject unauthenticated calls"),
        (r"p_from\s+>=\s*p_to", "financial summary must reject invalid date ranges"),
        (r"400\s+days", "financial summary must bound report range"),
        (r"workshop_invoices[\s\S]*?owner_id\s*=\s*v_owner_id", "invoice totals must be scoped to caller"),
        (r"invoice_payments[\s\S]*?owner_id\s*=\s*v_owner_id", "payment totals must be scoped to caller"),
        (r"workshop_expenses[\s\S]*?owner_id\s*=\s*v_owner_id", "expense totals must be scoped to caller"),
        (r"status\s*<>\s*'void'", "void invoices must be excluded from billed totals"),
        (r"v_invoiced\s+numeric", "financial summary aggregates must use numeric accumulators"),
        (r"greatest\(v_invoiced,\s*v_received,\s*v_outstanding,\s*v_expenses\)[\s\S]*?9223372036854775807::numeric", "financial summary must bound aggregate totals before returning"),
    ):
        if not re.search(pattern, financial_summary.group(0), re.I | re.S):
            fail(message)
    if not re.search(
        r"create\s+or\s+replace\s+function\s+public\.get_workshop_financial_summary[\s\S]*?security\s+invoker",
        transactions,
        re.I | re.S,
    ):
        fail("commerce transactions: financial summary public invoker wrapper missing")

    branch_create = re.search(
        r"create\s+or\s+replace\s+function\s+private\.create_organization_branch[\s\S]*?\$\$;",
        organizations, re.I,
    )
    if not branch_create:
        fail("organizations: private branch creation RPC missing")
    for pattern, message in (
        (r"security\s+definer", "branch creation must be a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "branch creation must pin an empty search_path"),
        (r"auth\.uid\(\)", "branch creation must derive actor from auth.uid()"),
        (r"v_role\s+not\s+in\s*\('owner',\s*'admin'\)", "branch creation must restrict actors to owner/admin"),
        (r"insert\s+into\s+public\.branches", "branch creation must insert only after server authorization"),
    ):
        if not re.search(pattern, branch_create.group(0), re.I | re.S):
            fail(message)
    if re.search(r"grant\s+select\s*,\s*insert\s+on\s+public\.branches\s+to\s+authenticated", organizations, re.I):
        fail("organizations: authenticated clients must not receive direct branch INSERT")
    if re.search(r"create\s+policy\s+branches_insert_owner_admin", organizations, re.I):
        fail("organizations: direct branch INSERT policy must be removed")

    branch_assignment = re.search(
        r"create\s+or\s+replace\s+function\s+private\.set_organization_member_branches[\s\S]*?\$\$;",
        organizations, re.I,
    )
    if not branch_assignment:
        fail("organizations: audited branch assignment RPC missing")
    for pattern, message in (
        (r"security\s+definer", "branch assignment must be a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "branch assignment must pin an empty search_path"),
        (r"auth\.uid\(\)", "branch assignment must derive actor from auth.uid()"),
        (r"v_actor_role\s+not\s+in\s*\('owner',\s*'admin'\)", "branch assignment must restrict actors to owner/admin"),
        (r"p_member_user_id\s*=\s*v_actor", "branch assignment must prevent self-scope changes"),
        (r"v_member_role\s*=\s*'owner'", "branch assignment must protect the owner"),
        (r"v_actor_role\s*=\s*'admin'\s+and\s+v_member_role\s*=\s*'admin'", "admins must not change peer admin branch scope"),
        (r"b\.organization_id\s*=\s*p_organization_id", "branch assignment must reject branches from other organizations"),
        (r"for\s+update", "branch assignment must lock membership and current assignments"),
        (r"delete\s+from\s+public\.branch_members", "branch assignment must remove revoked branch grants"),
        (r"insert\s+into\s+public\.branch_member_events", "branch assignment must append audit events"),
        (r"'granted'", "branch assignment must audit grants"),
        (r"'revoked'", "branch assignment must audit revocations"),
    ):
        if not re.search(pattern, branch_assignment.group(0), re.I | re.S):
            fail(message)
    if not re.search(
        r"revoke\s+all\s+on\s+function\s+private\.set_organization_member_branches\s*\(\s*uuid\s*,\s*uuid\s*,\s*uuid\[\]\s*\)\s+from\s+public\s*,\s*anon",
        organizations, re.I,
    ):
        fail("organizations: PUBLIC/anon branch assignment execution must be revoked")
    if not re.search(
        r"create\s+or\s+replace\s+function\s+public\.set_organization_member_branches[\s\S]*?security\s+invoker",
        organizations, re.I | re.S,
    ):
        fail("organizations: public invoker wrapper missing for branch assignment")

    org_access = drafts["organization_access"]
    for function_name, required_patterns in {
        "is_active_org_member": (
            r"security\s+definer", r"set\s+search_path\s*=\s*''",
            r"auth\.uid\(\)", r"membership_status\s*=\s*'active'",
        ),
        "can_access_org_branch": (
            r"security\s+definer", r"set\s+search_path\s*=\s*''",
            r"auth\.uid\(\)", r"membership_status\s*=\s*'active'",
            r"branch_members", r"role\s+in\s*\('owner',\s*'admin'\)",
        ),
        "can_manage_org_branch": (
            r"security\s+definer", r"set\s+search_path\s*=\s*''",
            r"auth\.uid\(\)", r"role\s+in\s*\('owner',\s*'admin'\)",
            r"role\s*=\s*'manager'", r"branch_members",
        ),
    }.items():
        function = re.search(
            rf"create\s+or\s+replace\s+function\s+private\.{function_name}\b[\s\S]*?\$\$;",
            org_access, re.I,
        )
        if not function:
            fail(f"organization access draft: {function_name} body missing")
        for pattern in required_patterns:
            if not re.search(pattern, function.group(0), re.I | re.S):
                fail(f"organization access draft: {function_name} missing {pattern}")
    if not re.search(r"revoke\s+all\s+on\s+function\s+private\.can_access_org_branch", org_access, re.I):
        fail("organization access draft: public execution must be revoked")
    if not re.search(r"grant\s+execute\s+on\s+function\s+private\.can_access_org_branch[\s\S]*?to\s+authenticated", org_access, re.I):
        fail("organization access draft: authenticated execute grant missing")
    if not re.search(r"permissive\s+policies\s+are\s+OR-ed", org_access, re.I):
        fail("organization access draft: legacy permissive policy warning missing")

    # Every private authorization helper must have an explicit, narrow EXECUTE grant.
    function_signatures = {
        "is_active_org_member": ("uuid",),
        "can_access_org_branch": ("uuid, uuid, text[]",),
        "can_manage_org_branch": ("uuid, uuid",),
    }
    for function_name, (signature,) in function_signatures.items():
        if not re.search(
            rf"revoke\s+all\s+on\s+function\s+private\.{function_name}\s*\(\s*{re.escape(signature)}\s*\)\s+from\s+public\s*,\s*anon",
            org_access, re.I,
        ):
            fail(f"organization access draft: PUBLIC/anon execution not revoked for {function_name}")
        if not re.search(
            rf"grant\s+execute\s+on\s+function\s+private\.{function_name}\s*\(\s*{re.escape(signature)}\s*\)[\s\S]*?to\s+authenticated",
            org_access, re.I,
        ):
            fail(f"organization access draft: authenticated EXECUTE grant missing for {function_name}")

    branch_access = re.search(
        r"create\s+or\s+replace\s+function\s+private\.can_access_org_branch[\s\S]*?\$\$;",
        org_access, re.I,
    )
    branch_management = re.search(
        r"create\s+or\s+replace\s+function\s+private\.can_manage_org_branch[\s\S]*?\$\$;",
        org_access, re.I,
    )
    if not branch_access or not re.search(r"p_branch_id\s+is\s+null", branch_access.group(0), re.I):
        fail("organization access draft: organization-wide rows must explicitly handle NULL branch")
    if not branch_access or not re.search(r"bm\.organization_id\s*=\s*m\.organization_id", branch_access.group(0), re.I):
        fail("organization access draft: branch membership must match the active organization")
    if not branch_management or not re.search(r"p_branch_id\s+is\s+not\s+null", branch_management.group(0), re.I):
        fail("organization access draft: manager must not manage an unspecified organization-wide branch")
    if not branch_management or not re.search(r"bm\.branch_id\s*=\s*p_branch_id", branch_management.group(0), re.I):
        fail("organization access draft: manager authority must be limited to the assigned branch")
    if not re.search(r"not\s+a\s+migration", org_access, re.I):
        fail("organization access draft: rollout warning must state that this file is not a migration")


    backfill = drafts["organization_backfill"]
    for table in (
        "customers", "work_orders", "work_order_status_history",
        "parts_inventory", "customer_devices", "inventory_movements",
        "workshop_suppliers", "purchase_orders", "purchase_order_lines",
        "purchase_order_receipts", "workshop_invoices", "invoice_payments",
        "workshop_expenses",
    ):
        if not re.search(rf"\b{table}\b", backfill, re.I):
            fail(f"organization backfill draft: missing legacy table {table}")
    for pattern, message in (
        (r"begin\s*;", "backfill must be transactional"),
        (r"t\.organization_id\s+is\s+null\s+and\s+t\.branch_id\s+is\s+null", "fully unscoped legacy rows must map to the dedicated personal workspace"),
        (r"t\.organization_id\s*=\s*b\.organization_id[\s\S]*?b\.is_default[\s\S]*?t\.branch_id\s+is\s+null", "partially scoped rows must keep their existing organization and use its default branch"),
        (r"t\.branch_id\s*=\s*b\.id[\s\S]*?t\.organization_id\s+is\s+null", "branch-only rows must derive organization from that exact branch"),
        (r"create\s+table\s+if\s+not\s+exists\s+private\.legacy_owner_workspaces", "legacy owner mapping must have a dedicated private mapping table"),
        (r"owner_id\s+uuid\s+primary\s+key", "legacy owner mapping must be one-to-one per owner"),
        (r"default_branch_id\s+uuid\s+not\s+null\s+unique", "legacy owner mapping must pin its own default branch"),
        (r"m\.default_branch_id\s+as\s+branch_id", "legacy records must map through the explicit personal workspace mapping"),
        (r"not\s+reuse\s+organizations\.created_by", "legacy data must not be moved into an existing shared organization"),
        (r"create\s+index\s+if\s+not\s+exists", "scope indexes must be repeat-safe"),
        (r"insert\s+into\s+public\.branches[\s\S]*?is_default[\s\S]*?true", "legacy personal workspace must create a default branch"),
        (r"commit\s*;", "backfill must commit as one transaction"),
        (r"insert\s+into\s+public\.organizations\s*\(name,\s*created_by\)[\s\S]*?v_owner", "personal organization must be linked to the data owner"),
        (r"insert\s+into\s+public\.organization_members[\s\S]*?'owner',\s*'active'", "personal workspace must create an active owner membership"),
        (r"branches[\s\S]*?is_default", "default branch must be provisioned"),
        (r"add\s+column\s+if\s+not\s+exists\s+organization_id", "organization_id addition must be repeat-safe"),
        (r"add\s+column\s+if\s+not\s+exists\s+branch_id", "branch_id addition must be repeat-safe"),
        (r"Organization backfill incomplete", "backfill must fail closed on unmapped or inconsistent rows"),
        (r"not\s+exists\s*\(select\s+1\s+from\s+public\.branches\s+b[\s\S]*?b\.id\s*=\s*t\.branch_id[\s\S]*?b\.organization_id\s*=\s*t\.organization_id\)", "backfill must reject branch/organization mismatches"),
        (r"not setting NOT NULL or replacing policies", "backfill must not prematurely replace RLS policies"),
    ):
        if not re.search(pattern, backfill, re.I | re.S):
            fail(f"organization backfill draft: {message}")


    entitlement = re.search(
        r"create\s+or\s+replace\s+function\s+private\.has_active_specialty_entitlement[\s\S]*?\$\$;",
        organizations,
        re.I,
    )
    if not entitlement:
        fail("organizations: server-side specialty entitlement helper missing")
    for pattern, message in (
        (r"security\s+definer", "specialty entitlement helper must be private SECURITY DEFINER"),
        (r"set\s+search_path\s*=\s*''", "specialty entitlement helper must pin an empty search_path"),
        (r"auth\.uid\(\)", "specialty entitlement helper must derive the caller from auth.uid()"),
        (r"membership_status\s*=\s*'active'", "specialty entitlement helper must reject inactive memberships"),
        (r"status\s+in\s*\('trialing',\s*'active'\)", "specialty entitlement helper must allow only trialing or active subscriptions"),
        (r"grace_ends_at\s*>\s*now\(\)", "specialty entitlement helper must bound grace periods"),
        (r"s\.specialty_id\s*=\s*p_specialty_id", "specialty entitlement helper must match the requested specialty"),
        (r"s\.organization_id\s*=\s*m\.organization_id", "specialty entitlement helper must scope subscription to the member organization"),
        (r"s\.subscriber_user_id\s*=\s*m\.user_id", "specialty entitlement helper must scope subscription to the authenticated member"),
        (r"s\.starts_at\s+is\s+null\s+or\s+s\.starts_at\s*<=\s*now\(\)", "specialty entitlement helper must enforce subscription start date"),
        (r"s\.ends_at\s+is\s+null\s+or\s+s\.ends_at\s*>\s*now\(\)", "specialty entitlement helper must enforce subscription expiry"),
    ):
        if not re.search(pattern, entitlement.group(0), re.I | re.S):
            fail(message)
    if not re.search(
        r"create\s+or\s+replace\s+function\s+public\.has_active_specialty_entitlement[\s\S]*?security\s+invoker",
        organizations,
        re.I | re.S,
    ):
        fail("organizations: public invoker wrapper missing for specialty entitlement check")
    if not re.search(
        r"revoke\s+all\s+on\s+function\s+private\.has_active_specialty_entitlement\s*\(\s*uuid\s*,\s*text\s*\)\s+from\s+public\s*,\s*anon",
        organizations,
        re.I,
    ):
        fail("organizations: PUBLIC/anon execution not revoked for specialty entitlement helper")
    if not re.search(
        r"grant\s+execute\s+on\s+function\s+private\.has_active_specialty_entitlement\s*\(\s*uuid\s*,\s*text\s*\)[\s\S]*?to\s+authenticated",
        organizations,
        re.I,
    ):
        fail("organizations: authenticated EXECUTE grant missing for specialty entitlement helper")

    # Subscription entitlement rows are server-managed; clients may read only.
    if not re.search(
        r"grant\s+select\s+on\s+public\.specialty_subscriptions\s+to\s+authenticated",
        organizations, re.I,
    ):
        fail("organizations: authenticated read grant missing for specialty subscriptions")
    if re.search(
        r"grant\s+(?:insert|update|delete|all\s+privileges)[^;]*on\s+public\.specialty_subscriptions",
        organizations, re.I | re.S,
    ):
        fail("organizations: clients must not receive direct specialty subscription write grants")
    if re.search(
        r"create\s+policy\s+\w+\s+on\s+public\.specialty_subscriptions\s+for\s+(?:insert|update|delete|all)\b",
        organizations, re.I,
    ):
        fail("organizations: direct specialty subscription write policies are forbidden")


    # Keep exactly one authoritative entitlement implementation and wrapper.
    for schema_name in ("private", "public"):
        count = len(re.findall(
            rf"create\s+or\s+replace\s+function\s+{schema_name}\.has_active_specialty_entitlement\s*\(",
            organizations, re.I,
        ))
        if count != 1:
            fail(f"organizations: expected one {schema_name} specialty entitlement function, found {count}")

    # Specialty preferences are self-service defaults, never subscription entitlements.
    preferences_table = re.search(
        r"create\s+table\s+if\s+not\s+exists\s+public\.specialty_preferences[\s\S]*?;",
        organizations, re.I,
    )
    if not preferences_table:
        fail("organizations: specialty preference table missing")
    for pattern, message in (
        (r"primary\s+key\s*\(\s*organization_id\s*,\s*user_id\s*,\s*specialty_id\s*\)", "specialty preferences must be unique per member, organization and specialty"),
        (r"references\s+public\.organization_members\s*\(\s*organization_id\s*,\s*user_id\s*\)", "specialty preferences must reference an organization member"),
        (r"alter\s+table\s+public\.specialty_preferences\s+enable\s+row\s+level\s+security", "specialty preferences must enable RLS"),
    ):
        if not re.search(pattern, organizations, re.I | re.S):
            fail(message)
    for function_name, signature in (
        ("get_my_specialty_preferences", r"uuid"),
        ("set_my_specialty_preferences", r"uuid\s*,\s*text\[\]"),
    ):
        function = re.search(
            rf"create\s+or\s+replace\s+function\s+private\.{function_name}\s*\([\s\S]*?\$\$;|"
            rf"create\s+or\s+replace\s+function\s+private\.{function_name}\s*\([\s\S]*?end;'",
            organizations, re.I,
        )
        if not function:
            fail(f"organizations: private {function_name} RPC missing")
        for pattern, message in (
            (r"security\s+definer", "specialty preference RPCs must be private SECURITY DEFINER"),
            (r"set\s+search_path\s*=\s*''", "specialty preference RPCs must pin an empty search_path"),
            (r"auth\.uid\(\)", "specialty preference RPCs must derive the caller from auth.uid()"),
            (r"membership_status\s*=\s*''active''", "specialty preference RPCs must require active membership"),
        ):
            if not re.search(pattern, function.group(0), re.I | re.S):
                fail(f"{function_name}: {message}")
    for function_name, signature in (
        ("get_my_specialty_preferences", r"uuid"),
        ("set_my_specialty_preferences", r"uuid\s*,\s*text\[\]"),
    ):
        if not re.search(
            rf"create\s+or\s+replace\s+function\s+public\.{function_name}[\s\S]*?security\s+invoker",
            organizations, re.I,
        ):
            fail(f"organizations: public SECURITY INVOKER wrapper missing for {function_name}")
        if not re.search(
            rf"revoke\s+all\s+on\s+function\s+private\.{function_name}\s*\(\s*{signature}\s*\)\s+from\s+public\s*,\s*anon",
            organizations, re.I,
        ):
            fail(f"organizations: PUBLIC/anon execution not revoked for {function_name}")
        if not re.search(
            rf"grant\s+execute\s+on\s+function\s+private\.{function_name}[\s\S]*?to\s+authenticated",
            organizations, re.I,
        ):
            fail(f"organizations: authenticated EXECUTE grant missing for {function_name}")
    if re.search(
        r"grant\s+(?:select|insert|update|delete|all\s+privileges)[^;]*on\s+public\.specialty_preferences",
        organizations, re.I | re.S,
    ):
        fail("organizations: specialty preferences must not expose direct table grants")

    expense_rpc = re.search(
        r"create\s+or\s+replace\s+function\s+private\.create_workshop_expense[\s\S]*?\$\$;",
        transactions, re.I,
    )
    if not expense_rpc:
        fail("commerce transactions: private expense creation RPC missing")
    for pattern, message in (
        (r"security\s+definer", "expense creation must use a private SECURITY DEFINER routine"),
        (r"set\s+search_path\s*=\s*''", "expense creation must pin an empty search_path"),
        (r"auth\.uid\(\)", "expense creation must derive owner from auth.uid()"),
        (r"v_owner_id\s+is\s+null", "expense creation must reject unauthenticated callers"),
        (r"p_amount_minor\s+is\s+null\s+or\s+p_amount_minor\s*<=\s*0", "expense creation must reject non-positive amounts"),
        (r"workshop_suppliers[\s\S]*?owner_id\s*=\s*v_owner_id", "expense supplier must belong to the caller"),
        (r"insert\s+into\s+public\.workshop_expenses", "expense RPC must persist the validated expense"),
    ):
        if not re.search(pattern, expense_rpc.group(0), re.I | re.S):
            fail(message)
    if not re.search(
        r"revoke\s+all\s+on\s+function\s+private\.create_workshop_expense\s*\(\s*text\s*,\s*text\s*,\s*bigint\s*,\s*uuid\s*,\s*text\s*,\s*timestamptz\s*\)\s+from\s+public\s*,\s*anon",
        transactions, re.I,
    ):
        fail("commerce transactions: PUBLIC/anon execution not revoked for expense creation")
    if not re.search(
        r"grant\s+execute\s+on\s+function\s+private\.create_workshop_expense[\s\S]*?to\s+authenticated",
        transactions, re.I,
    ):
        fail("commerce transactions: authenticated EXECUTE grant missing for expense creation")
    if not re.search(
        r"create\s+or\s+replace\s+function\s+public\.create_workshop_expense[\s\S]*?security\s+invoker",
        transactions, re.I,
    ):
        fail("commerce transactions: public invoker wrapper missing for expense creation")
    if re.search(
        r"grant\s+insert[^;]*on\s+public\.workshop_expenses",
        drafts["commerce"], re.I | re.S,
    ) or re.search(
        r"create\s+policy\s+\w+\s+on\s+public\.workshop_expenses\s+for\s+(?:insert|all)\b",
        drafts["commerce"], re.I,
    ):
        fail("commerce schema: direct client expense inserts must be disabled")
    if not re.search(
        r"rpc\('create_workshop_expense'",
        (ROOT / "apps/mobile/lib/features/commerce/commerce_repository.dart").read_text(encoding="utf-8"),
        re.I,
    ):
        fail("commerce client: expense creation must use the trusted RPC")
    
    # Audit every declared routine, not only the handful of RPCs covered by
    # feature-specific assertions above. Private SECURITY DEFINER routines are
    # privileged entry points and must always pin search_path, derive identity
    # from auth.uid(), and have explicit least-privilege EXECUTE grants.
    function_start = re.compile(
        r"^\s*create\s+(?:or\s+replace\s+)?function\s+"
        r"((?:private|public)\.[a-z_][a-z0-9_]*)\s*\(",
        re.I | re.M,
    )
    for name, sql in drafts.items():
        starts = list(function_start.finditer(sql))
        for index, match in enumerate(starts):
            function_name = match.group(1).lower()
            end = starts[index + 1].start() if index + 1 < len(starts) else len(sql)
            function_segment = sql[match.start():end]
            function_header = re.split(
                r"\bas\b", function_segment, maxsplit=1, flags=re.I
            )[0]
            is_security_definer = re.search(
                r"security\s+definer", function_header, re.I
            )
            if function_name.startswith("public.") and is_security_definer:
                fail(f"{name}: public routine {function_name} must not be SECURITY DEFINER")
            if not function_name.startswith("private.") or not is_security_definer:
                continue
            checks = (
                (r"set\s+search_path\s*=\s*''", "must pin an empty search_path"),
                (r"auth\.uid\s*\(", "must derive the caller from auth.uid()"),
                (
                    rf"revoke\s+all\s+on\s+function\s+{re.escape(function_name)}\s*\([\s\S]*?\)\s+from\s+public\s*,\s*anon\s*;",
                    "must revoke default PUBLIC/anon execution",
                ),
                (
                    rf"grant\s+execute\s+on\s+function\s+{re.escape(function_name)}\s*\([\s\S]*?\)\s+to\s+authenticated\s*;",
                    "must grant EXECUTE only to authenticated",
                ),
            )
            for pattern, message in checks:
                if not re.search(pattern, function_segment, re.I | re.S):
                    fail(f"{name}: private SECURITY DEFINER {function_name} {message}")

    print("PASS: SQL draft guardrails verified, including atomic commerce RPC invariants (static checks only; not a PostgreSQL, concurrency, or live RLS test).")

if __name__ == "__main__":
    main()
