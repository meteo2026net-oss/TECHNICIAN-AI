import 'commerce_models.dart';
import 'invoice_settlement.dart';

/// Client-side overview for workshop cash-flow and receivables.
///
/// This is a presentation summary, not a statutory ledger. The backend must
/// enforce tenant access, validate transactions, and calculate authoritative
/// financial reports.
class WorkshopFinancialSummary {
  const WorkshopFinancialSummary({
    required this.invoiceTotalMinor,
    required this.collectedMinor,
    required this.outstandingMinor,
    required this.expenseTotalMinor,
  });

  final int invoiceTotalMinor;
  final int collectedMinor;
  final int outstandingMinor;
  final int expenseTotalMinor;

  int get netCashFlowMinor => collectedMinor - expenseTotalMinor;

  factory WorkshopFinancialSummary.preview({
    required Iterable<WorkshopInvoice> invoices,
    required Iterable<InvoicePayment> payments,
    required Iterable<WorkshopExpense> expenses,
    DateTime? fromInclusive,
    DateTime? toExclusive,
  }) {
    if (fromInclusive != null &&
        toExclusive != null &&
        !fromInclusive.isBefore(toExclusive)) {
      throw ArgumentError('بداية الفترة يجب أن تسبق نهايتها.');
    }
    bool inPeriod(DateTime date) =>
        (fromInclusive == null || !date.isBefore(fromInclusive)) &&
        (toExclusive == null || date.isBefore(toExclusive));
    final invoiceList = invoices.toList(growable: false);
    final invoiceIds = invoiceList.map((invoice) => invoice.id).toSet();
    if (invoiceIds.length != invoiceList.length) {
      throw ArgumentError('معرفات الفواتير يجب أن تكون فريدة.');
    }

    // Index payments once so reporting scales linearly with invoices/payments
    // rather than rescanning the full payment collection for every invoice.
    final paymentsByInvoice = <String, List<InvoicePayment>>{};
    for (final payment in payments) {
      (paymentsByInvoice[payment.invoiceId] ??= <InvoicePayment>[])
          .add(payment);
    }

    var invoiceTotal = 0;
    var collected = 0;
    var outstanding = 0;
    for (final invoice in invoiceList) {
      if (!inPeriod(invoice.issuedAt)) continue;
      if (invoice.totalMinor < 0) {
        throw ArgumentError.value(invoice.totalMinor, 'invoice.totalMinor');
      }
      final invoicePayments =
          paymentsByInvoice[invoice.id] ?? const <InvoicePayment>[];
      final settlement = InvoiceSettlement.preview(
        invoice: invoice,
        payments: invoicePayments,
      );
      invoiceTotal += invoice.totalMinor;
      for (final payment in invoicePayments) {
        if (inPeriod(payment.paidAt)) collected += payment.amountMinor;
      }
      outstanding += settlement.outstandingMinor;
    }

    var expenseTotal = 0;
    for (final expense in expenses) {
      if (!inPeriod(expense.spentAt)) continue;
      if (expense.amountMinor < 0) {
        throw ArgumentError.value(expense.amountMinor, 'expense.amountMinor');
      }
      expenseTotal += expense.amountMinor;
    }

    return WorkshopFinancialSummary(
      invoiceTotalMinor: invoiceTotal,
      collectedMinor: collected,
      outstandingMinor: outstanding,
      expenseTotalMinor: expenseTotal,
    );
  }
}
