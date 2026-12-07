import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/workshop/workshop_models.dart';

void main() {
  group('WorkshopCustomer', () {
    test('parses a customer row', () {
      final customer = WorkshopCustomer.fromJson({
        'id': 'customer-1',
        'owner_id': 'owner-1',
        'name': 'Test customer',
        'phone': '123',
        'email': null,
        'notes': null,
      });

      expect(customer.id, 'customer-1');
      expect(customer.ownerId, 'owner-1');
      expect(customer.name, 'Test customer');
      expect(customer.phone, '123');
    });
  });

  group('CustomerDevice', () {
    test('parses bounded device fields', () {
      final device = CustomerDevice.fromJson({
        'id': 'device-1',
        'owner_id': 'owner-1',
        'customer_id': 'customer-1',
        'device_type': 'Laptop',
        'brand': 'Brand',
        'model': 'Model',
        'serial_number': null,
        'notes': null,
      });
      expect(device.deviceType, 'Laptop');
      expect(device.customerId, 'customer-1');
    });

    test('rejects missing and oversized required fields', () {
      final base = <String, dynamic>{
        'id': 'device-1',
        'owner_id': 'owner-1',
        'customer_id': 'customer-1',
        'device_type': 'Laptop',
        'brand': 'Brand',
        'model': 'Model',
        'serial_number': null,
        'notes': null,
      };
      expect(
        () => CustomerDevice.fromJson({...base, 'brand': ' '}),
        throwsFormatException,
      );
      expect(
        () => CustomerDevice.fromJson({...base, 'model': 'x' * 121}),
        throwsFormatException,
      );
      expect(
        () => CustomerDevice.fromJson({...base, 'serial_number': 'x' * 161}),
        throwsFormatException,
      );
    });
  });

  group('WorkshopCustomer response validation', () {
    test('rejects invalid contact values and oversized notes', () {
      final base = <String, dynamic>{
        'id': 'customer-1',
        'owner_id': 'owner-1',
        'name': 'Customer',
        'phone': null,
        'email': null,
        'notes': null,
      };
      expect(
        () => WorkshopCustomer.fromJson({...base, 'email': 'not-an-email'}),
        throwsFormatException,
      );
      expect(
        () => WorkshopCustomer.fromJson({...base, 'phone': 'x' * 41}),
        throwsFormatException,
      );
      expect(
        () => WorkshopCustomer.fromJson({...base, 'notes': 'x' * 2001}),
        throwsFormatException,
      );
    });
  });

  group('InventoryMovement response validation', () {
    test('rejects invalid date and oversized work-order reference', () {
      final base = <String, dynamic>{
        'id': 'movement-1',
        'part_id': 'part-1',
        'movement_type': 'in',
        'quantity': 2,
        'created_at': '2026-12-06T10:00:00Z',
        'note': null,
        'work_order_id': null,
      };
      expect(
        () => InventoryMovement.fromJson({...base, 'created_at': 'not-a-date'}),
        throwsFormatException,
      );
      expect(
        () => InventoryMovement.fromJson({...base, 'work_order_id': 'x' * 65}),
        throwsFormatException,
      );
    });
  });

  group('WorkOrderStatus.matchesFilter', () {
    const active = WorkOrder(
      id: 'wo-1',
      ownerId: 'owner-1',
      customerId: 'customer-1',
      title: 'Screen repair',
      status: WorkOrderStatus.inProgress,
    );
    const delivered = WorkOrder(
      id: 'wo-2',
      ownerId: 'owner-1',
      customerId: 'customer-1',
      title: 'Completed repair',
      status: WorkOrderStatus.delivered,
    );

    test('all includes every status', () {
      expect(WorkOrderStatus.matchesFilter(active, 'all'), isTrue);
      expect(WorkOrderStatus.matchesFilter(delivered, 'all'), isTrue);
    });

    test('specific status includes only matching work orders', () {
      expect(
        WorkOrderStatus.matchesFilter(active, WorkOrderStatus.inProgress),
        isTrue,
      );
      expect(
        WorkOrderStatus.matchesFilter(delivered, WorkOrderStatus.inProgress),
        isFalse,
      );
    });
  });

  group('WorkOrderStatus', () {

    test('identifies only canonical workflow states', () {
      for (final status in [
        WorkOrderStatus.received,
        WorkOrderStatus.diagnosing,
        WorkOrderStatus.awaitingApproval,
        WorkOrderStatus.awaitingPart,
        WorkOrderStatus.inProgress,
        WorkOrderStatus.ready,
        WorkOrderStatus.delivered,
        WorkOrderStatus.cancelled,
      ]) {
        expect(WorkOrderStatus.isKnown(status), isTrue);
      }
      expect(WorkOrderStatus.isKnown('unknown'), isFalse);
      expect(WorkOrderStatus.isKnown('READY'), isFalse);
    });

    test('allows valid forward and return transitions', () {
      expect(WorkOrderStatus.canTransition('received', 'diagnosing'), isTrue);
      expect(WorkOrderStatus.canTransition('ready', 'in_progress'), isTrue);
      expect(WorkOrderStatus.canTransition('ready', 'delivered'), isTrue);
      expect(WorkOrderStatus.labelAr('awaiting_part'), 'بانتظار قطعة');
    });


    test('rejects unknown states and no-op transitions', () {
      expect(WorkOrderStatus.canTransition('unknown', 'diagnosing'), isFalse);
      expect(WorkOrderStatus.canTransition('received', 'unknown'), isFalse);
      expect(WorkOrderStatus.canTransition('received', 'received'), isFalse);
      expect(WorkOrderStatus.labelAr('future_status'), 'future_status');
    });

    test('offers only the current state and permitted next states', () {
      expect(
        WorkOrderStatus.choicesFrom('received').toSet(),
        {'received', 'diagnosing', 'cancelled'},
      );
      expect(
        WorkOrderStatus.choicesFrom('delivered'),
        ['delivered'],
      );
      expect(
        WorkOrderStatus.choicesFrom('unknown'),
        ['unknown'],
      );
    });

    test('returns immutable status choices', () {
      final choices = WorkOrderStatus.choicesFrom('received');
      expect(() => choices.add('delivered'), throwsUnsupportedError);
    });

    test('keeps delivered and cancelled states terminal', () {
      for (final terminal in ['delivered', 'cancelled']) {
        for (final candidate in [
          'received',
          'diagnosing',
          'awaiting_approval',
          'awaiting_part',
          'in_progress',
          'ready',
          'delivered',
          'cancelled',
        ]) {
          expect(
            WorkOrderStatus.canTransition(terminal, candidate),
            isFalse,
            reason: '$terminal must not transition to $candidate',
          );
        }
      }
    });

    test('identifies delivered and cancelled as terminal states', () {
      expect(WorkOrderStatus.isTerminal(WorkOrderStatus.delivered), isTrue);
      expect(WorkOrderStatus.isTerminal(WorkOrderStatus.cancelled), isTrue);
      expect(WorkOrderStatus.isTerminal(WorkOrderStatus.received), isFalse);
      expect(WorkOrderStatus.isTerminal(WorkOrderStatus.inProgress), isFalse);
    });

    test('prevents skipping diagnosis and reopening terminal states', () {
      expect(WorkOrderStatus.canTransition('received', 'ready'), isFalse);
      expect(WorkOrderStatus.canTransition('delivered', 'in_progress'), isFalse);
      expect(WorkOrderStatus.canTransition('cancelled', 'received'), isFalse);
    });
  });

  group('WorkOrder', () {
    test('parses a work order row', () {
      final order = WorkOrder.fromJson({
        'id': 'order-1',
        'owner_id': 'owner-1',
        'customer_id': 'customer-1',
        'device_id': 'device-1',
        'title': 'Device inspection',
        'status': 'received',
        'description': 'Initial intake',
      });

      expect(order.customerId, 'customer-1');
      expect(order.deviceId, 'device-1');
      expect(order.status, 'received');
    });

    test('rejects unknown status and oversized server fields', () {
      final base = <String, dynamic>{
        'id': 'order-1',
        'owner_id': 'owner-1',
        'customer_id': 'customer-1',
        'device_id': null,
        'title': 'Repair',
        'status': 'received',
        'description': null,
      };
      expect(
        () => WorkOrder.fromJson({...base, 'status': 'mystery'}),
        throwsFormatException,
      );
      expect(
        () => WorkOrder.fromJson({...base, 'title': 'x' * 181}),
        throwsFormatException,
      );
      expect(
        () => WorkOrder.fromJson({...base, 'description': 'x' * 2001}),
        throwsFormatException,
      );
    });

    test('supports legacy work orders without a linked device', () {
      final order = WorkOrder.fromJson({
        'id': 'order-legacy',
        'owner_id': 'owner-1',
        'customer_id': 'customer-1',
        'device_id': null,
        'title': 'Legacy repair',
        'status': 'received',
        'description': null,
      });
      expect(order.deviceId, isNull);
    });

    test('serializes only editable work order fields', () {
      const order = WorkOrder(
        id: 'server-id',
        ownerId: 'server-owner',
        customerId: 'customer-1',
        title: 'Repair request',
        status: 'received',
        deviceId: 'device-1',
      );

      expect(order.toInsertJson(), {
        'customer_id': 'customer-1',
        'device_id': 'device-1',
        'title': 'Repair request',
        'description': null,
      });
      expect(order.toInsertJson().containsKey('owner_id'), isFalse);
      expect(order.toInsertJson().containsKey('id'), isFalse);
    });
  });

  group('WorkOrderStatusEvent', () {
    test('parses an immutable status history entry', () {
      final event = WorkOrderStatusEvent.fromJson({
        'id': 'history-1',
        'old_status': 'diagnosing',
        'new_status': 'in_progress',
        'changed_at': '2026-12-06T00:00:00.000Z',
        'changed_by': 'user-1',
      });

      expect(event.oldStatus, 'diagnosing');
      expect(event.newStatus, 'in_progress');
      expect(event.changedAt.isUtc, isTrue);
      expect(event.changedBy, 'user-1');
    });
  });

  group('WorkOrderStatusEvent validation', () {
    final valid = {
      'id': 'event-1',
      'old_status': WorkOrderStatus.received,
      'new_status': WorkOrderStatus.diagnosing,
      'changed_at': '2026-12-07T10:30:00.000Z',
      'changed_by': 'user-1',
    };

    test('parses a valid allowed status transition', () {
      final event = WorkOrderStatusEvent.fromJson(valid);
      expect(event.oldStatus, WorkOrderStatus.received);
      expect(event.newStatus, WorkOrderStatus.diagnosing);
      expect(event.changedAt.isUtc, isTrue);
    });

    test('rejects unknown and impossible status transitions', () {
      expect(
        () => WorkOrderStatusEvent.fromJson({...valid, 'new_status': 'unknown'}),
        throwsFormatException,
      );
      expect(
        () => WorkOrderStatusEvent.fromJson({
          ...valid,
          'old_status': WorkOrderStatus.delivered,
          'new_status': WorkOrderStatus.received,
        }),
        throwsFormatException,
      );
    });

    test('rejects malformed timestamps and non-text audit fields', () {
      expect(
        () => WorkOrderStatusEvent.fromJson({...valid, 'changed_at': 'not-a-date'}),
        throwsFormatException,
      );
      expect(
        () => WorkOrderStatusEvent.fromJson({...valid, 'changed_by': 42}),
        throwsFormatException,
      );
    });

    test('rejects no-op transitions and oversized audit identifiers', () {
      expect(
        () => WorkOrderStatusEvent.fromJson({
          ...valid,
          'old_status': WorkOrderStatus.inProgress,
          'new_status': WorkOrderStatus.inProgress,
        }),
        throwsFormatException,
      );
      expect(
        () => WorkOrderStatusEvent.fromJson({...valid, 'id': 'x' * 65}),
        throwsFormatException,
      );
      expect(
        () => WorkOrderStatusEvent.fromJson({...valid, 'changed_by': 'x' * 65}),
        throwsFormatException,
      );
    });
  });

  group('InventoryPart', () {
    test('parses stock quantities and reorder level', () {
      final part = InventoryPart.fromJson({
        'id': 'part-1',
        'owner_id': 'owner-1',
        'name': 'Generic component',
        'quantity': 8,
        'reorder_level': 3,
        'sku': 'GEN-001',
      });

      expect(part.quantity, 8);
      expect(part.reorderLevel, 3);
      expect(part.sku, 'GEN-001');
    });

    test('rejects invalid stock and reorder values from the backend', () {
      final base = {
        'id': 'part-2',
        'owner_id': 'owner-1',
        'name': 'Generic component',
        'quantity': 4,
        'reorder_level': 2,
        'sku': null,
      };
      for (final invalid in [-1, 2147483648, 1.5, '4']) {
        expect(
          () => InventoryPart.fromJson({...base, 'quantity': invalid}),
          throwsFormatException,
        );
      }
      for (final invalid in [-1, 2147483648, 1.5]) {
        expect(
          () => InventoryPart.fromJson({...base, 'reorder_level': invalid}),
          throwsFormatException,
        );
      }
      expect(
        () => InventoryPart.fromJson({...base, 'name': '   '}),
        throwsFormatException,
      );
      expect(
        () => InventoryPart.fromJson({...base, 'name': 'x' * 181}),
        throwsFormatException,
      );
      expect(
        () => InventoryPart.fromJson({...base, 'id': 42}),
        throwsFormatException,
      );
      expect(
        () => InventoryPart.fromJson({...base, 'owner_id': null}),
        throwsFormatException,
      );
      expect(
        () => InventoryPart.fromJson({...base, 'sku': 42}),
        throwsFormatException,
      );
      expect(
        () => InventoryPart.fromJson({...base, 'sku': 'x' * 101}),
        throwsFormatException,
      );
    });
  });

group('CustomerDevice', () {
    test('parses customer-owned equipment', () {
      final device = CustomerDevice.fromJson({
        'id': 'device-1',
        'owner_id': 'owner-1',
        'customer_id': 'customer-1',
        'device_type': 'Laptop',
        'brand': 'Example',
        'model': 'Model X',
        'serial_number': 'SN-001',
        'notes': null,
      });

      expect(device.customerId, 'customer-1');
      expect(device.brand, 'Example');
      expect(device.model, 'Model X');
      expect(device.serialNumber, 'SN-001');
    });

    test('serializes only editable device fields', () {
      const device = CustomerDevice(
        id: 'server-device',
        ownerId: 'server-owner',
        customerId: 'customer-1',
        deviceType: 'Phone',
        brand: 'Example',
        model: 'Model Y',
        serialNumber: 'SN-002',
      );

      expect(device.toInsertJson(), {
        'customer_id': 'customer-1',
        'device_type': 'Phone',
        'brand': 'Example',
        'model': 'Model Y',
        'serial_number': 'SN-002',
        'notes': null,
      });
      expect(device.toInsertJson().containsKey('owner_id'), isFalse);
      expect(device.toInsertJson().containsKey('id'), isFalse);
    });
  });
  group('InventoryPart stock warnings', () {
    InventoryPart part(int quantity, int reorderLevel) => InventoryPart(
          id: 'part-1',
          ownerId: 'owner-1',
          name: 'Part',
          quantity: quantity,
          reorderLevel: reorderLevel,
        );

    test('marks zero stock as both low and out of stock', () {
      expect(part(0, 0).isLowStock, isTrue);
      expect(part(0, 0).isOutOfStock, isTrue);
    });

    test('marks stock at reorder threshold as low', () {
      expect(part(3, 3).isLowStock, isTrue);
      expect(part(3, 3).isOutOfStock, isFalse);
    });

    test('does not warn when stock is above reorder threshold', () {
      expect(part(4, 3).isLowStock, isFalse);
      expect(part(4, 3).isOutOfStock, isFalse);
    });
  });

  group('InventoryMovement', () {
    test('parses immutable stock movement details', () {
      final movement = InventoryMovement.fromJson({
        'id': 'movement-1',
        'part_id': 'part-1',
        'movement_type': 'out',
        'quantity': 2,
        'created_at': '2026-12-06T00:00:00.000Z',
        'note': 'Used on a work order',
      });

      expect(movement.partId, 'part-1');
      expect(movement.movementType, 'out');
      expect(movement.quantity, 2);
      expect(movement.createdAt.isUtc, isTrue);
      expect(movement.note, 'Used on a work order');
    });
  });


  group('WorkshopDashboardMetrics', () {
    test('counts active work, delivery readiness and stock alerts', () {
      final metrics = WorkshopDashboardMetrics.from(
        workOrders: const [
          WorkOrder(id: '1', ownerId: 'o', customerId: 'c', title: 'A', status: WorkOrderStatus.received),
          WorkOrder(id: '2', ownerId: 'o', customerId: 'c', title: 'B', status: WorkOrderStatus.awaitingPart),
          WorkOrder(id: '3', ownerId: 'o', customerId: 'c', title: 'C', status: WorkOrderStatus.ready),
          WorkOrder(id: '4', ownerId: 'o', customerId: 'c', title: 'D', status: WorkOrderStatus.delivered),
          WorkOrder(id: '5', ownerId: 'o', customerId: 'c', title: 'E', status: WorkOrderStatus.cancelled),
        ],
        inventory: const [
          InventoryPart(id: 'p1', ownerId: 'o', name: 'A', quantity: 0, reorderLevel: 2),
          InventoryPart(id: 'p2', ownerId: 'o', name: 'B', quantity: 2, reorderLevel: 2),
          InventoryPart(id: 'p3', ownerId: 'o', name: 'C', quantity: 5, reorderLevel: 2),
        ],
      );

      expect(metrics.openWorkOrders, 3);
      expect(metrics.receivedWorkOrders, 1);
      expect(metrics.diagnosingWorkOrders, 0);
      expect(metrics.awaitingApprovalWorkOrders, 0);
      expect(metrics.inProgressWorkOrders, 0);
      expect(metrics.waitingForParts, 1);
      expect(metrics.readyForDelivery, 1);
      expect(metrics.lowStockParts, 2);
      expect(metrics.outOfStockParts, 1);
    });

    test('returns zero counters for empty collections', () {
      final metrics = WorkshopDashboardMetrics.from(
        workOrders: const [],
        inventory: const [],
      );
      expect(metrics.openWorkOrders, 0);
      expect(metrics.waitingForParts, 0);
      expect(metrics.readyForDelivery, 0);
      expect(metrics.lowStockParts, 0);
      expect(metrics.outOfStockParts, 0);
    });
  });


  group('InventoryMovement', () {
    test('parses a stock issue linked to a repair order', () {
      final movement = InventoryMovement.fromJson({
        'id': 'movement-1',
        'part_id': 'part-1',
        'movement_type': 'out',
        'quantity': 2,
        'created_at': '2026-12-06T10:00:00.000Z',
        'note': 'Work order repair',
        'work_order_id': 'order-1',
      });
      expect(movement.movementType, 'out');
      expect(movement.quantity, 2);
      expect(movement.workOrderId, 'order-1');
    });

    test('supports historical movements without a work order link', () {
      final movement = InventoryMovement.fromJson({
        'id': 'movement-2',
        'part_id': 'part-1',
        'movement_type': 'in',
        'quantity': 5,
        'created_at': '2026-12-06T10:00:00.000Z',
        'note': null,
        'work_order_id': null,
      });
      expect(movement.workOrderId, isNull);
    });

    test('rejects unknown movement types and invalid quantities', () {
      final base = {
        'id': 'movement-3',
        'part_id': 'part-1',
        'movement_type': 'in',
        'quantity': 1,
        'created_at': '2026-12-06T10:00:00.000Z',
        'note': null,
        'work_order_id': null,
      };
      expect(
        () => InventoryMovement.fromJson({...base, 'movement_type': 'transfer'}),
        throwsFormatException,
      );
      expect(
        () => InventoryMovement.fromJson({...base, 'quantity': 0}),
        throwsFormatException,
      );
      expect(
        () => InventoryMovement.fromJson({...base, 'quantity': -1}),
        throwsFormatException,
      );
      expect(
        () => InventoryMovement.fromJson({...base, 'quantity': 2147483648}),
        throwsFormatException,
      );
      expect(
        () => InventoryMovement.fromJson({...base, 'quantity': 1.5}),
        throwsFormatException,
      );
    });

    test('rejects overlong notes and malformed work-order references', () {
      final base = {
        'id': 'movement-4',
        'part_id': 'part-1',
        'movement_type': 'out',
        'quantity': 1,
        'created_at': '2026-12-06T10:00:00.000Z',
        'note': null,
        'work_order_id': null,
      };
      expect(
        () => InventoryMovement.fromJson({...base, 'note': 'x' * 501}),
        throwsFormatException,
      );
      expect(
        () => InventoryMovement.fromJson({...base, 'work_order_id': 42}),
        throwsFormatException,
      );
    });
  });

}
