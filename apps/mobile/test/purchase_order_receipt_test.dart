import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/commerce/commerce_models.dart';

void main() {
  group('PurchaseOrderLine receipt progress', () {
    test('reports remaining units for an unreceived line', () {
      const line = PurchaseOrderLine(
        partId: 'part-1',
        description: 'Display',
        quantity: 4,
        unitCostMinor: 2500,
      );

      expect(line.remainingQuantity, 4);
      expect(line.isPartiallyReceived, isFalse);
      expect(line.isFullyReceived, isFalse);
    });

    test('reports partial receipt progress', () {
      const line = PurchaseOrderLine(
        partId: 'part-2',
        description: 'Battery',
        quantity: 5,
        unitCostMinor: 1000,
        receivedQuantity: 2,
      );

      expect(line.remainingQuantity, 3);
      expect(line.isPartiallyReceived, isTrue);
      expect(line.isFullyReceived, isFalse);
    });

    test('reports complete receipt progress', () {
      const line = PurchaseOrderLine(
        partId: 'part-3',
        description: 'Cable',
        quantity: 2,
        unitCostMinor: 500,
        receivedQuantity: 2,
      );

      expect(line.remainingQuantity, 0);
      expect(line.isPartiallyReceived, isFalse);
      expect(line.isFullyReceived, isTrue);
    });
  });

  group('PurchaseOrder receipt summary', () {
    test('aggregates ordered, received, remaining and totals', () {
      final order = PurchaseOrder(
        id: 'po-1',
        supplierId: 'supplier-1',
        status: PurchaseOrderStatus.partiallyReceived,
        createdAt: DateTime.utc(2026, 12, 6),
        lines: const [
          PurchaseOrderLine(
            partId: 'part-1',
            description: 'Display',
            quantity: 3,
            unitCostMinor: 2000,
            receivedQuantity: 1,
          ),
          PurchaseOrderLine(
            partId: 'part-2',
            description: 'Battery',
            quantity: 2,
            unitCostMinor: 1500,
            receivedQuantity: 2,
          ),
        ],
      );

      expect(order.totalOrderedUnits, 5);
      expect(order.totalReceivedUnits, 3);
      expect(order.totalRemainingUnits, 2);
      expect(order.totalMinor, 9000);
      expect(order.isPartiallyReceived, isTrue);
      expect(order.isFullyReceived, isFalse);
    });

    test('does not call an empty order fully received', () {
      final order = PurchaseOrder(
        id: 'po-empty',
        supplierId: 'supplier-1',
        status: PurchaseOrderStatus.draft,
        createdAt: DateTime.utc(2026, 12, 6),
        lines: const [],
      );

      expect(order.isFullyReceived, isFalse);
      expect(order.isPartiallyReceived, isFalse);
      expect(order.totalRemainingUnits, 0);
    });
  });
}
