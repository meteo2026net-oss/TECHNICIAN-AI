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

  group('PurchaseOrder.recordReceipt', () {
    PurchaseOrder order({
      String status = PurchaseOrderStatus.submitted,
      int received = 0,
    }) =>
        PurchaseOrder(
          id: 'po-receive',
          supplierId: 'supplier-1',
          status: status,
          createdAt: DateTime.utc(2026, 12, 6),
          lines: [
            PurchaseOrderLine(
              partId: 'screen',
              description: 'Screen',
              quantity: 5,
              unitCostMinor: 2000,
              receivedQuantity: received,
            ),
            const PurchaseOrderLine(
              partId: 'battery',
              description: 'Battery',
              quantity: 2,
              unitCostMinor: 1000,
            ),
          ],
        );

    test('records partial receipt and advances order status', () {
      final updated = order().recordReceipt(partId: 'screen', quantity: 2);
      expect(updated.status, PurchaseOrderStatus.partiallyReceived);
      expect(updated.lines.first.receivedQuantity, 2);
      expect(updated.totalRemainingUnits, 5);
      expect(order().lines.first.receivedQuantity, 0);
    });

    test('marks order received only after every line is complete', () {
      final partially = order().recordReceipt(partId: 'screen', quantity: 5);
      expect(partially.status, PurchaseOrderStatus.partiallyReceived);
      final complete = partially.recordReceipt(partId: 'battery', quantity: 2);
      expect(complete.status, PurchaseOrderStatus.received);
      expect(complete.isFullyReceived, isTrue);
    });

    test('rejects unknown and ambiguous part identifiers', () {
      expect(
        () => order().recordReceipt(partId: 'missing', quantity: 1),
        throwsArgumentError,
      );
      final ambiguous = PurchaseOrder(
        id: 'po-ambiguous',
        supplierId: 'supplier-1',
        status: PurchaseOrderStatus.submitted,
        createdAt: DateTime.utc(2026, 12, 6),
        lines: const [
          PurchaseOrderLine(partId: 'same', description: 'A', quantity: 1, unitCostMinor: 1),
          PurchaseOrderLine(partId: 'same', description: 'B', quantity: 1, unitCostMinor: 1),
        ],
      );
      expect(
        () => ambiguous.recordReceipt(partId: 'same', quantity: 1),
        throwsArgumentError,
      );
    });

    test('rejects receipt beyond remaining quantity and invalid order states', () {
      expect(
        () => order(received: 4).recordReceipt(partId: 'screen', quantity: 2),
        throwsArgumentError,
      );
      expect(
        () => order(status: PurchaseOrderStatus.draft)
            .recordReceipt(partId: 'screen', quantity: 1),
        throwsStateError,
      );
      expect(
        () => order(status: PurchaseOrderStatus.cancelled)
            .recordReceipt(partId: 'screen', quantity: 1),
        throwsStateError,
      );
    });
  });

}
