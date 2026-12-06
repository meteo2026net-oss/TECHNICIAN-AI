class _WorkshopJson {
  static String requiredText(
    Map<String, dynamic> json,
    String key, {
    required int maxLength,
  }) {
    final value = json[key];
    if (value is! String ||
        value.trim().isEmpty ||
        value.runes.length > maxLength) {
      throw FormatException('حقل غير صالح في بيانات الورشة: $key.');
    }
    return value;
  }

  static String? optionalText(
    Map<String, dynamic> json,
    String key, {
    required int maxLength,
  }) {
    final value = json[key];
    if (value == null) return null;
    if (value is! String || value.runes.length > maxLength) {
      throw FormatException('حقل اختياري غير صالح في بيانات الورشة: $key.');
    }
    return value;
  }
}

abstract final class WorkOrderStatus {
  static const received = 'received';
  static const diagnosing = 'diagnosing';
  static const awaitingApproval = 'awaiting_approval';
  static const awaitingPart = 'awaiting_part';
  static const inProgress = 'in_progress';
  static const ready = 'ready';
  static const delivered = 'delivered';
  static const cancelled = 'cancelled';

  static const Map<String, Set<String>> transitions = {
    received: {diagnosing, cancelled},
    diagnosing: {awaitingApproval, awaitingPart, inProgress, cancelled},
    awaitingApproval: {awaitingPart, inProgress, cancelled},
    awaitingPart: {inProgress, cancelled},
    inProgress: {awaitingPart, ready, cancelled},
    ready: {inProgress, delivered, cancelled},
    delivered: {},
    cancelled: {},
  };

  static bool isKnown(String status) => transitions.containsKey(status);

  static bool canTransition(String current, String next) =>
      transitions[current]?.contains(next) ?? false;

  static bool isTerminal(String status) =>
      status == delivered || status == cancelled;

  static bool matchesFilter(WorkOrder order, String selectedStatus) =>
      selectedStatus == 'all' || order.status == selectedStatus;

  /// Returns the current state plus only the next states allowed by the
  /// workflow. This is a UI aid; the backend must enforce transitions too.
  static List<String> choicesFrom(String current) => List.unmodifiable([
        current,
        ...(transitions[current] ?? const <String>{}),
      ]);

  static String labelAr(String status) => switch (status) {
        received => 'مستلم',
        diagnosing => 'قيد الفحص',
        awaitingApproval => 'بانتظار الموافقة',
        awaitingPart => 'بانتظار قطعة',
        inProgress => 'قيد العمل',
        ready => 'جاهز',
        delivered => 'تم التسليم',
        cancelled => 'ملغي',
        _ => status,
      };
}

class WorkshopCustomer {
  const WorkshopCustomer({
    required this.id,
    required this.ownerId,
    required this.name,
    this.phone,
    this.email,
    this.notes,
  });

  final String id;
  final String ownerId;
  final String name;
  final String? phone;
  final String? email;
  final String? notes;

