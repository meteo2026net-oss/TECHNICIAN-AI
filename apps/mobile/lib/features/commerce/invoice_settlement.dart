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

  static const int _maxSafeMinor = 0x7FFFFFFFFFFFFFFF;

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
    if (invoice.subtotalMinor < 0 ||
        invoice.subtotalMinor > _maxSafeMinor ||
        invoice.taxMinor < 0 ||
        invoice.taxMinor > _maxSafeMinor ||
        invoice.totalMinor < 0 ||
        invoice.totalMinor > _maxSafeMinor ||
        invoice.subtotalMinor > _maxSafeMinor - invoice.taxMinor ||
        invoice.subtotalMinor + invoice.taxMinor != invoice.totalMinor) {
      throw ArgumentError(
        'قيم المجموع والضريبة وإجمالي الفاتورة غير متسقة أو خارج النطاق العددي المسموح.',
      );
    }

    var paid = 0;
    for (final payment in payments) {
      if (payment.invoiceId != invoice.id) continue;
      if (payment.amountMinor <= 0 || payment.amountMinor > _maxSafeMinor) {
        throw ArgumentError.value(
          payment.amountMinor,
          'payment.amountMinor',
          'يجب أن تكون قيمة الدفعة موجبة وضمن النطاق العددي المسموح.',
        );
      }
      if (paid > _maxSafeMinor - payment.amountMinor) {
        throw ArgumentError(
          'مجموع الدفعات يتجاوز الحد العددي المسموح.',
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
