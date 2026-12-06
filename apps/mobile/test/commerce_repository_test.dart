import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:technician_ai/features/commerce/commerce_repository.dart';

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

  test('blocks purchase receiving when no authenticated session exists', () {
    expect(
      repository.recordPurchaseOrderReceipt(
        purchaseOrderLineId: 'line-1',
        quantity: 1,
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks purchase order cancellation when no authenticated session exists', () {
    expect(
      repository.cancelPurchaseOrder('purchase-order-1'),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks invoice voiding when no authenticated session exists', () {
    expect(
      repository.voidInvoice('invoice-1'),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks invoice payment when no authenticated session exists', () {
    expect(
      repository.recordInvoicePayment(
        invoiceId: 'invoice-1',
        amountMinor: 1250,
        method: 'cash',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks inventory movements when no authenticated session exists', () {
    expect(
      repository.recordInventoryMovement(
        partId: 'part-1',
        movementType: 'in',
        quantity: 1,
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks inventory movement history when no authenticated session exists', () {
    expect(
      repository.listInventoryMovements('part-1'),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks inventory part reads when no authenticated session exists', () {
    expect(repository.listInventoryParts(), throwsA(isA<AuthException>()));
  });

  test('blocks purchase order creation when no authenticated session exists', () {
    expect(
      repository.createPurchaseOrder(
        supplierId: 'supplier-1',
        lines: const [],
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks purchase order submission when no authenticated session exists', () {
    expect(
      repository.submitPurchaseOrder('order-1'),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks purchase order reads when no authenticated session exists', () {
    expect(repository.listPurchaseOrders(), throwsA(isA<AuthException>()));
  });

  test('blocks receipt history reads when no authenticated session exists', () {
    expect(
      repository.listPurchaseOrderReceipts('order-1'),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks payment history reads when no authenticated session exists', () {
    expect(
      repository.listInvoicePayments('invoice-1'),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks supplier reads when no authenticated session exists', () {
    expect(repository.listSuppliers(), throwsA(isA<AuthException>()));
  });

  test('blocks invoice creation when no authenticated session exists', () {
    expect(
      repository.createInvoice(
        customerId: 'customer-1',
        subtotalMinor: 1000,
        taxMinor: 100,
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('validates invoice totals before attempting an authenticated request', () {
    expect(
      repository.createInvoice(
        customerId: 'customer-1',
        subtotalMinor: 1000,
        taxMinor: -1,
      ),
      throwsArgumentError,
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

  test('validates supplier data before attempting an authenticated request', () {
    expect(
      repository.createSupplier(name: '  '),
      throwsArgumentError,
    );
  });

  test('validates expense data before attempting an authenticated request', () {
    expect(
      repository.createExpense(
        category: 'rent',
        description: 'Monthly rent',
        amountMinor: 0,
      ),
      throwsArgumentError,
    );
  });

  test('validates payment input before attempting an authenticated request', () {
    expect(
      repository.recordInvoicePayment(
        invoiceId: 'invoice-1',
        amountMinor: 0,
        method: 'cash',
      ),
      throwsArgumentError,
    );
  });
}