  factory WorkshopCustomer.fromJson(Map<String, dynamic> json) {
    final phone = _WorkshopJson.optionalText(json, 'phone', maxLength: 40);
    final email = _WorkshopJson.optionalText(json, 'email', maxLength: 254);
    if (email != null &&
        !RegExp(r'^[^@\\s]+@[^@\\s]+\\.[^@\\s]+

  Map<String, dynamic> toInsertJson() => {
        'name': name,
        'phone': phone,
        'email': email,
        'notes': notes,
      };
}

class WorkOrder {
  const WorkOrder({
    required this.id,
    required this.ownerId,
    required this.customerId,
    required this.title,
    required this.status,
    this.deviceId,
    this.description,
  });

  final String id;
  final String ownerId;
  final String customerId;
  final String title;
  final String status;
  final String? deviceId;
  final String? description;

  factory WorkOrder.fromJson(Map<String, dynamic> json) {
    final id = _WorkshopJson.requiredText(json, 'id', maxLength: 64);
    final ownerId =
        _WorkshopJson.requiredText(json, 'owner_id', maxLength: 64);
    final customerId =
        _WorkshopJson.requiredText(json, 'customer_id', maxLength: 64);
    final title = _WorkshopJson.requiredText(json, 'title', maxLength: 180);
    final status = _WorkshopJson.requiredText(json, 'status', maxLength: 40);
    if (!WorkOrderStatus.isKnown(status)) {
      throw const FormatException('حالة أمر الصيانة الواردة غير معروفة.');
    }
    final deviceId = _WorkshopJson.optionalText(
      json, 'device_id', maxLength: 64,
    );
    final description = _WorkshopJson.optionalText(
      json, 'description', maxLength: 2000,
    );
    return WorkOrder(
      id: id,
      ownerId: ownerId,
      customerId: customerId,
      title: title,
      status: status,
      deviceId: deviceId,
      description: description,
    );
  }

  Map<String, dynamic> toInsertJson() => {
        'customer_id': customerId,
        'device_id': deviceId,
        'title': title,
        'description': description,
      };
}

class WorkOrderStatusEvent {
  const WorkOrderStatusEvent({
    required this.id,
    required this.oldStatus,
    required this.newStatus,
    required this.changedAt,
    required this.changedBy,
  });

  final String id;
  final String oldStatus;
  final String newStatus;
  final DateTime changedAt;
  final String changedBy;

  factory WorkOrderStatusEvent.fromJson(Map<String, dynamic> json) =>
      WorkOrderStatusEvent(
        id: json['id'] as String,
        oldStatus: json['old_status'] as String,
        newStatus: json['new_status'] as String,
        changedAt: DateTime.parse(json['changed_at'] as String),
        changedBy: json['changed_by'] as String,
      );
}

class InventoryPart {
  const InventoryPart({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.quantity,
    required this.reorderLevel,
    this.sku,
  });

  final String id;
  final String ownerId;
  final String name;
  final int quantity;
  final int reorderLevel;
  final String? sku;

  bool get isLowStock => quantity <= reorderLevel;
  bool get isOutOfStock => quantity == 0;

  factory InventoryPart.fromJson(Map<String, dynamic> json) {
    final quantity = json['quantity'];
    final reorderLevel = json['reorder_level'];
    final name = json['name'];
    final sku = json['sku'];
    if (quantity is! int || quantity < 0 || quantity > 2147483647) {
      throw const FormatException('رصيد المخزون خارج النطاق المسموح.');
    }
    if (reorderLevel is! int ||
        reorderLevel < 0 ||
        reorderLevel > 2147483647) {
      throw const FormatException('حد إعادة الطلب خارج النطاق المسموح.');
    }
    if (name is! String || name.trim().isEmpty || name.length > 180) {
      throw const FormatException('اسم صنف المخزون غير صالح.');
    }
    if (sku != null && sku is! String) {
      throw const FormatException('رمز الصنف غير صالح.');
    }
    return InventoryPart(
      id: json['id'] as String,
      ownerId: json['owner_id'] as String,
      name: name,
      quantity: quantity,
      reorderLevel: reorderLevel,
      sku: sku as String?,
    );
  }
}

class CustomerDevice {
  const CustomerDevice({
    required this.id,
    required this.ownerId,
    required this.customerId,
    required this.deviceType,
    required this.brand,
    required this.model,
    this.serialNumber,
    this.notes,
  });

  final String id;
  final String ownerId;
  final String customerId;
  final String deviceType;
  final String brand;
  final String model;
  final String? serialNumber;
  final String? notes;

  factory CustomerDevice.fromJson(Map<String, dynamic> json) =>
      CustomerDevice(
        id: _WorkshopJson.requiredText(json, 'id', maxLength: 64),
        ownerId: _WorkshopJson.requiredText(
          json, 'owner_id', maxLength: 64,
        ),
        customerId: _WorkshopJson.requiredText(
          json, 'customer_id', maxLength: 64,
        ),
        deviceType: _WorkshopJson.requiredText(
          json, 'device_type', maxLength: 100,
        ),
        brand: _WorkshopJson.requiredText(json, 'brand', maxLength: 100),
        model: _WorkshopJson.requiredText(json, 'model', maxLength: 120),
        serialNumber: _WorkshopJson.optionalText(
          json, 'serial_number', maxLength: 160,
        ),
        notes: _WorkshopJson.optionalText(json, 'notes', maxLength: 2000),
      );

  /// Only client-editable fields. Owner and row identifiers are server-owned.
  Map<String, dynamic> toInsertJson() => {
        'customer_id': customerId,
        'device_type': deviceType,
        'brand': brand,
        'model': model,
        'serial_number': serialNumber,
        'notes': notes,
      };
}

class InventoryMovement {
  const InventoryMovement({
    required this.id,
    required this.partId,
    required this.movementType,
    required this.quantity,
    required this.createdAt,
    this.note,
    this.workOrderId,
  });

  final String id;
  final String partId;
  final String movementType;
  final int quantity;
  final DateTime createdAt;
  final String? note;
  final String? workOrderId;

  factory InventoryMovement.fromJson(Map<String, dynamic> json) {
    final movementType = json['movement_type'];
    final quantity = json['quantity'];
    if (movementType != 'in' && movementType != 'out') {
      throw const FormatException('نوع حركة المخزون غير معروف.');
    }
    if (quantity is! int || quantity <= 0 || quantity > 2147483647) {
      throw const FormatException('كمية حركة المخزون خارج النطاق المسموح.');
    }
    final createdAtValue = json['created_at'];
    if (createdAtValue is! String) {
      throw const FormatException('تاريخ حركة المخزون غير صالح.');
    }
    DateTime createdAt;
    try {
      createdAt = DateTime.parse(createdAtValue);
    } on FormatException {
      throw const FormatException('تاريخ حركة المخزون غير صالح.');
    }
    return InventoryMovement(
      id: _WorkshopJson.requiredText(json, 'id', maxLength: 64),
      partId: _WorkshopJson.requiredText(json, 'part_id', maxLength: 64),
      movementType: movementType,
      quantity: quantity,
      createdAt: createdAt,
      note: _WorkshopJson.optionalText(json, 'note', maxLength: 500),
      workOrderId: _WorkshopJson.optionalText(
        json, 'work_order_id', maxLength: 64,
      ),
    );
  }
}


/// Read-only operational counters for the workshop dashboard.
/// Counts are derived from the rows already visible to the signed-in user;
/// tenant isolation and authoritative filtering remain backend responsibilities.
class WorkshopDashboardMetrics {
  const WorkshopDashboardMetrics({
    required this.openWorkOrders,
    required this.receivedWorkOrders,
    required this.diagnosingWorkOrders,
    required this.awaitingApprovalWorkOrders,
    required this.inProgressWorkOrders,
    required this.waitingForParts,
    required this.readyForDelivery,
    required this.lowStockParts,
    required this.outOfStockParts,
  });

  final int openWorkOrders;
  final int receivedWorkOrders;
  final int diagnosingWorkOrders;
  final int awaitingApprovalWorkOrders;
  final int inProgressWorkOrders;
  final int waitingForParts;
  final int readyForDelivery;
  final int lowStockParts;
  final int outOfStockParts;

  factory WorkshopDashboardMetrics.from({
    required Iterable<WorkOrder> workOrders,
    required Iterable<InventoryPart> inventory,
  }) {
    final orders = workOrders.toList(growable: false);
    final parts = inventory.toList(growable: false);
    return WorkshopDashboardMetrics(
      openWorkOrders: orders.where((order) =>
          !WorkOrderStatus.isTerminal(order.status)).length,
      receivedWorkOrders: orders
          .where((order) => order.status == WorkOrderStatus.received)
          .length,
      diagnosingWorkOrders: orders
          .where((order) => order.status == WorkOrderStatus.diagnosing)
          .length,
      awaitingApprovalWorkOrders: orders
          .where((order) => order.status == WorkOrderStatus.awaitingApproval)
          .length,
      inProgressWorkOrders: orders
          .where((order) => order.status == WorkOrderStatus.inProgress)
          .length,
      waitingForParts: orders
          .where((order) => order.status == WorkOrderStatus.awaitingPart)
          .length,
      readyForDelivery:
          orders.where((order) => order.status == WorkOrderStatus.ready).length,
      lowStockParts: parts.where((part) => part.isLowStock).length,
      outOfStockParts: parts.where((part) => part.isOutOfStock).length,
    );
  }
}
).hasMatch(email)) {
      throw const FormatException('بريد العميل الوارد غير صالح.');
    }
    return WorkshopCustomer(
      id: _WorkshopJson.requiredText(json, 'id', maxLength: 64),
      ownerId: _WorkshopJson.requiredText(json, 'owner_id', maxLength: 64),
      name: _WorkshopJson.requiredText(json, 'name', maxLength: 160),
      phone: phone,
      email: email,
      notes: _WorkshopJson.optionalText(json, 'notes', maxLength: 2000),
    );
  }

  Map<String, dynamic> toInsertJson() => {
        'name': name,
        'phone': phone,
        'email': email,
        'notes': notes,
      };
}

