import 'package:supabase_flutter/supabase_flutter.dart';

import 'workshop_models.dart';
import 'workshop_input_validator.dart';
import '../organizations/organization_scope.dart';

class WorkshopRepository {
  WorkshopRepository(this._client, {this.scope});

  final SupabaseClient _client;
  final OrganizationOperationalScope? scope;

  Map<String, dynamic> _withScope(Map<String, dynamic> values) {
    final active = scope;
    if (active == null) return values;
    return {
      ...values,
      'organization_id': active.organizationId,
      'branch_id': active.branchId,
    };
  }

  String get _ownerId {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw const AuthException('يجب تسجيل الدخول أولاً.');
    }
    return id;
  }

  Future<List<WorkshopCustomer>> listCustomers() async {
    var query = _client.from('customers').select();
    final active = scope;
    if (active != null) {
      query = query
          .eq('organization_id', active.organizationId)
          .eq('branch_id', active.branchId);
    } else {
      query = query.eq('owner_id', _ownerId);
    }
    final rows = await query.order('created_at', ascending: false)
        .limit(500);
    return rows.map(WorkshopCustomer.fromJson).toList();
  }

  Future<WorkshopCustomer> createCustomer({
    required String name,
    String? phone,
    String? email,
    String? notes,
  }) async {
    final validatedName =
        WorkshopInputValidator.requiredText(name, 'name', maxLength: 160);
    final validatedPhone = WorkshopInputValidator.optionalText(phone, maxLength: 40);
    final validatedEmail = WorkshopInputValidator.optionalEmail(email);
    final validatedNotes = WorkshopInputValidator.optionalText(notes);
    final ownerId = _ownerId;
    final row = await _client
        .from('customers')
        .insert(_withScope({
          'owner_id': ownerId,
          'name': validatedName,
          'phone': validatedPhone,
          'email': validatedEmail,
          'notes': validatedNotes,
        }))
        .select()
        .single();
    return WorkshopCustomer.fromJson(row);
  }

  Future<WorkshopCustomer> updateCustomer({
    required String customerId,
    required String name,
    String? phone,
    String? email,
    String? notes,
  }) async {
    final validatedCustomerId = WorkshopInputValidator.uuid(customerId, 'customerId');
    final validatedName =
        WorkshopInputValidator.requiredText(name, 'name', maxLength: 160);
    final validatedPhone = WorkshopInputValidator.optionalText(phone, maxLength: 40);
    final validatedEmail = WorkshopInputValidator.optionalEmail(email);
    final validatedNotes = WorkshopInputValidator.optionalText(notes);
    final ownerId = _ownerId;
    var query = _client.from('customers').update({
      'name': validatedName,
      'phone': validatedPhone,
      'email': validatedEmail,
      'notes': validatedNotes,
    }).eq('id', validatedCustomerId);
    final active = scope;
    if (active != null) {
      query = query
          .eq('organization_id', active.organizationId)
          .eq('branch_id', active.branchId);
    } else {
      query = query.eq('owner_id', ownerId);
    }
    final row = await query.select().single();
    return WorkshopCustomer.fromJson(row);
  }

  Future<List<CustomerDevice>> listDevices() async {
    var query = _client.from('customer_devices').select();
    final active = scope;
    if (active != null) {
      query = query
          .eq('organization_id', active.organizationId)
          .eq('branch_id', active.branchId);
    } else {
      query = query.eq('owner_id', _ownerId);
    }
    final rows = await query.order('created_at', ascending: false)
        .limit(500);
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
    final validatedCustomerId =
        WorkshopInputValidator.uuid(customerId, 'customerId');
    final validatedDeviceType =
        WorkshopInputValidator.requiredText(deviceType, 'deviceType', maxLength: 100);
    final validatedBrand =
        WorkshopInputValidator.requiredText(brand, 'brand', maxLength: 100);
    final validatedModel =
        WorkshopInputValidator.requiredText(model, 'model', maxLength: 120);
    final validatedSerial =
        WorkshopInputValidator.optionalText(serialNumber, maxLength: 160);
    final validatedNotes = WorkshopInputValidator.optionalText(notes);
    final ownerId = _ownerId;
    final row = await _client
        .from('customer_devices')
        .insert(_withScope({
          'owner_id': ownerId,
          'customer_id': validatedCustomerId,
          'device_type': validatedDeviceType,
          'brand': validatedBrand,
          'model': validatedModel,
          'serial_number': validatedSerial,
          'notes': validatedNotes,
        }))
        .select()
        .single();
    return CustomerDevice.fromJson(row);
  }

  Future<CustomerDevice> updateDevice({
    required String deviceId,
    required String customerId,
    required String deviceType,
    required String brand,
    required String model,
    String? serialNumber,
    String? notes,
  }) async {
    final validatedDeviceId = WorkshopInputValidator.uuid(deviceId, 'deviceId');
    final validatedCustomerId =
        WorkshopInputValidator.uuid(customerId, 'customerId');
    final validatedDeviceType =
        WorkshopInputValidator.requiredText(deviceType, 'deviceType', maxLength: 100);
    final validatedBrand =
        WorkshopInputValidator.requiredText(brand, 'brand', maxLength: 100);
    final validatedModel =
        WorkshopInputValidator.requiredText(model, 'model', maxLength: 120);
    final validatedSerial =
        WorkshopInputValidator.optionalText(serialNumber, maxLength: 160);
    final validatedNotes = WorkshopInputValidator.optionalText(notes);
    final ownerId = _ownerId;
    var query = _client.from('customer_devices').update({
      'customer_id': validatedCustomerId,
      'device_type': validatedDeviceType,
      'brand': validatedBrand,
      'model': validatedModel,
      'serial_number': validatedSerial,
      'notes': validatedNotes,
    }).eq('id', validatedDeviceId);
    final active = scope;
    if (active != null) {
      query = query
          .eq('organization_id', active.organizationId)
          .eq('branch_id', active.branchId);
    } else {
      query = query.eq('owner_id', ownerId);
    }
    final row = await query.select().single();
    return CustomerDevice.fromJson(row);
  }

  Future<void> deleteDevice(String deviceId) async {
    final validatedDeviceId = WorkshopInputValidator.uuid(deviceId, 'deviceId');
    final ownerId = _ownerId;
    var query = _client.from('customer_devices').delete()
        .eq('id', validatedDeviceId);
    final active = scope;
    if (active != null) {
      query = query
          .eq('organization_id', active.organizationId)
          .eq('branch_id', active.branchId);
    } else {
      query = query.eq('owner_id', ownerId);
    }
    await query;
  }

  Future<List<WorkOrder>> listWorkOrders() async {
    var query = _client.from('work_orders').select();
    final active = scope;
    if (active != null) {
      query = query
          .eq('organization_id', active.organizationId)
          .eq('branch_id', active.branchId);
    } else {
      query = query.eq('owner_id', _ownerId);
    }
    final rows = await query.order('created_at', ascending: false)
        .limit(500);
    return rows.map(WorkOrder.fromJson).toList();
  }

  Future<WorkOrder> createWorkOrder({
    required String customerId,
    required String title,
    String? deviceId,
    String? description,
  }) async {
    final validatedCustomerId =
        WorkshopInputValidator.uuid(customerId, 'customerId');
    final validatedDeviceId = deviceId == null
        ? null
        : WorkshopInputValidator.uuid(deviceId, 'deviceId');
    final validatedTitle = WorkshopInputValidator.requiredText(title, 'title');
    final validatedDescription = WorkshopInputValidator.optionalText(description);
    final ownerId = _ownerId;
    final row = await _client
        .from('work_orders')
        .insert(_withScope({
          'owner_id': ownerId,
          'customer_id': validatedCustomerId,
          'device_id': validatedDeviceId,
          'title': validatedTitle,
          'description': validatedDescription,
        }))
        .select()
        .single();
    return WorkOrder.fromJson(row);
  }

  Future<void> updateWorkOrderStatus({
    required String workOrderId,
    required String status,
  }) async {
    final validatedWorkOrderId = WorkshopInputValidator.uuid(workOrderId, 'workOrderId');
    if (!WorkOrderStatus.isKnown(status)) {
      throw ArgumentError.value(status, 'status', 'حالة أمر الصيانة غير معروفة.');
    }
    // The RPC locks the owned work order and validates the transition against
    // its current status atomically. A client-side pre-read would introduce a
    // time-of-check/time-of-use race and is not an authorization boundary.
    _ownerId;
    final active = scope;
    if (active != null) {
      await _client.rpc('transition_work_order_status_scoped', params: {
        'p_work_order_id': validatedWorkOrderId,
        'p_new_status': status,
        'p_organization_id': active.organizationId,
        'p_branch_id': active.branchId,
      });
    } else {
      await _client.rpc('transition_work_order_status', params: {
        'p_work_order_id': validatedWorkOrderId,
        'p_new_status': status,
      });
    }
  }

  Future<List<WorkOrderStatusEvent>> listWorkOrderStatusHistory(
    String workOrderId,
  ) async {
    final validatedWorkOrderId = WorkshopInputValidator.uuid(workOrderId, 'workOrderId');
    final ownerId = _ownerId;
    var query = _client
        .from('work_order_status_history')
        .select('id, old_status, new_status, changed_at, changed_by')
        .eq('work_order_id', validatedWorkOrderId);
    final active = scope;
    if (active != null) {
      query = query
          .eq('organization_id', active.organizationId)
          .eq('branch_id', active.branchId);
    } else {
      query = query.eq('owner_id', ownerId);
    }
    final rows = await query
        .order('changed_at', ascending: false)
        .limit(200);
    return rows.map(WorkOrderStatusEvent.fromJson).toList(growable: false);
  }

  Future<List<InventoryPart>> listInventory() async {
    var query = _client.from('parts_inventory').select();
    final active = scope;
    if (active != null) {
      query = query
          .eq('organization_id', active.organizationId)
          .eq('branch_id', active.branchId);
    } else {
      query = query.eq('owner_id', _ownerId);
    }
    final rows = await query.order('name', ascending: true)
        .limit(500);
    return rows.map(InventoryPart.fromJson).toList();
  }

  Future<List<InventoryMovement>> listInventoryMovements(String partId) async {
    final validatedPartId = WorkshopInputValidator.uuid(partId, 'partId');
    final ownerId = _ownerId;
    var query = _client
        .from('inventory_movements')
        .select()
        .eq('part_id', validatedPartId);
    final active = scope;
    if (active != null) {
      query = query
          .eq('organization_id', active.organizationId)
          .eq('branch_id', active.branchId);
    } else {
      query = query.eq('owner_id', ownerId);
    }
    final rows = await query
        .order('created_at', ascending: false)
        .limit(200);
    return rows.map(InventoryMovement.fromJson).toList();
  }

  Future<List<InventoryMovement>> listWorkOrderInventoryMovements(
    String workOrderId,
  ) async {
    final validatedWorkOrderId = WorkshopInputValidator.uuid(workOrderId, 'workOrderId');
    final ownerId = _ownerId;
    var query = _client
        .from('inventory_movements')
        .select()
        .eq('work_order_id', validatedWorkOrderId);
    final active = scope;
    if (active != null) {
      query = query
          .eq('organization_id', active.organizationId)
          .eq('branch_id', active.branchId);
    } else {
      query = query.eq('owner_id', ownerId);
    }
    final rows = await query
        .order('created_at', ascending: false)
        .limit(100);
    return rows.map(InventoryMovement.fromJson).toList(growable: false);
  }

  Future<void> recordInventoryMovement({
    required String partId,
    required String movementType,
    required int quantity,
    String? note,
  }) async {
    final validatedPartId = WorkshopInputValidator.uuid(partId, 'partId');
    final validatedNote = WorkshopInputValidator.optionalText(note, maxLength: 500);
    if (movementType != 'in' && movementType != 'out') {
      throw ArgumentError.value(movementType, 'movementType');
    }
    WorkshopInputValidator.positiveQuantity(quantity, 'quantity');
    final active = scope;
    _ownerId;
    if (active != null) {
      await _client.rpc('record_inventory_movement_scoped', params: {
        'p_part_id': validatedPartId,
        'p_movement_type': movementType,
        'p_quantity': quantity,
        'p_note': validatedNote,
        'p_organization_id': active.organizationId,
        'p_branch_id': active.branchId,
      });
      return;
    }
    await _client.rpc('record_inventory_movement', params: {
      'p_part_id': validatedPartId,
      'p_movement_type': movementType,
      'p_quantity': quantity,
      'p_note': validatedNote,
    });
  }

  Future<void> issuePartToWorkOrder({
    required String workOrderId,
    required String partId,
    required int quantity,
    String? note,
  }) async {
    WorkshopInputValidator.positiveQuantity(quantity, 'quantity');
    final validatedWorkOrderId = WorkshopInputValidator.uuid(workOrderId, 'workOrderId');
    final validatedPartId = WorkshopInputValidator.uuid(partId, 'partId');
    final validatedNote = WorkshopInputValidator.optionalText(note, maxLength: 500);
    final active = scope;
    _ownerId;
    if (active != null) {
      await _client.rpc('issue_part_to_work_order_scoped', params: {
        'p_work_order_id': validatedWorkOrderId,
        'p_part_id': validatedPartId,
        'p_quantity': quantity,
        'p_note': validatedNote,
        'p_organization_id': active.organizationId,
        'p_branch_id': active.branchId,
      });
      return;
    }
    await _client.rpc('issue_part_to_work_order', params: {
      'p_work_order_id': validatedWorkOrderId,
      'p_part_id': validatedPartId,
      'p_quantity': quantity,
      'p_note': validatedNote,
    });
  }

  Future<InventoryPart> createInventoryPart({
    required String name,
    required int quantity,
    required int reorderLevel,
    String? sku,
  }) async {
    final validatedName =
        WorkshopInputValidator.requiredText(name, 'name', maxLength: 180);
    WorkshopInputValidator.nonNegativeQuantity(quantity, 'quantity');
    WorkshopInputValidator.nonNegativeQuantity(reorderLevel, 'reorderLevel');
    final validatedSku = WorkshopInputValidator.optionalText(sku, maxLength: 80);
    final active = scope;
    final ownerId = _ownerId;
    final createdId = active != null
        ? await _client.rpc('create_inventory_part_scoped', params: {
            'p_name': validatedName,
            'p_quantity': quantity,
            'p_reorder_level': reorderLevel,
            'p_sku': validatedSku,
            'p_organization_id': active.organizationId,
            'p_branch_id': active.branchId,
          }) as String
        : await _client.rpc('create_inventory_part', params: {
            'p_name': validatedName,
            'p_quantity': quantity,
            'p_reorder_level': reorderLevel,
            'p_sku': validatedSku,
          }) as String;
    var query = _client
        .from('parts_inventory')
        .select()
        .eq('id', createdId);
    if (active != null) {
      query = query
          .eq('organization_id', active.organizationId)
          .eq('branch_id', active.branchId);
    } else {
      query = query.eq('owner_id', ownerId);
    }
    final row = await query.single();
    return InventoryPart.fromJson(row);
  }
}
