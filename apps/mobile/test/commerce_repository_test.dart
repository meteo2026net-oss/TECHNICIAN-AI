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
