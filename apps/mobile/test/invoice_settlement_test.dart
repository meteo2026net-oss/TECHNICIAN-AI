import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/commerce/commerce_models.dart';
import 'package:technician_ai/features/commerce/invoice_settlement.dart';

void main() {
  final invoice = WorkshopInvoice(
    id: 'inv-1',
    customerId: 'customer-1',
    status: 'issued',
    subtotalMinor: 10000,
    taxMinor: 500,
    totalMinor: 10500,
    issuedAt: DateTime.utc(2026, 12, 6),
  );

  InvoicePayment payment(String invoiceId, int amount) => InvoicePayment(
        id: 'payment-$amount',
        invoiceId: invoiceId,
        amountMinor: amount,
        method: 'cash',
        paidAt: DateTime.utc(2026, 12, 6),
      );

  test('calculates outstanding balance across matching payments', () {
    final result = InvoiceSettlement.preview(
      invoice: invoice,
      payments: [payment('inv-1', 2500), payment('inv-1', 3000)],
    );

    expect(result.invoiceTotalMinor, 10500);
    expect(result.paidMinor, 5500);
    expect(result.outstandingMinor, 5000);
    expect(result.overpaidMinor, 0);
    expect(result.isSettled, isFalse);
  });

  test('ignores payments belonging to other invoices', () {
    final result = InvoiceSettlement.preview(
      invoice: invoice,
      payments: [payment('another-invoice', 9000)],
    );

    expect(result.paidMinor, 0);
    expect(result.outstandingMinor, 10500);
  });

  test('marks a fully paid invoice as settled', () {
    final result = InvoiceSettlement.preview(
      invoice: invoice,
      payments: [payment('inv-1', 10500)],
    );

    expect(result.isSettled, isTrue);
    expect(result.outstandingMinor, 0);
    expect(result.overpaidMinor, 0);
  });

  test('reports overpayment separately without hiding it', () {
    final result = InvoiceSettlement.preview(
      invoice: invoice,
      payments: [payment('inv-1', 11000)],
    );

    expect(result.isSettled, isTrue);
    expect(result.outstandingMinor, 0);
    expect(result.overpaidMinor, 500);
  });

  test('rejects zero or negative matching payments', () {
    expect(
      () => InvoiceSettlement.preview(
        invoice: invoice,
        payments: [payment('inv-1', 0)],
      ),
      throwsArgumentError,
    );
    expect(
      () => InvoiceSettlement.preview(
        invoice: invoice,
        payments: [payment('inv-1', -1)],
      ),
      throwsArgumentError,
    );
  });

  test('rejects invoice subtotal and tax values inconsistent with total', () {
    final invalidInvoice = WorkshopInvoice(
      id: 'inv-invalid-totals',
      customerId: 'customer-1',
      status: 'issued',
      subtotalMinor: 1000,
      taxMinor: 250,
      totalMinor: 1200,
      issuedAt: DateTime.utc(2026, 12, 6),
    );
    expect(
      () => InvoiceSettlement.preview(
        invoice: invalidInvoice,
        payments: const [],
      ),
      throwsArgumentError,
    );
  });

  test('rejects invoice subtotal plus tax overflow', () {
    final invalidInvoice = WorkshopInvoice(
      id: 'inv-overflow',
      customerId: 'customer-1',
      status: 'issued',
      subtotalMinor: 0x7FFFFFFFFFFFFFFF,
      taxMinor: 1,
      totalMinor: 0,
      issuedAt: DateTime.utc(2026, 12, 6),
    );
    expect(
      () => InvoiceSettlement.preview(
        invoice: invalidInvoice,
        payments: const [],
      ),
      throwsArgumentError,
    );
  });

  test('rejects negative invoice totals', () {
    final invalidInvoice = WorkshopInvoice(
      id: 'inv-large',
      customerId: 'customer-1',
      status: 'issued',
      subtotalMinor: 0,
      taxMinor: 0,
      totalMinor: -1,
      issuedAt: DateTime.utc(2026, 12, 6),
    );
    expect(
      () => InvoiceSettlement.preview(invoice: invalidInvoice, payments: const []),
      throwsArgumentError,
    );
  });

  test('rejects payment sums that exceed signed 64-bit range', () {
    expect(
      () => InvoiceSettlement.preview(
        invoice: invoice,
        payments: [
          payment('inv-1', 0x7FFFFFFFFFFFFFFF),
          payment('inv-1', 1),
        ],
      ),
      throwsArgumentError,
    );
  });

  test('ignores invalid amounts attached to a different invoice', () {
    final result = InvoiceSettlement.preview(
      invoice: invoice,
      payments: [payment('another-invoice', -10)],
    );
    expect(result.paidMinor, 0);
  });

}
