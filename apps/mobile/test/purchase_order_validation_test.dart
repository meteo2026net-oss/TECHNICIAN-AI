import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/commerce/commerce_models.dart';

void main() {
  PurchaseOrderLine line({
    int quantity = 4,
    int unitCostMinor = 250,
    int receivedQuantity = 0,
  }) => PurchaseOrderLine(
        partId: 'part-1',
        description: 'Replacement part',
        quantity: quantity,
        unitCostMinor: unitCostMinor,
        receivedQuantity: receivedQuantity,
      );

  test('calculates valid line totals and remaining quantity', () {
    final item = line(quantity: 4, unitCostMinor: 250, receivedQuantity: 1);
    expect(item.lineTotalMinor, 1000);
    expect(item.remainingQuantity, 3);
  });

  test('rejects zero or negative ordered quantities', () {
    expect(() => line(quantity: 0).lineTotalMinor, throwsArgumentError);
    expect(() => line(quantity: -1).lineTotalMinor, throwsArgumentError);
  });

  test('rejects negative unit costs', () {
    expect(() => line(unitCostMinor: -1).lineTotalMinor, throwsArgumentError);
  });

  test('rejects received quantity outside ordered quantity', () {
    expect(() => line(receivedQuantity: -1).remainingQuantity, throwsArgumentError);
    expect(() => line(receivedQuantity: 5).remainingQuantity, throwsArgumentError);
  });

  test('rejects multiplication that exceeds signed 64-bit range', () {
    expect(
      () => line(quantity: 3, unitCostMinor: 0x4000000000000000).lineTotalMinor,
      throwsArgumentError,
    );
  });

  test('purchase order receipt validates every line before changing state', () {
    final order = PurchaseOrder(
      id: 'po-1',
      supplierId: 'supplier-1',
      status: PurchaseOrderStatus.submitted,
      createdAt: DateTime.utc(2026, 12, 6),
      lines: [line(), line(quantity: -2)],
    );
    expect(
      () => order.recordReceipt(partId: 'part-1', quantity: 1),
      throwsArgumentError,
    );
  });

  test('purchase order total uses validated line amounts', () {
    final order = PurchaseOrder(
      id: 'po-2',
      supplierId: 'supplier-1',
      status: PurchaseOrderStatus.draft,
      createdAt: DateTime.utc(2026, 12, 6),
      lines: [line(quantity: 2, unitCostMinor: 300), line(quantity: 3, unitCostMinor: 100)],
    );
    expect(order.totalMinor, 900);
  });
}
