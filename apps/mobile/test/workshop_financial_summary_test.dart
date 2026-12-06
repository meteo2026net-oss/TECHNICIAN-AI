import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/commerce/commerce_models.dart';
import 'package:technician_ai/features/commerce/workshop_financial_summary.dart';

void main() {
  final issuedAt = DateTime.utc(2026, 12, 6);

  WorkshopInvoice invoice(String id, int total) => WorkshopInvoice(
        id: id,
        customerId: 'customer-$id',
        status: 'issued',
        subtotalMinor: total,
        taxMinor: 0,
        totalMinor: total,
        issuedAt: issuedAt,
      );

  InvoicePayment payment(String id, String invoiceId, int amount) =>
      InvoicePayment(
        id: id,
        invoiceId: invoiceId,
        amountMinor: amount,
        method: 'cash',
        paidAt: issuedAt,
      );

  WorkshopExpense expense(int amount) => WorkshopExpense(
        id: 'expense-$amount',
        category: 'supplies',
        description: 'Workshop supplies',
        amountMinor: amount,
        spentAt: issuedAt,
      );

  test('summarizes invoices, matched payments, receivables and expenses', () {
    final summary = WorkshopFinancialSummary.preview(
      invoices: [invoice('a', 10000), invoice('b', 5000)],
      payments: [
        payment('p1', 'a', 4000),
        payment('p2', 'b', 5000),
        payment('orphan', 'unknown', 9000),
      ],
      expenses: [expense(1200), expense(800)],
    );

    expect(summary.invoiceTotalMinor, 15000);
    expect(summary.collectedMinor, 9000);
    expect(summary.outstandingMinor, 6000);
    expect(summary.expenseTotalMinor, 2000);
    expect(summary.netCashFlowMinor, 7000);
  });

  test('returns zero totals for empty inputs', () {
    final summary = WorkshopFinancialSummary.preview(
      invoices: const [],
      payments: const [],
      expenses: const [],
    );

    expect(summary.invoiceTotalMinor, 0);
    expect(summary.collectedMinor, 0);
    expect(summary.outstandingMinor, 0);
    expect(summary.expenseTotalMinor, 0);
    expect(summary.netCashFlowMinor, 0);
  });

  test('rejects duplicate invoice identifiers', () {
    expect(
      () => WorkshopFinancialSummary.preview(
        invoices: [invoice('same', 100), invoice('same', 200)],
        payments: const [],
        expenses: const [],
      ),
      throwsArgumentError,
    );
  });

  test('rejects negative expense amounts', () {
    expect(
      () => WorkshopFinancialSummary.preview(
        invoices: const [],
        payments: const [],
        expenses: [expense(-1)],
      ),
      throwsArgumentError,
    );
  });
}