class WorkOrder {
  const WorkOrder({
    required this.id,
    required this.ownerId,
    required this.customerId,
    required this.title,
    required this.status,
    this.deviceId,
    this.description,
  });

  final String id;
  final String ownerId;
  final String customerId;
  final String title;
  final String status;
  final String? deviceId;
  final String? description;

  factory WorkOrder.fromJson(Map<String, dynamic> json) {
    final id = _WorkshopJson.requiredText(json, 'id', maxLength: 64);
    final ownerId =
        _WorkshopJson.requiredText(json, 'owner_id', maxLength: 64);
    final customerId =
        _WorkshopJson.requiredText(json, 'customer_id', maxLength: 64);
    final title = _WorkshopJson.requiredText(json, 'title', maxLength: 180);
    final status = _WorkshopJson.requiredText(json, 'status', maxLength: 40);
    if (!WorkOrderStatus.isKnown(status)) {
      throw const FormatException('حالة أمر الصيانة الواردة غير معروفة.');
    }
    final deviceId = _WorkshopJson.optionalText(
      json, 'device_id', maxLength: 64,
    );
    final description = _WorkshopJson.optionalText(
      json, 'description', maxLength: 2000,
    );
    return WorkOrder(
      id: id,
      ownerId: ownerId,
      customerId: customerId,
      title: title,
      status: status,
      deviceId: deviceId,
      description: description,
    );
  }

