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
    return WorkshopCustomer(
      id: json['id'] as String,
      ownerId: json['owner_id'] as String,
      name: json['name'] as String,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      notes: json['notes'] as String?,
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
    this.description,
  });

  final String id;
  final String ownerId;
  final String customerId;
  final String title;
  final String status;
  final String? description;

  factory WorkOrder.fromJson(Map<String, dynamic> json) => WorkOrder(
        id: json['id'] as String,
        ownerId: json['owner_id'] as String,
        customerId: json['customer_id'] as String,
        title: json['title'] as String,
        status: json['status'] as String,
        description: json['description'] as String?,
      );

  Map<String, dynamic> toInsertJson() => {
        'customer_id': customerId,
        'title': title,
        'status': status,
        'description': description,
      };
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

  factory InventoryPart.fromJson(Map<String, dynamic> json) =>
      InventoryPart(
        id: json['id'] as String,
        ownerId: json['owner_id'] as String,
        name: json['name'] as String,
        quantity: json['quantity'] as int,
        reorderLevel: json['reorder_level'] as int,
        sku: json['sku'] as String?,
      );
}
