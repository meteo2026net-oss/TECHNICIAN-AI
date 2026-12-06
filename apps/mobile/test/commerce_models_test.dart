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
    test('calculates line totals and outstanding quantities', () {
      const line = PurchaseOrderLine(
        partId: 'part-1',
        description: 'Screen',
        quantity: 5,
        unitCostMinor: 1250,
        receivedQuantity: 2,
      );
      expect(line.lineTotalMinor, 6250);
      expect(line.remainingQuantity, 3);
      expect(line.isPartiallyReceived, isTrue);
      expect(line.isFullyReceived, isFalse);
    });

    test('recognizes a fully received line', () {
      const line = PurchaseOrderLine(
        partId: 'part-1',
        description: 'Screen',
        quantity: 3,
        unitCostMinor: 1250,
        receivedQuantity: 3,
      );
      expect(line.remainingQuantity, 0);
      expect(line.isFullyReceived, isTrue);
      expect(line.isPartiallyReceived, isFalse);
    });

    test('round-trips line data', () {
      const line = PurchaseOrderLine(
        partId: 'part-2',
        description: 'Battery',
        quantity: 2,
        unitCostMinor: 990,
      );
      expect(PurchaseOrderLine.fromJson(line.toJson()).lineTotalMinor, 1980);
      expect(PurchaseOrderLine.fromJson(line.toJson()).remainingQuantity, 2);
    });
  });

  group('PurchaseOrder receiving summary', () {
    test('aggregates received and remaining quantities across lines', () {
      final order = PurchaseOrder(
        id: 'order-1',
        supplierId: 'supplier-1',
        status: PurchaseOrderStatus.partiallyReceived,
        createdAt: DateTime.utc(2026, 12, 6),
        lines: const [
          PurchaseOrderLine(
            partId: 'part-1',
            description: 'Screen',
            quantity: 5,
            unitCostMinor: 1000,
            receivedQuantity: 2,
          ),
          PurchaseOrderLine(
            partId: 'part-2',
            description: 'Battery',
            quantity: 3,
            unitCostMinor: 500,
            receivedQuantity: 1,
          ),
        ],
      );

      expect(order.totalOrderedUnits, 8);
      expect(order.totalReceivedUnits, 3);
      expect(order.totalRemainingUnits, 5);
      expect(order.isPartiallyReceived, isTrue);
      expect(order.isFullyReceived, isFalse);
    });

    test('does not mark an empty order as fully received', () {
      final order = PurchaseOrder(
        id: 'order-2',
        supplierId: 'supplier-1',
        status: PurchaseOrderStatus.draft,
        createdAt: DateTime.utc(2026, 12, 6),
        lines: const [],
      );
      expect(order.isFullyReceived, isFalse);
      expect(order.isPartiallyReceived, isFalse);
    });
  });
}