  Map<String, dynamic> toInsertJson() => {
        'customer_id': customerId,
        'device_id': deviceId,
        'title': title,
        'description': description,
      };
}

class WorkOrderStatusEvent {
  const WorkOrderStatusEvent({
    required this.id,
    required this.oldStatus,
    required this.newStatus,
    required this.changedAt,
    required this.changedBy,
  });

  final String id;
  final String oldStatus;
  final String newStatus;
  final DateTime changedAt;
  final String changedBy;

  factory WorkOrderStatusEvent.fromJson(Map<String, dynamic> json) =>
      WorkOrderStatusEvent(
        id: json['id'] as String,
        oldStatus: json['old_status'] as String,
        newStatus: json['new_status'] as String,
        changedAt: DateTime.parse(json['changed_at'] as String),
        changedBy: json['changed_by'] as String,
      );
}

class InventoryPart {
  const InventoryPart({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.quantity,
    required this.reorderLevel,
    this.sku,
  });

  final String id;
  final String ownerId;
  final String name;
  final int quantity;
  final int reorderLevel;
  final String? sku;

  bool get isLowStock => quantity <= reorderLevel;
  bool get isOutOfStock => quantity == 0;

  factory InventoryPart.fromJson(Map<String, dynamic> json) {
    final quantity = json['quantity'];
    final reorderLevel = json['reorder_level'];
    final name = json['name'];
    final sku = json['sku'];
    if (quantity is! int || quantity < 0 || quantity > 2147483647) {
      throw const FormatException('رصيد المخزون خارج النطاق المسموح.');
    }
    if (reorderLevel is! int ||
        reorderLevel < 0 ||
        reorderLevel > 2147483647) {
      throw const FormatException('حد إعادة الطلب خارج النطاق المسموح.');
    }
    if (name is! String || name.trim().isEmpty || name.length > 180) {
      throw const FormatException('اسم صنف المخزون غير صالح.');
    }
    if (sku != null && sku is! String) {
      throw const FormatException('رمز الصنف غير صالح.');
    }
    return InventoryPart(
      id: json['id'] as String,
      ownerId: json['owner_id'] as String,
      name: name,
      quantity: quantity,
      reorderLevel: reorderLevel,
      sku: sku as String?,
    );
  }
}

class CustomerDevice {
  const CustomerDevice({
    required this.id,
    required this.ownerId,
    required this.customerId,
    required this.deviceType,
    required this.brand,
    required this.model,
    this.serialNumber,
    this.notes,
  });

  final String id;
  final String ownerId;
  final String customerId;
  final String deviceType;
  final String brand;
  final String model;
  final String? serialNumber;
  final String? notes;

