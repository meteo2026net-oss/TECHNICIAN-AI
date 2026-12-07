-- DESIGN DRAFT ONLY — NOT A MIGRATION; APPLY AFTER ORGANIZATION BACKFILL.
-- Decouple row creator (owner_id) from parent-child identity. In a shared
-- organization, a technician must be able to create a work order for a
-- customer entered by another member, while still requiring exact org+branch
-- agreement. owner_id remains the creator/legacy attribution, not the join key.
--
-- This draft intentionally does not change RPC implementations. RPCs that
-- still require parent.owner_id = auth.uid() remain owner-only until updated.

begin;

alter table public.customers drop constraint if exists customers_owner_id_fkey;
alter table public.customers add constraint customers_owner_id_fkey foreign key (owner_id) references auth.users(id) on delete restrict not valid;
alter table public.customers validate constraint customers_owner_id_fkey;

alter table public.work_orders drop constraint if exists work_orders_owner_id_fkey;
alter table public.work_orders add constraint work_orders_owner_id_fkey foreign key (owner_id) references auth.users(id) on delete restrict not valid;
alter table public.work_orders validate constraint work_orders_owner_id_fkey;

alter table public.work_order_status_history drop constraint if exists work_order_status_history_owner_id_fkey;
alter table public.work_order_status_history add constraint work_order_status_history_owner_id_fkey foreign key (owner_id) references auth.users(id) on delete restrict not valid;
alter table public.work_order_status_history validate constraint work_order_status_history_owner_id_fkey;

alter table public.parts_inventory drop constraint if exists parts_inventory_owner_id_fkey;
alter table public.parts_inventory add constraint parts_inventory_owner_id_fkey foreign key (owner_id) references auth.users(id) on delete restrict not valid;
alter table public.parts_inventory validate constraint parts_inventory_owner_id_fkey;

alter table public.customer_devices drop constraint if exists customer_devices_owner_id_fkey;
alter table public.customer_devices add constraint customer_devices_owner_id_fkey foreign key (owner_id) references auth.users(id) on delete restrict not valid;
alter table public.customer_devices validate constraint customer_devices_owner_id_fkey;

alter table public.inventory_movements drop constraint if exists inventory_movements_owner_id_fkey;
alter table public.inventory_movements add constraint inventory_movements_owner_id_fkey foreign key (owner_id) references auth.users(id) on delete restrict not valid;
alter table public.inventory_movements validate constraint inventory_movements_owner_id_fkey;

alter table public.workshop_suppliers drop constraint if exists workshop_suppliers_owner_id_fkey;
alter table public.workshop_suppliers add constraint workshop_suppliers_owner_id_fkey foreign key (owner_id) references auth.users(id) on delete restrict not valid;
alter table public.workshop_suppliers validate constraint workshop_suppliers_owner_id_fkey;

alter table public.purchase_orders drop constraint if exists purchase_orders_owner_id_fkey;
alter table public.purchase_orders add constraint purchase_orders_owner_id_fkey foreign key (owner_id) references auth.users(id) on delete restrict not valid;
alter table public.purchase_orders validate constraint purchase_orders_owner_id_fkey;

alter table public.purchase_order_lines drop constraint if exists purchase_order_lines_owner_id_fkey;
alter table public.purchase_order_lines add constraint purchase_order_lines_owner_id_fkey foreign key (owner_id) references auth.users(id) on delete restrict not valid;
alter table public.purchase_order_lines validate constraint purchase_order_lines_owner_id_fkey;

alter table public.purchase_order_receipts drop constraint if exists purchase_order_receipts_owner_id_fkey;
alter table public.purchase_order_receipts add constraint purchase_order_receipts_owner_id_fkey foreign key (owner_id) references auth.users(id) on delete restrict not valid;
alter table public.purchase_order_receipts validate constraint purchase_order_receipts_owner_id_fkey;

alter table public.workshop_invoices drop constraint if exists workshop_invoices_owner_id_fkey;
alter table public.workshop_invoices add constraint workshop_invoices_owner_id_fkey foreign key (owner_id) references auth.users(id) on delete restrict not valid;
alter table public.workshop_invoices validate constraint workshop_invoices_owner_id_fkey;

alter table public.invoice_payments drop constraint if exists invoice_payments_owner_id_fkey;
alter table public.invoice_payments add constraint invoice_payments_owner_id_fkey foreign key (owner_id) references auth.users(id) on delete restrict not valid;
alter table public.invoice_payments validate constraint invoice_payments_owner_id_fkey;

