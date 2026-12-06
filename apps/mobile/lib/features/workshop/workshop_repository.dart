import 'package:supabase_flutter/supabase_flutter.dart';

import 'workshop_models.dart';

class WorkshopRepository {
  WorkshopRepository(this._client);

  final SupabaseClient _client;

  String _requiredText(String value, String field, {int maxLength = 180}) {
    final normalized = value.trim();
    if (normalized.isEmpty || normalized.length > maxLength) {
      throw ArgumentError.value(value, field, 'القيمة مطلوبة ويجب ألا تتجاوز $maxLength محرفاً.');
    }
    return normalized;
  }

  String? _optionalText(String? value, {int maxLength = 2000}) {
    final normalized = value?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    if (normalized.length > maxLength) {
      throw ArgumentError.value(value, 'value', 'النص أطول من الحد المسموح.');
    }
    return normalized;
  }

  String get _ownerId {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw const AuthException('يجب تسجيل الدخول أولاً.');
    }
    return id;
  }

  Future<List<WorkshopCustomer>> listCustomers() async {
    final rows = await _client
        .from('customers')
        .select()
        .eq('owner_id', _ownerId)
        .order('created_at', ascending: false);
    return rows.map(WorkshopCustomer.fromJson).toList();
  }

  Future<WorkshopCustomer> createCustomer({
    required String name,
    String? phone,
    String? email,
    String? notes,
  }) async {
    final row = await _client
        .from('customers')
        .insert({
          'owner_id': _ownerId,
          'name': _requiredText(name, 'name', maxLength: 160),
          'phone': _optionalText(phone, maxLength: 40),
          'email': _optionalText(email, maxLength: 254),
          'notes': _optionalText(notes),
        })
        .select()
        .single();
    return WorkshopCustomer.fromJson(row);
  }

  Future<List<CustomerDevice>> listDevices() async {
    final rows = await _client
        .from('customer_devices')
        .select()
        .eq('owner_id', _ownerId)
        .order('created_at', ascending: false);
    return rows.map(CustomerDevice.fromJson).toList();
  }

  Future<CustomerDevice> createDevice({
    required String customerId,
    required String deviceType,
    required String brand,
    required String model,
    String? serialNumber,
    String? notes,
  }) async {
    final row = await _client
        .from('customer_devices')
        .insert({
          'owner_id': _ownerId,
          'customer_id': customerId,
          'device_type': _requiredText(deviceType, 'deviceType', maxLength: 100),
          'brand': _requiredText(brand, 'brand', maxLength: 100),
          'model': _requiredText(model, 'model', maxLength: 120),
          'serial_number': _optionalText(serialNumber, maxLength: 160),
          'notes': _optionalText(notes),
        })
        .select()
        .single();
    return CustomerDevice.fromJson(row);
  }

  Future<List<WorkOrder>> listWorkOrders() async {
    final rows = await _client
        .from('work_orders')
        .select()
        .eq('owner_id', _ownerId)
        .order('created_at', ascending: false);
    return rows.map(WorkOrder.fromJson).toList();
  }

  Future<WorkOrder> createWorkOrder({
    required String customerId,
    required String title,
    String? description,
  }) async {
    final row = await _client
        .from('work_orders')
        .insert({
          'owner_id': _ownerId,
          'customer_id': customerId,
          'title': _requiredText(title, 'title'),
          'description': _optionalText(description),
        })
        .select()
        .single();
    return WorkOrder.fromJson(row);
  }

  Future<void> updateWorkOrderStatus({
    required String workOrderId,
    required String status,
  }) async {
    final currentRows = await _client
        .from('work_orders')
        .select('status')
        .eq('id', workOrderId)
        .eq('owner_id', _ownerId)
        .single();
    final currentStatus = currentRows['status'] as String;
    if (!WorkOrderStatus.canTransition(currentStatus, status)) {
      throw ArgumentError.value(
        status, 'status', 'انتقال حالة أمر الصيانة غير مسموح');
    }
    await _client.rpc('transition_work_order_status', params: {
      'p_work_order_id': workOrderId,
      'p_new_status': status,
    });
  }

  Future<List<WorkOrderStatusEvent>> listWorkOrderStatusHistory(
    String workOrderId,
  ) async {
    final rows = await _client
        .from('work_order_status_history')
        .select('id, old_status, new_status, changed_at, changed_by')
        .eq('work_order_id', workOrderId)
        .eq('owner_id', _ownerId)
        .order('changed_at', ascending: false);
    return rows.map(WorkOrderStatusEvent.fromJson).toList();
  }

  Future<List<InventoryPart>> listInventory() async {
    final rows = await _client
        .from('parts_inventory')
        .select()
        .eq('owner_id', _ownerId)
        .order('name', ascending: true);
    return rows.map(InventoryPart.fromJson).toList();
  }

  Future<List<InventoryMovement>> listInventoryMovements(String partId) async {
    final rows = await _client
        .from('inventory_movements')
        .select()
        .eq('owner_id', _ownerId)
        .eq('part_id', partId)
        .order('created_at', ascending: false);
    return rows.map(InventoryMovement.fromJson).toList();
  }

  Future<void> recordInventoryMovement({
    required String partId,
    required String movementType,
    required int quantity,
    String? note,
  }) async {
    if (movementType != 'in' && movementType != 'out') {
      throw ArgumentError.value(movementType, 'movementType');
    }
    if (quantity <= 0) {
      throw ArgumentError.value(quantity, 'quantity');
    }
    await _client.rpc('record_inventory_movement', params: {
      'p_part_id': partId,
      'p_movement_type': movementType,
      'p_quantity': quantity,
      'p_note': _optionalText(note),
    });
  }

  Future<InventoryPart> createInventoryPart({
    required String name,
    required int quantity,
    required int reorderLevel,
    String? sku,
  }) async {
    if (quantity < 0 || reorderLevel < 0) {
      throw ArgumentError('الكميات لا يمكن أن تكون سالبة.');
    }
    final createdId = await _client.rpc(
      'create_inventory_part',
      params: {
        'p_name': _requiredText(name, 'name'),
        'p_quantity': quantity,
        'p_reorder_level': reorderLevel,
        'p_sku': _optionalText(sku, maxLength: 80),
      },
    ) as String;
    final row = await _client
        .from('parts_inventory')
        .select()
        .eq('id', createdId)
        .eq('owner_id', _ownerId)
        .single();
    return InventoryPart.fromJson(row);
  }
}
