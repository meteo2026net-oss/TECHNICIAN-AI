#!/usr/bin/env python3
"""Static guardrails for SQL design drafts; this is not a PostgreSQL test."""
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
}
EXPECTED_TABLES = {
    "workshop": (
        "customers", "work_orders", "work_order_status_history",
        "parts_inventory", "customer_devices", "inventory_movements",
    ),
    "organizations": (
        "organizations", "organization_members", "branches",
        "branch_members", "specialty_subscriptions",
    ),
    "commerce": (
        "workshop_suppliers", "purchase_orders", "purchase_order_lines",
        "workshop_invoices", "invoice_payments", "workshop_expenses",
    ),
    "commerce_transactions": (),
}

def fail(message: str) -> None:
    print(f"FAIL: {message}")
    sys.exit(1)

def read(name: str) -> str:
    path = FILES[name]
    if not path.is_file():
        fail(f"missing SQL draft: {path.relative_to(ROOT)}")
    return path.read_text(encoding="utf-8")

def main() -> None:
    drafts = {name: read(name) for name in FILES}
    for name, sql in drafts.items():
        if "DESIGN DRAFT ONLY" not in sql and "DESIGN DRAFT" not in sql:
            fail(f"{name} SQL must remain clearly marked as a draft")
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
    if not re.search(
        r"grant\s+insert\s*\([^)]*\)\s+on\s+public\.workshop_expenses\s+to\s+authenticated",
        commerce,
        re.I | re.S,
    ):
        fail("workshop_expenses must use a restricted INSERT column grant")

    # Privileged routines belong only in private; public entry points are invoker wrappers.
    for name in ("workshop", "organizations"):
        sql = drafts[name]
        public_functions = re.finditer(
            r"create\s+or\s+replace\s+function\s+public\.[\s\S]*?as\s+\$\$",
            sql,
            re.I,
        )
        for function in public_functions:
            if re.search(r"security\s+definer", function.group(0), re.I):
                fail(f"{name}: SECURITY DEFINER must not be exposed in public")
        if "create schema if not exists private" not in sql.lower():
            fail(f"{name}: private schema declaration missing")

    transactions = drafts["commerce_transactions"]
    if "DESIGN DRAFT ONLY" not in transactions:
        fail("commerce transaction routines must remain clearly marked as a draft")
    if not re.search(r"alter\s+table\s+public\.purchase_order_receipts\s+enable\s+row\s+level\s+security", transactions, re.I):
        fail("commerce transactions: receipt ledger RLS is not enabled")
    if not re.search(r"create\s+policy\s+[\w\"]+\s+on\s+public\.purchase_order_receipts\b", transactions, re.I):
        fail("commerce transactions: receipt ledger owner policy is missing")
    for routine in ("receive_purchase_order_line", "record_invoice_payment"):
        if not re.search(r"create\s+or\s+replace\s+function\s+private\." + routine, transactions, re.I):
            fail(f"commerce transactions: private implementation missing for {routine}")
        public_wrapper = re.search(r"create\s+or\s+replace\s+function\s+public\." + routine + r"[\s\S]*?as\s+\$\$", transactions, re.I)
        if not public_wrapper or not re.search(r"security\s+invoker", public_wrapper.group(0), re.I):
            fail(f"commerce transactions: public invoker wrapper missing for {routine}")
    if re.search(r"grant\s+insert\s*\([^)]*\)\s+on\s+public\.purchase_order_receipts", transactions, re.I | re.S):
        fail("commerce transactions: clients must not insert receipt ledger rows directly")

    print("PASS: SQL draft guardrails verified (static checks only; not a database/RLS execution test).")

if __name__ == "__main__":
    main()