alter table public.workshop_expenses drop constraint if exists workshop_expenses_owner_id_fkey;
alter table public.workshop_expenses add constraint workshop_expenses_owner_id_fkey foreign key (owner_id) references auth.users(id) on delete restrict not valid;
alter table public.workshop_expenses validate constraint workshop_expenses_owner_id_fkey;

-- Drop the old same-owner composite relationships introduced by the base
-- schema and by the first scope backfill draft.
alter table public.work_orders drop constraint if exists work_orders_customer_owner_fk;
alter table public.customer_devices drop constraint if exists customer_devices_customer_owner_fk;
alter table public.work_orders drop constraint if exists work_orders_device_customer_owner_fk;
alter table public.work_order_status_history drop constraint if exists work_order_status_history_work_order_id_owner_id_fkey;
alter table public.inventory_movements drop constraint if exists inventory_movements_part_owner_fk;
alter table public.purchase_orders drop constraint if exists purchase_orders_supplier_id_owner_id_fkey;
alter table public.purchase_order_lines drop constraint if exists purchase_order_lines_purchase_order_id_owner_id_fkey;
alter table public.purchase_order_lines drop constraint if exists purchase_order_lines_part_id_owner_id_fkey;
alter table public.purchase_order_receipts drop constraint if exists purchase_order_receipts_purchase_order_id_owner_id_fkey;
alter table public.purchase_order_receipts drop constraint if exists purchase_order_receipts_purchase_order_line_id_owner_id_fkey;
alter table public.purchase_order_receipts drop constraint if exists purchase_order_receipts_part_id_owner_id_fkey;
alter table public.workshop_invoices drop constraint if exists workshop_invoices_customer_id_owner_id_fkey;
alter table public.workshop_invoices drop constraint if exists workshop_invoices_work_order_id_owner_id_fkey;
alter table public.invoice_payments drop constraint if exists invoice_payments_invoice_id_owner_id_fkey;
alter table public.workshop_expenses drop constraint if exists workshop_expenses_supplier_id_owner_id_fkey;
alter table public.inventory_movements drop constraint if exists inventory_movements_work_order_owner_fk;
alter table public.work_orders drop constraint if exists work_orders_customer_scope_fk;
alter table public.customer_devices drop constraint if exists customer_devices_customer_scope_fk;
alter table public.work_orders drop constraint if exists work_orders_device_customer_scope_fk;
alter table public.work_order_status_history drop constraint if exists work_order_status_history_work_order_scope_fk;
alter table public.inventory_movements drop constraint if exists inventory_movements_part_scope_fk;
alter table public.inventory_movements drop constraint if exists inventory_movements_order_scope_fk;
alter table public.purchase_orders drop constraint if exists purchase_orders_supplier_scope_fk;
alter table public.purchase_order_lines drop constraint if exists purchase_order_lines_order_scope_fk;
alter table public.purchase_order_lines drop constraint if exists purchase_order_lines_part_scope_fk;
alter table public.purchase_order_receipts drop constraint if exists purchase_order_receipts_order_scope_fk;
alter table public.purchase_order_receipts drop constraint if exists purchase_order_receipts_line_scope_fk;
alter table public.purchase_order_receipts drop constraint if exists purchase_order_receipts_part_scope_fk;
alter table public.workshop_invoices drop constraint if exists workshop_invoices_customer_scope_fk;
alter table public.workshop_invoices drop constraint if exists workshop_invoices_order_scope_fk;
alter table public.invoice_payments drop constraint if exists invoice_payments_invoice_scope_fk;
alter table public.workshop_expenses drop constraint if exists workshop_expenses_supplier_scope_fk;

-- Unique parent keys intentionally omit owner_id so another active member
-- can create a child row without inheriting the parent's creator identity.
create unique index if not exists customers_scope_identity_idx on public.customers (id, organization_id, branch_id);
create unique index if not exists customer_devices_scope_identity_idx on public.customer_devices (id, customer_id, organization_id, branch_id);
create unique index if not exists work_orders_scope_identity_idx on public.work_orders (id, organization_id, branch_id);
create unique index if not exists parts_inventory_scope_identity_idx on public.parts_inventory (id, organization_id, branch_id);
create unique index if not exists workshop_suppliers_scope_identity_idx on public.workshop_suppliers (id, organization_id, branch_id);
create unique index if not exists purchase_orders_scope_identity_idx on public.purchase_orders (id, organization_id, branch_id);
create unique index if not exists purchase_order_lines_scope_identity_idx on public.purchase_order_lines (id, organization_id, branch_id);
create unique index if not exists workshop_invoices_scope_identity_idx on public.workshop_invoices (id, organization_id, branch_id);

