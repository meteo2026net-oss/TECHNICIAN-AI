/// Draft domain models for purchasing and basic workshop accounting.
///
/// These models are intentionally independent of Supabase tables and APIs.
/// They define client-side data contracts only; persistence, authorization,
/// tax rules, and server-side calculations must be implemented separately.
class WorkshopSupplier {
  const WorkshopSupplier({
    required this.id,
    required this.name,
    this.phone,
    this.email,
    this.taxNumber,
    this.notes,
  });

  final String id;
  final String name;
  final String? phone;
  final String? email;
  final String? taxNumber;
  final String? notes;

  factory WorkshopSupplier.fromJson(Map<String, dynamic> json) =>
      WorkshopSupplier(
        id: json['id'] as String,
        name: json['name'] as String,
        phone: json['phone'] as String?,
        email: json['email'] as String?,
        taxNumber: json['tax_number'] as String?,
        notes: json['notes'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'email': email,
        'tax_number': taxNumber,
        'notes': notes,
      };
}

abstract final class PurchaseOrderStatus {
  static const draft = 'draft';
  static const submitted = 'submitted';
  static const partiallyReceived = 'partially_received';
  static const received = 'received';
  static const cancelled = 'cancelled';

  static const Map<String, Set<String>> transitions = {
    draft: {submitted, cancelled},
    submitted: {partiallyReceived, received, cancelled},
    partiallyReceived: {received, cancelled},
    received: {},
    cancelled: {},
  };

  static bool canTransition(String current, String next) =>
      transitions[current]?.contains(next) ?? false;
}

class PurchaseOrderLine {
  const PurchaseOrderLine({
    required this.partId,
    required this.description,
    required this.quantity,
    required this.unitCostMinor,
    this.receivedQuantity = 0,
  });

  final String partId;
  final String description;
  final int quantity;
  final int unitCostMinor;
  final int receivedQuantity;

  int get lineTotalMinor => quantity * unitCostMinor;
  int get remainingQuantity =>
      (quantity - receivedQuantity).clamp(0, quantity).toInt();
  bool get isFullyReceived => quantity > 0 && receivedQuantity >= quantity;
  bool get isPartiallyReceived =>
      receivedQuantity > 0 && receivedQuantity < quantity;

  factory PurchaseOrderLine.fromJson(Map<String, dynamic> json) =>
      PurchaseOrderLine(
        partId: json['part_id'] as String,
        description: json['description'] as String,
        quantity: json['quantity'] as int,
        unitCostMinor: json['unit_cost_minor'] as int,
        receivedQuantity: (json['received_quantity'] as int?) ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'part_id': partId,
        'description': description,
        'quantity': quantity,
        'unit_cost_minor': unitCostMinor,
        'received_quantity': receivedQuantity,
      };
}

class PurchaseOrder {
  const PurchaseOrder({
    required this.id,
    required this.supplierId,
    required this.status,
    required this.lines,
    required this.createdAt,
    this.reference,
    this.notes,
  });

  final String id;
  final String supplierId;
  final String status;
  final List<PurchaseOrderLine> lines;
  final DateTime createdAt;
  final String? reference;
  final String? notes;

  int get totalMinor =>
      lines.fold(0, (total, line) => total + line.lineTotalMinor);
  int get totalOrderedUnits =>
      lines.fold(0, (total, line) => total + line.quantity);
  int get totalReceivedUnits =>
      lines.fold(0, (total, line) => total + line.receivedQuantity);
  int get totalRemainingUnits =>
      lines.fold(0, (total, line) => total + line.remainingQuantity);
  bool get isFullyReceived =>
      lines.isNotEmpty && lines.every((line) => line.isFullyReceived);
  bool get isPartiallyReceived =>
      totalReceivedUnits > 0 && totalRemainingUnits > 0;

  factory PurchaseOrder.fromJson(Map<String, dynamic> json) => PurchaseOrder(
        id: json['id'] as String,
        supplierId: json['supplier_id'] as String,
        status: json['status'] as String,
        lines: (json['lines'] as List<dynamic>? ?? const [])
            .map((line) =>
                PurchaseOrderLine.fromJson(line as Map<String, dynamic>))
            .toList(growable: false),
        createdAt: DateTime.parse(json['created_at'] as String),
        reference: json['reference'] as String?,
        notes: json['notes'] as String?,
      );
}

class WorkshopInvoice {
  const WorkshopInvoice({
    required this.id,
    required this.customerId,
    required this.status,
    required this.subtotalMinor,
    required this.taxMinor,
    required this.totalMinor,
    required this.issuedAt,
    this.workOrderId,
    this.dueAt,
  });

  final String id;
  final String customerId;
  final String status;
  final int subtotalMinor;
  final int taxMinor;
  final int totalMinor;
  final DateTime issuedAt;
  final String? workOrderId;
  final DateTime? dueAt;

  factory WorkshopInvoice.fromJson(Map<String, dynamic> json) =>
      WorkshopInvoice(
        id: json['id'] as String,
        customerId: json['customer_id'] as String,
        status: json['status'] as String,
        subtotalMinor: json['subtotal_minor'] as int,
        taxMinor: json['tax_minor'] as int,
        totalMinor: json['total_minor'] as int,
        issuedAt: DateTime.parse(json['issued_at'] as String),
        workOrderId: json['work_order_id'] as String?,
        dueAt: json['due_at'] == null
            ? null
            : DateTime.parse(json['due_at'] as String),
      );
}

class InvoicePayment {
  const InvoicePayment({
    required this.id,
    required this.invoiceId,
    required this.amountMinor,
    required this.method,
    required this.paidAt,
    this.reference,
  });

  final String id;
  final String invoiceId;
  final int amountMinor;
  final String method;
  final DateTime paidAt;
  final String? reference;

  factory InvoicePayment.fromJson(Map<String, dynamic> json) =>
      InvoicePayment(
        id: json['id'] as String,
        invoiceId: json['invoice_id'] as String,
        amountMinor: json['amount_minor'] as int,
        method: json['method'] as String,
        paidAt: DateTime.parse(json['paid_at'] as String),
        reference: json['reference'] as String?,
      );
}

class WorkshopExpense {
  const WorkshopExpense({
    required this.id,
    required this.category,
    required this.description,
    required this.amountMinor,
    required this.spentAt,
    this.supplierId,
    this.reference,
  });

  final String id;
  final String category;
  final String description;
  final int amountMinor;
  final DateTime spentAt;
  final String? supplierId;
  final String? reference;

  factory WorkshopExpense.fromJson(Map<String, dynamic> json) =>
      WorkshopExpense(
        id: json['id'] as String,
        category: json['category'] as String,
        description: json['description'] as String,
        amountMinor: json['amount_minor'] as int,
        spentAt: DateTime.parse(json['spent_at'] as String),
        supplierId: json['supplier_id'] as String?,
        reference: json['reference'] as String?,
      );
}
