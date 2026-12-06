import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/commerce/commerce_input_validator.dart';
import 'package:technician_ai/features/commerce/commerce_models.dart';

void main() {
  group('CommerceInputValidator', () {
    test('trims required text and rejects blank text', () {
      expect(CommerceInputValidator.requiredText('  Supplier  ', 'name'),
          'Supplier');
      expect(() => CommerceInputValidator.requiredText(' ', 'name'),
          throwsArgumentError);
    });

    test('validates money in integer minor units', () {
      expect(CommerceInputValidator.positiveAmountMinor(1250, 'amount'), 1250);
      expect(() => CommerceInputValidator.positiveAmountMinor(0, 'amount'),
          throwsArgumentError);
      expect(CommerceInputValidator.nonNegativeAmountMinor(0, 'tax'), 0);
      expect(() => CommerceInputValidator.nonNegativeAmountMinor(-1, 'tax'),
          throwsArgumentError);
    });

    test('received quantity cannot exceed ordered quantity', () {
      expect(CommerceInputValidator.validReceivedQuantity(2, 5), 2);
      expect(CommerceInputValidator.validReceivedQuantity(0, 5), 0);
      expect(() => CommerceInputValidator.validReceivedQuantity(6, 5),
          throwsArgumentError);
      expect(() => CommerceInputValidator.validReceivedQuantity(-1, 5),
          throwsArgumentError);
    });

    test('invoice totals must reconcile exactly', () {
      CommerceInputValidator.validateInvoiceTotals(
        subtotalMinor: 10000,
        taxMinor: 500,
        totalMinor: 10500,
      );
      expect(
        () => CommerceInputValidator.validateInvoiceTotals(
          subtotalMinor: 10000,
          taxMinor: 500,
          totalMinor: 11000,
        ),
        throwsArgumentError,
      );
    });
  });

  group('PurchaseOrderStatus', () {
    test('allows only defined transitions', () {
      expect(PurchaseOrderStatus.canTransition(
          PurchaseOrderStatus.draft, PurchaseOrderStatus.submitted), isTrue);
      expect(PurchaseOrderStatus.canTransition(
          PurchaseOrderStatus.received, PurchaseOrderStatus.submitted), isFalse);
      expect(PurchaseOrderStatus.canTransition(
          PurchaseOrderStatus.cancelled, PurchaseOrderStatus.received), isFalse);
    });
  });

  group('PurchaseOrderLine', () {
    test('calculates line totals using integer minor units', () {
      const line = PurchaseOrderLine(
        partId: 'part-1',
        description: 'Screen',
        quantity: 3,
        unitCostMinor: 1250,
        receivedQuantity: 3,
      );
      expect(line.lineTotalMinor, 3750);
      expect(line.isFullyReceived, isTrue);
    });

    test('round-trips line data', () {
      const line = PurchaseOrderLine(
        partId: 'part-2',
        description: 'Battery',
        quantity: 2,
        unitCostMinor: 990,
      );
      expect(PurchaseOrderLine.fromJson(line.toJson()).lineTotalMinor, 1980);
    });
  });
}