-- Every child relationship still requires the same organization and branch.
do $$
declare
  v_constraint record;
begin
  for v_constraint in
    select * from (values
      ('work_orders', 'work_orders_customer_org_branch_fk', 'foreign key (customer_id, organization_id, branch_id) references public.customers (id, organization_id, branch_id) on delete restrict'),
      ('customer_devices', 'customer_devices_customer_org_branch_fk', 'foreign key (customer_id, organization_id, branch_id) references public.customers (id, organization_id, branch_id) on delete restrict'),
      ('work_orders', 'work_orders_device_customer_org_branch_fk', 'foreign key (device_id, customer_id, organization_id, branch_id) references public.customer_devices (id, customer_id, organization_id, branch_id) on delete restrict'),
      ('work_order_status_history', 'work_order_history_order_org_branch_fk', 'foreign key (work_order_id, organization_id, branch_id) references public.work_orders (id, organization_id, branch_id) on delete restrict'),
      ('inventory_movements', 'inventory_movements_part_org_branch_fk', 'foreign key (part_id, organization_id, branch_id) references public.parts_inventory (id, organization_id, branch_id) on delete restrict'),
      ('inventory_movements', 'inventory_movements_order_org_branch_fk', 'foreign key (work_order_id, organization_id, branch_id) references public.work_orders (id, organization_id, branch_id) on delete restrict'),
      ('purchase_orders', 'purchase_orders_supplier_org_branch_fk', 'foreign key (supplier_id, organization_id, branch_id) references public.workshop_suppliers (id, organization_id, branch_id) on delete restrict'),
      ('purchase_order_lines', 'purchase_order_lines_order_org_branch_fk', 'foreign key (purchase_order_id, organization_id, branch_id) references public.purchase_orders (id, organization_id, branch_id) on delete restrict'),
      ('purchase_order_lines', 'purchase_order_lines_part_org_branch_fk', 'foreign key (part_id, organization_id, branch_id) references public.parts_inventory (id, organization_id, branch_id) on delete restrict'),
      ('purchase_order_receipts', 'purchase_order_receipts_order_org_branch_fk', 'foreign key (purchase_order_id, organization_id, branch_id) references public.purchase_orders (id, organization_id, branch_id) on delete restrict'),
      ('purchase_order_receipts', 'purchase_order_receipts_line_org_branch_fk', 'foreign key (purchase_order_line_id, organization_id, branch_id) references public.purchase_order_lines (id, organization_id, branch_id) on delete restrict'),
      ('purchase_order_receipts', 'purchase_order_receipts_part_org_branch_fk', 'foreign key (part_id, organization_id, branch_id) references public.parts_inventory (id, organization_id, branch_id) on delete restrict'),
      ('workshop_invoices', 'workshop_invoices_customer_org_branch_fk', 'foreign key (customer_id, organization_id, branch_id) references public.customers (id, organization_id, branch_id) on delete restrict'),
      ('workshop_invoices', 'workshop_invoices_order_org_branch_fk', 'foreign key (work_order_id, organization_id, branch_id) references public.work_orders (id, organization_id, branch_id) on delete restrict'),
      ('invoice_payments', 'invoice_payments_invoice_org_branch_fk', 'foreign key (invoice_id, organization_id, branch_id) references public.workshop_invoices (id, organization_id, branch_id) on delete restrict'),
      ('workshop_expenses', 'workshop_expenses_supplier_org_branch_fk', 'foreign key (supplier_id, organization_id, branch_id) references public.workshop_suppliers (id, organization_id, branch_id) on delete restrict')
    ) as definitions(table_name, constraint_name, definition)
  loop
    if not exists (
      select 1 from pg_constraint c
       where c.conname = v_constraint.constraint_name
         and c.conrelid = format('public.%I', v_constraint.table_name)::regclass
    ) then
      execute format(
        'alter table public.%I add constraint %I %s not valid',
        v_constraint.table_name, v_constraint.constraint_name,
        v_constraint.definition
      );
    end if;
    execute format(
      'alter table public.%I validate constraint %I',
      v_constraint.table_name, v_constraint.constraint_name
    );
  end loop;
end;
$$;

-- The existing work-order INSERT grant predates organization scoping. Add
-- only the two new scope columns; retain the original restricted column set.
grant insert (organization_id, branch_id)
  on public.work_orders to authenticated;

commit;
