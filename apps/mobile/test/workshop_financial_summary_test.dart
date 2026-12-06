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

  test('filters invoices and expenses by a half-open date range while '
      'counting only in-period collections', () {
    final start = DateTime.utc(2026, 12, 1);
    final end = DateTime.utc(2027, 1, 1);
    final novemberInvoice = WorkshopInvoice(
      id: 'november',
      customerId: 'c1',
      status: 'issued',
      subtotalMinor: 1000,
      taxMinor: 0,
      totalMinor: 1000,
      issuedAt: DateTime.utc(2026, 11, 30, 23, 59),
    );
    final decemberInvoice = invoice('december', 5000);
    final datedPayments = [
      InvoicePayment(
        id: 'before',
        invoiceId: 'december',
        amountMinor: 1000,
        method: 'cash',
        paidAt: DateTime.utc(2026, 11, 30),
      ),
      InvoicePayment(
        id: 'during',
        invoiceId: 'december',
        amountMinor: 1500,
        method: 'cash',
        paidAt: DateTime.utc(2026, 12, 15),
      ),
    ];
    final datedExpenses = [
      WorkshopExpense(
        id: 'old',
        category: 'supplies',
        description: 'Old expense',
        amountMinor: 700,
        spentAt: DateTime.utc(2026, 11, 30),
      ),
      WorkshopExpense(
        id: 'current',
        category: 'supplies',
        description: 'Current expense',
        amountMinor: 300,
        spentAt: DateTime.utc(2026, 12, 20),
      ),
    ];

    final summary = WorkshopFinancialSummary.preview(
      invoices: [novemberInvoice, decemberInvoice],
      payments: datedPayments,
      expenses: datedExpenses,
      fromInclusive: start,
      toExclusive: end,
    );

    expect(summary.invoiceTotalMinor, 5000);
    expect(summary.collectedMinor, 1500);
    expect(summary.outstandingMinor, 2500);
    expect(summary.expenseTotalMinor, 300);
    expect(summary.netCashFlowMinor, 1200);
  });

  test('counts payments by receipt date even when the invoice predates the period', () {
    final summary = WorkshopFinancialSummary.preview(
      invoices: [
        WorkshopInvoice(
          id: 'old',
          customerId: 'c-old',
          status: 'issued',
          subtotalMinor: 1000,
          taxMinor: 0,
          totalMinor: 1000,
          issuedAt: DateTime.utc(2026, 11, 30),
        ),
        invoice('current', 2000),
      ],
      payments: [
        payment('old-payment', 'old', 1000),
        payment('current-payment', 'current', 500),
      ],
      expenses: const [],
      fromInclusive: DateTime.utc(2026, 12, 1),
      toExclusive: DateTime.utc(2027, 1, 1),
    );

    expect(summary.invoiceTotalMinor, 2000);
    expect(summary.collectedMinor, 1500);
    expect(summary.outstandingMinor, 1500);
  });

  test('counts current-period collections for invoices issued earlier', () {
    final summary = WorkshopFinancialSummary.preview(
      invoices: [
        WorkshopInvoice(
          id: 'prior-invoice',
          customerId: 'c-old',
          status: 'issued',
          subtotalMinor: 4000,
          taxMinor: 0,
          totalMinor: 4000,
          issuedAt: DateTime.utc(2026, 10, 15),
        ),
      ],
      payments: [
        InvoicePayment(
          id: 'current-collection',
          invoiceId: 'prior-invoice',
          amountMinor: 1200,
          method: 'cash',
          paidAt: DateTime.utc(2026, 12, 10),
        ),
      ],
      expenses: const [],
      fromInclusive: DateTime.utc(2026, 12, 1),
      toExclusive: DateTime.utc(2027, 1, 1),
    );

    expect(summary.invoiceTotalMinor, 0);
    expect(summary.collectedMinor, 1200);
    expect(summary.outstandingMinor, 0);
  });

  test('rejects duplicate payment and expense identifiers', () {
    expect(
      () => WorkshopFinancialSummary.preview(
        invoices: [invoice('a', 1000)],
        payments: [payment('duplicate', 'a', 100), payment('duplicate', 'a', 200)],
        expenses: const [],
      ),
      throwsArgumentError,
    );
    expect(
      () => WorkshopFinancialSummary.preview(
        invoices: const [],
        payments: const [],
        expenses: [expense(100), expense(100)],
      ),
      throwsArgumentError,
    );
  });

  test('rejects an empty or reversed reporting period', () {
    expect(
      () => WorkshopFinancialSummary.preview(
        invoices: const [],
        payments: const [],
        expenses: const [],
        fromInclusive: DateTime.utc(2026, 12, 1),
        toExclusive: DateTime.utc(2026, 12, 1),
      ),
      throwsArgumentError,
    );
    expect(
      () => WorkshopFinancialSummary.preview(
        invoices: const [],
        payments: const [],
        expenses: const [],
        fromInclusive: DateTime.utc(2026, 12, 2),
        toExclusive: DateTime.utc(2026, 12, 1),
      ),
      throwsArgumentError,
    );
  });


  test('rejects invoice and receivable totals that exceed safe integer range', () {
    const maxSafeMinor = 0x7FFFFFFFFFFFFFFF;
    expect(
      () => WorkshopFinancialSummary.preview(
        invoices: [invoice('max', maxSafeMinor), invoice('extra', 1)],
        payments: const [],
        expenses: const [],
      ),
      throwsArgumentError,
    );
    expect(
      () => WorkshopFinancialSummary.preview(
        invoices: [
          invoice('first', maxSafeMinor),
          invoice('second', 1),
        ],
        payments: const [],
        expenses: const [],
      ),
      throwsArgumentError,
    );
  });

  test('rejects collection and expense totals outside safe integer range', () {
    const maxSafeMinor = 0x7FFFFFFFFFFFFFFF;
    expect(
      () => WorkshopFinancialSummary.preview(
        invoices: [invoice('a', maxSafeMinor)],
        payments: [
          payment('first', 'a', maxSafeMinor),
          payment('second', 'a', 1),
        ],
        expenses: const [],
      ),
      throwsArgumentError,
    );
    expect(
      () => WorkshopFinancialSummary.preview(
        invoices: const [],
        payments: const [],
        expenses: [
          WorkshopExpense(
            id: 'too-large',
            category: 'supplies',
            description: 'Out-of-range amount',
            amountMinor: maxSafeMinor + 1,
            spentAt: issuedAt,
          ),
        ],
      ),
      throwsArgumentError,
    );
  });

}
