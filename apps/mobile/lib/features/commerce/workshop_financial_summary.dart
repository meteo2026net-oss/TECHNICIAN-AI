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
  }) {
    final invoiceList = invoices.toList(growable: false);
    final invoiceIds = invoiceList.map((invoice) => invoice.id).toSet();
    if (invoiceIds.length != invoiceList.length) {
      throw ArgumentError('معرفات الفواتير يجب أن تكون فريدة.');
    }

    var invoiceTotal = 0;
    var collected = 0;
    var outstanding = 0;
    for (final invoice in invoiceList) {
      if (invoice.totalMinor < 0) {
        throw ArgumentError.value(invoice.totalMinor, 'invoice.totalMinor');
      }
      final settlement = InvoiceSettlement.preview(
        invoice: invoice,
        payments: payments,
      );
      invoiceTotal += invoice.totalMinor;
      collected += settlement.paidMinor;
      outstanding += settlement.outstandingMinor;
    }

    var expenseTotal = 0;
    for (final expense in expenses) {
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
