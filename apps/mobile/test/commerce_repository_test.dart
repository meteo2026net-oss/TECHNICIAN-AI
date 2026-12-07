import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:technician_ai/features/commerce/commerce_repository.dart';
import 'package:technician_ai/features/commerce/commerce_models.dart';
import 'package:technician_ai/features/organizations/organization_scope.dart';

void main() {
  late SupabaseClient client;
  late CommerceRepository repository;

  setUp(() {
    client = SupabaseClient(
      'https://example.supabase.co',
      'test-publishable-key',
    );
    repository = CommerceRepository(client);
  });

  tearDown(() => client.dispose());


  test('scoped financial and inventory mutations fail closed until scoped RPCs exist', () {
    final scoped = CommerceRepository(
      client,
      scope: const OrganizationOperationalScope(
        organizationId: '30000000-0000-4000-8000-000000000003',
        organizationName: 'Test organization',
        role: 'technician',
        branchId: '40000000-0000-4000-8000-000000000004',
        branchName: 'Main branch',
        isDefaultBranch: true,
      ),
    );

    expect(
      scoped.recordPurchaseOrderReceipt(
        purchaseOrderLineId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
        quantity: 1,
      ),
      throwsA(isA<UnsupportedError>()),
    );
    expect(
      scoped.recordInventoryMovement(
        partId: 'dddddddd-eeee-4fff-8aaa-bbbbbbbbbbbb',
        movementType: 'in',
        quantity: 1,
      ),
      throwsA(isA<UnsupportedError>()),
    );
    expect(
      scoped.createPurchaseOrder(
        supplierId: 'eeeeeeee-ffff-4aaa-8bbb-cccccccccccc',
        lines: const [
          PurchaseOrderLine(
            partId: 'dddddddd-eeee-4fff-8aaa-bbbbbbbbbbbb',
            description: 'Test part',
            quantity: 1,
            unitCostMinor: 100,
          ),
        ],
      ),
      throwsA(isA<UnsupportedError>()),
    );
    expect(
      scoped.createInvoice(
        customerId: '11111111-2222-4333-8444-555555555555',
        subtotalMinor: 1000,
        taxMinor: 100,
      ),
      throwsA(isA<UnsupportedError>()),
    );
    expect(
      scoped.recordInvoicePayment(
        invoiceId: 'cccccccc-dddd-4eee-8fff-aaaaaaaaaaaa',
        amountMinor: 100,
        method: 'cash',
      ),
      throwsA(isA<UnsupportedError>()),
    );
    expect(
      scoped.createExpense(
        category: 'parts',
        description: 'Replacement component',
        amountMinor: 100,
      ),
      throwsA(isA<UnsupportedError>()),
    );
    expect(
      scoped.getFinancialSummary(
        fromInclusive: DateTime.utc(2026, 12, 1),
        toExclusive: DateTime.utc(2027, 1, 1),
      ),
      throwsA(isA<UnsupportedError>()),
    );
    expect(
      scoped.submitPurchaseOrder('ffffffff-aaaa-4bbb-8ccc-dddddddddddd'),
      throwsA(isA<UnsupportedError>()),
    );
    expect(
      scoped.cancelPurchaseOrder('ffffffff-aaaa-4bbb-8ccc-dddddddddddd'),
      throwsA(isA<UnsupportedError>()),
    );
    expect(
      scoped.voidInvoice('cccccccc-dddd-4eee-8fff-aaaaaaaaaaaa'),
      throwsA(isA<UnsupportedError>()),
    );
  });

  test('rejects malformed purchase and invoice identifiers before backend access', () {
    expect(
      repository.recordPurchaseOrderReceipt(
        purchaseOrderLineId: 'line-invalid',
        quantity: 1,
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(repository.submitPurchaseOrder('order-invalid'), throwsA(isA<ArgumentError>()));
    expect(repository.cancelPurchaseOrder('order-invalid'), throwsA(isA<ArgumentError>()));
    expect(repository.voidInvoice('invoice-invalid'), throwsA(isA<ArgumentError>()));
    expect(
      repository.recordInvoicePayment(
        invoiceId: 'invoice-invalid',
        amountMinor: 100,
        method: 'cash',
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(repository.listInvoicePayments('invoice-invalid'), throwsA(isA<ArgumentError>()));
    expect(repository.listPurchaseOrderReceipts('order-invalid'), throwsA(isA<ArgumentError>()));
  });

  test('rejects malformed inventory and supplier identifiers before backend access', () {
    expect(
      repository.recordInventoryMovement(
        partId: 'part-invalid',
        movementType: 'in',
        quantity: 1,
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(repository.listInventoryMovements('part-invalid'), throwsA(isA<ArgumentError>()));
    expect(
      repository.createPurchaseOrder(
        supplierId: 'supplier-invalid',
        lines: const [],
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects stock quantities above PostgreSQL INTEGER range before authentication', () {
    expect(
      repository.recordPurchaseOrderReceipt(
        purchaseOrderLineId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
        quantity: 2147483648,
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      repository.recordInventoryMovement(
        partId: 'dddddddd-eeee-4fff-8aaa-bbbbbbbbbbbb',
        movementType: 'in',
        quantity: 2147483648,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('blocks purchase receiving when no authenticated session exists', () {
    expect(
      repository.recordPurchaseOrderReceipt(
        purchaseOrderLineId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
        quantity: 1,
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks purchase order cancellation when no authenticated session exists', () {
    expect(
      repository.cancelPurchaseOrder('bbbbbbbb-cccc-4ddd-8eee-ffffffffffff'),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks invoice voiding when no authenticated session exists', () {
    expect(
      repository.voidInvoice('cccccccc-dddd-4eee-8fff-aaaaaaaaaaaa'),
      throwsA(isA<AuthException>()),
    );
  });

  test('validates invoice payment method and reference before authentication', () {
    const invoiceId = 'cccccccc-dddd-4eee-8fff-aaaaaaaaaaaa';
    expect(
      repository.recordInvoicePayment(
        invoiceId: invoiceId,
        amountMinor: 1250,
        method: List.filled(41, 'm').join(),
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      repository.recordInvoicePayment(
        invoiceId: invoiceId,
        amountMinor: 1250,
        method: 'cash',
        reference: List.filled(121, 'r').join(),
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('blocks invoice payment when no authenticated session exists', () {
    expect(
      repository.recordInvoicePayment(
        invoiceId: 'cccccccc-dddd-4eee-8fff-aaaaaaaaaaaa',
        amountMinor: 1250,
        method: 'cash',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks inventory movements when no authenticated session exists', () {
    expect(
      repository.recordInventoryMovement(
        partId: 'dddddddd-eeee-4fff-8aaa-bbbbbbbbbbbb',
        movementType: 'in',
        quantity: 1,
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks inventory movement history when no authenticated session exists', () {
    expect(
      repository.listInventoryMovements('dddddddd-eeee-4fff-8aaa-bbbbbbbbbbbb'),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks inventory part reads when no authenticated session exists', () {
    expect(repository.listInventoryParts(), throwsA(isA<AuthException>()));
  });

  test('blocks purchase order creation when no authenticated session exists', () {
    expect(
      repository.createPurchaseOrder(
        supplierId: 'eeeeeeee-ffff-4aaa-8bbb-cccccccccccc',
        lines: const [
          PurchaseOrderLine(
            partId: 'dddddddd-eeee-4fff-8aaa-bbbbbbbbbbbb',
            description: 'Test part',
            quantity: 1,
            unitCostMinor: 100,
          ),
        ],
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks purchase order submission when no authenticated session exists', () {
    expect(
      repository.submitPurchaseOrder('ffffffff-aaaa-4bbb-8ccc-dddddddddddd'),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks purchase order reads when no authenticated session exists', () {
    expect(repository.listPurchaseOrders(), throwsA(isA<AuthException>()));
  });

  test('blocks receipt history reads when no authenticated session exists', () {
    expect(
      repository.listPurchaseOrderReceipts('ffffffff-aaaa-4bbb-8ccc-dddddddddddd'),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks payment history reads when no authenticated session exists', () {
    expect(
      repository.listInvoicePayments('cccccccc-dddd-4eee-8fff-aaaaaaaaaaaa'),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks supplier reads when no authenticated session exists', () {
    expect(repository.listSuppliers(), throwsA(isA<AuthException>()));
  });

  test('blocks invoice creation when no authenticated session exists', () {
    expect(
      repository.createInvoice(
        customerId: '11111111-2222-4333-8444-555555555555',
        subtotalMinor: 1000,
        taxMinor: 100,
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('validates optional work order ID before authentication', () {
    expect(
      repository.createInvoice(
        customerId: '11111111-2222-4333-8444-555555555555',
        workOrderId: 'work-order-invalid',
        subtotalMinor: 1000,
        taxMinor: 100,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('validates invoice totals before attempting an authenticated request', () {
    expect(
      repository.createInvoice(
        customerId: '11111111-2222-4333-8444-555555555555',
        subtotalMinor: 1000,
        taxMinor: -1,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('blocks invoice reads when no authenticated session exists', () {
    expect(repository.listInvoices(), throwsA(isA<AuthException>()));
  });

  test('blocks financial summary reads when no authenticated session exists', () {
    expect(
      repository.getFinancialSummary(
        fromInclusive: DateTime.utc(2026, 12, 1),
        toExclusive: DateTime.utc(2027, 1, 1),
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks expense reads when no authenticated session exists', () {
    expect(repository.listExpenses(), throwsA(isA<AuthException>()));
  });

  test('validates purchase order notes before authentication', () {
    expect(
      repository.createPurchaseOrder(
        supplierId: 'eeeeeeee-ffff-4aaa-8bbb-cccccccccccc',
        lines: const [
          PurchaseOrderLine(
            partId: 'dddddddd-eeee-4fff-8aaa-bbbbbbbbbbbb',
            description: 'Test part',
            quantity: 1,
            unitCostMinor: 100,
          ),
        ],
        notes: List.filled(1001, 'x').join(),
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('validates inventory movement note before authentication', () {
    expect(
      repository.recordInventoryMovement(
        partId: 'dddddddd-eeee-4fff-8aaa-bbbbbbbbbbbb',
        movementType: 'in',
        quantity: 1,
        note: List.filled(501, 'x').join(),
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('validates expense supplier ID and reference before authentication', () {
    expect(
      repository.createExpense(
        category: 'parts',
        description: 'Replacement component',
        amountMinor: 100,
        supplierId: 'not-a-uuid',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('validates invoice payment reference before authentication', () {
    expect(
      repository.recordInvoicePayment(
        invoiceId: 'cccccccc-dddd-4eee-8fff-aaaaaaaaaaaa',
        amountMinor: 100,
        method: 'cash',
        reference: List.filled(121, 'x').join(),
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('validates supplier data before attempting an authenticated request', () {
    expect(
      repository.createSupplier(name: '  '),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('validates expense data before attempting an authenticated request', () {
    expect(
      repository.createExpense(
        category: 'rent',
        description: 'Monthly rent',
        amountMinor: 0,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('validates payment input before attempting an authenticated request', () {
    expect(
      repository.recordInvoicePayment(
        invoiceId: 'cccccccc-dddd-4eee-8fff-aaaaaaaaaaaa',
        amountMinor: 0,
        method: 'cash',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('validates work-order inventory history identifier before authentication', () {
    expect(
      repository.listWorkOrderInventoryMovements('work-order-invalid'),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('blocks work-order inventory history without an authenticated session', () {
    expect(
      repository.listWorkOrderInventoryMovements(
        'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
      ),
      throwsA(isA<AuthException>()),
    );
  });


  test('validates supplier optional field limits before authentication', () {
    expect(
      repository.createSupplier(
        name: 'Supplier',
        phone: List.filled(41, '1').join(),
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      repository.createSupplier(
        name: 'Supplier',
        email: List.filled(255, 'a').join(),
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      repository.createSupplier(
        name: 'Supplier',
        taxNumber: List.filled(81, 't').join(),
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      repository.createSupplier(
        name: 'Supplier',
        notes: List.filled(1001, 'n').join(),
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('validates expense reference and text limits before authentication', () {
    expect(
      repository.createExpense(
        category: 'parts',
        description: 'Repair component',
        amountMinor: 100,
        reference: List.filled(121, 'r').join(),
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      repository.createExpense(
        category: List.filled(81, 'c').join(),
        description: 'Repair component',
        amountMinor: 100,
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      repository.createExpense(
        category: 'parts',
        description: List.filled(501, 'd').join(),
        amountMinor: 100,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });
}
