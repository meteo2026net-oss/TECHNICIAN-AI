-- DESIGN DRAFT ONLY — APPLY AFTER COMMERCE_SCHEMA_DRAFT.sql AND
-- COMMERCE_TRANSACTIONS_RPC_DRAFT.sql HAVE BEEN REVIEWED AND TESTED.
-- Prevent direct client writes to transactional/accounting records.
-- All state-changing operations must pass through the atomic private RPCs.
--
-- This is a privilege-hardening layer, not a deployable migration.

revoke insert, update, delete on public.purchase_orders from authenticated;
revoke insert, update, delete on public.purchase_order_lines from authenticated;
revoke insert, update, delete on public.workshop_invoices from authenticated;
revoke insert, update, delete on public.invoice_payments from authenticated;

-- Column-level INSERT grants from the base design must also be revoked explicitly.
revoke insert (owner_id, supplier_id, reference, notes)
  on public.purchase_orders from authenticated;
revoke insert (
  owner_id, purchase_order_id, part_id, description, quantity, unit_cost_minor
) on public.purchase_order_lines from authenticated;
revoke insert (
  owner_id, customer_id, work_order_id, subtotal_minor, tax_minor, total_minor, due_at
) on public.workshop_invoices from authenticated;
revoke insert (owner_id, invoice_id, amount_minor, method, reference)
  on public.invoice_payments from authenticated;

-- Read access remains governed by table grants and owner RLS policies.
grant select on public.purchase_orders to authenticated;
grant select on public.purchase_order_lines to authenticated;
grant select on public.workshop_invoices to authenticated;
grant select on public.invoice_payments to authenticated;

-- The only supported write entry points for these records are invoker wrappers.
grant execute on function public.create_purchase_order(uuid, text, text, jsonb)
  to authenticated;
grant execute on function public.submit_purchase_order(uuid)
  to authenticated;
grant execute on function public.cancel_purchase_order(uuid)
  to authenticated;
grant execute on function public.void_workshop_invoice(uuid)
  to authenticated;
grant execute on function public.refresh_overdue_workshop_invoices()
  to authenticated;
grant execute on function public.receive_purchase_order_line(uuid, integer)
  to authenticated;
grant execute on function public.create_workshop_invoice(uuid, uuid, bigint, bigint, timestamptz)
  to authenticated;
grant execute on function public.record_invoice_payment(uuid, bigint, text, text)
  to authenticated;
