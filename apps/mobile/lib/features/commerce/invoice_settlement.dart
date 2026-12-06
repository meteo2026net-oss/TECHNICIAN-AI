import 'commerce_models.dart';

/// Client-side invoice settlement preview.
///
/// This is informational only. The server must recalculate and authorize
/// payment totals before recording or changing any financial transaction.
class InvoiceSettlement {
  const InvoiceSettlement({
    required this.invoiceTotalMinor,
    required this.paidMinor,
  });

  final int invoiceTotalMinor;
  final int paidMinor;

  int get outstandingMinor =>
      invoiceTotalMinor > paidMinor ? invoiceTotalMinor - paidMinor : 0;

  int get overpaidMinor =>
      paidMinor > invoiceTotalMinor ? paidMinor - invoiceTotalMinor : 0;

  bool get isSettled => outstandingMinor == 0;

  factory InvoiceSettlement.preview({
    required WorkshopInvoice invoice,
    required Iterable<InvoicePayment> payments,
  }) {
    if (invoice.totalMinor < 0) {
      throw ArgumentError.value(invoice.totalMinor, 'invoice.totalMinor');
    }

    var paid = 0;
    for (final payment in payments) {
      if (payment.invoiceId != invoice.id) continue;
      if (payment.amountMinor <= 0) {
        throw ArgumentError.value(
          payment.amountMinor,
          'payment.amountMinor',
          'يجب أن تكون قيمة الدفعة أكبر من صفر.',
        );
      }
      paid += payment.amountMinor;
    }

    return InvoiceSettlement(
      invoiceTotalMinor: invoice.totalMinor,
      paidMinor: paid,
    );
  }
}