  factory CustomerDevice.fromJson(Map<String, dynamic> json) =>
      CustomerDevice(
        id: _WorkshopJson.requiredText(json, 'id', maxLength: 64),
        ownerId: _WorkshopJson.requiredText(
          json, 'owner_id', maxLength: 64,
        ),
        customerId: _WorkshopJson.requiredText(
          json, 'customer_id', maxLength: 64,
        ),
        deviceType: _WorkshopJson.requiredText(
          json, 'device_type', maxLength: 100,
        ),
        brand: _WorkshopJson.requiredText(json, 'brand', maxLength: 100),
        model: _WorkshopJson.requiredText(json, 'model', maxLength: 120),
        serialNumber: _WorkshopJson.optionalText(
          json, 'serial_number', maxLength: 160,
        ),
        notes: _WorkshopJson.optionalText(json, 'notes', maxLength: 2000),
      );

  /// Only client-editable fields. Owner and row identifiers are server-owned.
  Map<String, dynamic> toInsertJson() => {
        'customer_id': customerId,
        'device_type': deviceType,
        'brand': brand,
        'model': model,
        'serial_number': serialNumber,
        'notes': notes,
      };
}

class InventoryMovement {
  const InventoryMovement({
    required this.id,
    required this.partId,
    required this.movementType,
    required this.quantity,
    required this.createdAt,
    this.note,
    this.workOrderId,
  });

  final String id;
  final String partId;
  final String movementType;
  final int quantity;
  final DateTime createdAt;
  final String? note;
  final String? workOrderId;

  factory InventoryMovement.fromJson(Map<String, dynamic> json) {
    final movementType = json['movement_type'];
    final quantity = json['quantity'];
    final note = json['note'];
    final workOrderId = json['work_order_id'];
    if (movementType != 'in' && movementType != 'out') {
      throw const FormatException('نوع حركة المخزون غير معروف.');
    }
    if (quantity is! int || quantity <= 0 || quantity > 2147483647) {
      throw const FormatException('كمية حركة المخزون خارج النطاق المسموح.');
    }
    if (note != null && (note is! String || note.length > 500)) {
      throw const FormatException('ملاحظة حركة المخزون غير صالحة.');
    }
    if (workOrderId != null && workOrderId is! String) {
      throw const FormatException('مرجع أمر الصيانة غير صالح.');
    }
    return InventoryMovement(
      id: json['id'] as String,
      partId: json['part_id'] as String,
      movementType: movementType as String,
      quantity: quantity,
      createdAt: DateTime.parse(json['created_at'] as String),
      note: note as String?,
      workOrderId: workOrderId as String?,
    );
  }
}


/// Read-only operational counters for the workshop dashboard.
/// Counts are derived from the rows already visible to the signed-in user;
/// tenant isolation and authoritative filtering remain backend responsibilities.
class WorkshopDashboardMetrics {
  const WorkshopDashboardMetrics({
    required this.openWorkOrders,
    required this.receivedWorkOrders,
    required this.diagnosingWorkOrders,
    required this.awaitingApprovalWorkOrders,
    required this.inProgressWorkOrders,
    required this.waitingForParts,
    required this.readyForDelivery,
    required this.lowStockParts,
    required this.outOfStockParts,
  });

  final int openWorkOrders;
  final int receivedWorkOrders;
  final int diagnosingWorkOrders;
  final int awaitingApprovalWorkOrders;
  final int inProgressWorkOrders;
  final int waitingForParts;
  final int readyForDelivery;
  final int lowStockParts;
  final int outOfStockParts;

  factory WorkshopDashboardMetrics.from({
    required Iterable<WorkOrder> workOrders,
    required Iterable<InventoryPart> inventory,
  }) {
    final orders = workOrders.toList(growable: false);
    final parts = inventory.toList(growable: false);
    return WorkshopDashboardMetrics(
      openWorkOrders: orders.where((order) =>
          !WorkOrderStatus.isTerminal(order.status)).length,
      receivedWorkOrders: orders
          .where((order) => order.status == WorkOrderStatus.received)
          .length,
      diagnosingWorkOrders: orders
          .where((order) => order.status == WorkOrderStatus.diagnosing)
          .length,
      awaitingApprovalWorkOrders: orders
          .where((order) => order.status == WorkOrderStatus.awaitingApproval)
          .length,
      inProgressWorkOrders: orders
          .where((order) => order.status == WorkOrderStatus.inProgress)
          .length,
      waitingForParts: orders
          .where((order) => order.status == WorkOrderStatus.awaitingPart)
          .length,
      readyForDelivery:
          orders.where((order) => order.status == WorkOrderStatus.ready).length,
      lowStockParts: parts.where((part) => part.isLowStock).length,
      outOfStockParts: parts.where((part) => part.isOutOfStock).length,
    );
  }
}
