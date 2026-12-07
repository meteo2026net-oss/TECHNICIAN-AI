/// Draft domain models for purchasing and basic workshop accounting.
///
/// These models are intentionally independent of Supabase tables and APIs.
/// They define client-side data contracts only; persistence, authorization,
/// tax rules, and server-side calculations must be implemented separately.
abstract final class _CommerceJson {
  static const int maxSafeMinor = 0x7FFFFFFFFFFFFFFF;

  static String requiredText(
    Map<String, dynamic> json,
    String key, {
    required int maxLength,
  }) {
    final value = json[key];
    if (value is! String ||
        value.trim().isEmpty ||
        value.runes.length > maxLength) {
      throw FormatException('حقل نصي غير صالح: $key.');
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
      throw FormatException('حقل نصي اختياري غير صالح: $key.');
    }
    return value;
  }

  static int amount(
    Map<String, dynamic> json,
    String key, {
    bool allowZero = true,
  }) {
    final value = json[key];
    // Monetary minor units must arrive as exact integers. Accepting a double
    // such as 9007199254740993.0 can silently lose precision before validation.
    if (value is! int ||
        value < (allowZero ? 0 : 1) ||
        value > maxSafeMinor) {
      throw FormatException('قيمة مالية غير صالحة: $key.');
    }
    return value.toInt();
  }

  static int integer(
    Map<String, dynamic> json,
    String key, {
    int minimum = 0,
    int maximum = 2147483647,
  }) {
    final value = json[key];
    if (value is! int || value < minimum || value > maximum) {
      throw FormatException('قيمة عددية غير صالحة: $key.');
    }
    return value;
  }

  static DateTime date(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String) {
      throw FormatException('تاريخ غير صالح: $key.');
    }
    final datePrefix = RegExp(r'^(\\d{4})-(\\d{2})-(\\d{2})(?:$|[Tt ])')
        .firstMatch(value);
    if (datePrefix == null) {
      throw FormatException('تاريخ غير صالح: $key.');
    }
    final year = int.parse(datePrefix.group(1)!);
    final month = int.parse(datePrefix.group(2)!);
    final day = int.parse(datePrefix.group(3)!);
    final calendarDate = DateTime.utc(year, month, day);
    if (calendarDate.year != year ||
        calendarDate.month != month ||
        calendarDate.day != day) {
      throw FormatException('تاريخ غير صالح: $key.');
    }
    try {
      return DateTime.parse(value);
    } on FormatException {
      throw FormatException('تاريخ غير صالح: $key.');
    }
  }
}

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
        id: _CommerceJson.requiredText(json, 'id', maxLength: 80),
        name: _CommerceJson.requiredText(json, 'name', maxLength: 180),
        phone: _CommerceJson.optionalText(json, 'phone', maxLength: 40),
        email: _CommerceJson.optionalText(json, 'email', maxLength: 254),
        taxNumber:
            _CommerceJson.optionalText(json, 'tax_number', maxLength: 80),
        notes: _CommerceJson.optionalText(json, 'notes', maxLength: 2000),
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
    this.id,
    required this.partId,
    required this.description,
    required this.quantity,
    required this.unitCostMinor,
    this.receivedQuantity = 0,
  });

  final String? id;
  final String partId;
  final String description;
  final int quantity;
  final int unitCostMinor;
  final int receivedQuantity;

  static const int _maxSafeMinor = 0x7FFFFFFFFFFFFFFF;

  void validate() {
    if (quantity <= 0 ||
        quantity > 2147483647 ||
        unitCostMinor < 0 ||
        receivedQuantity < 0 ||
        receivedQuantity > quantity) {
      throw ArgumentError(
        'يجب أن تكون الكمية موجبة والتكلفة غير سالبة والكمية المستلمة ضمن الكمية المطلوبة.',
      );
    }
    if (unitCostMinor != 0 && quantity > _maxSafeMinor ~/ unitCostMinor) {
      throw ArgumentError('قيمة بند الشراء تتجاوز الحد العددي المسموح.');
    }
  }

  int get lineTotalMinor {
    validate();
    return quantity * unitCostMinor;
  }

  int get remainingQuantity {
    validate();
    return quantity - receivedQuantity;
  }
  bool get isFullyReceived {
    validate();
    return receivedQuantity == quantity;
  }

  bool get isPartiallyReceived {
    validate();
    return receivedQuantity > 0 && receivedQuantity < quantity;
  }

  /// Applies an additional receipt without mutating this line.
  /// The backend must enforce the same bound atomically when persisting stock.
  PurchaseOrderLine receive(int quantityToReceive) {
    validate();
    if (quantity <= 0 ||
        receivedQuantity < 0 ||
        receivedQuantity > quantity ||
        quantityToReceive <= 0 ||
        quantityToReceive > remainingQuantity) {
      throw ArgumentError.value(
        quantityToReceive,
        'quantityToReceive',
        'الكمية المستلمة يجب أن تكون أكبر من صفر ولا تتجاوز الكمية المتبقية.',
      );
    }

    return PurchaseOrderLine(
      id: id,
      partId: partId,
      description: description,
      quantity: quantity,
      unitCostMinor: unitCostMinor,
      receivedQuantity: receivedQuantity + quantityToReceive,
    );
  }

  factory PurchaseOrderLine.fromJson(Map<String, dynamic> json) {
    final line = PurchaseOrderLine(
      id: _CommerceJson.optionalText(json, 'id', maxLength: 80),
      partId: _CommerceJson.requiredText(json, 'part_id', maxLength: 80),
      description:
          _CommerceJson.requiredText(json, 'description', maxLength: 500),
      quantity: _CommerceJson.integer(
        json, 'quantity', minimum: 1,
      ),
      unitCostMinor: _CommerceJson.amount(json, 'unit_cost_minor'),
      receivedQuantity: json['received_quantity'] == null
          ? 0
          : _CommerceJson.integer(json, 'received_quantity'),
    );
    line.validate();
    return line;
  }

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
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

  /// Purchase cost attributable to quantities already received.
  /// This is a purchase-order valuation, not a replacement for a stock cost ledger.
  int get receivedValueMinor => _sumLineValues(
        lines.map((line) {
          line.validate();
          return line.receivedQuantity * line.unitCostMinor;
        }),
      );

  /// Purchase cost still expected from quantities not yet received.
  int get remainingValueMinor => _sumLineValues(
        lines.map((line) {
          line.validate();
          return line.remainingQuantity * line.unitCostMinor;
        }),
      );

  static int _sumLineValues(Iterable<int> values) {
    const maxSafeMinor = 0x7FFFFFFFFFFFFFFF;
    var total = 0;
    for (final value in values) {
      if (value < 0 || total > maxSafeMinor - value) {
        throw ArgumentError('قيمة بنود طلب الشراء تتجاوز الحد العددي المسموح.');
      }
      total += value;
    }
    return total;
  }

  int get totalMinor {
    const maxSafeMinor = 0x7FFFFFFFFFFFFFFF;
    var total = 0;
    for (final line in lines) {
      final amount = line.lineTotalMinor;
      if (total > maxSafeMinor - amount) {
        throw ArgumentError('إجمالي طلب الشراء يتجاوز الحد العددي المسموح.');
      }
      total += amount;
    }
    return total;
  }
  static int _sumQuantities(Iterable<int> quantities) {
    const maxSafeQuantity = 0x7FFFFFFFFFFFFFFF;
    var total = 0;
    for (final quantity in quantities) {
      if (quantity < 0 || total > maxSafeQuantity - quantity) {
        throw ArgumentError('إجمالي كميات طلب الشراء خارج النطاق المسموح.');
      }
      total += quantity;
    }
    return total;
  }

  int get totalOrderedUnits =>
      _sumQuantities(lines.map((line) {
        line.validate();
        return line.quantity;
      }));

  int get totalReceivedUnits =>
      _sumQuantities(lines.map((line) {
        line.validate();
        return line.receivedQuantity;
      }));

  int get totalRemainingUnits =>
      _sumQuantities(lines.map((line) => line.remainingQuantity));
  bool get isFullyReceived =>
      lines.isNotEmpty && lines.every((line) => line.isFullyReceived);
  bool get isPartiallyReceived =>
      totalReceivedUnits > 0 && totalRemainingUnits > 0;

  /// Records a receipt against exactly one line and derives the next order
  /// status. Inventory persistence must be atomic on the backend.
  PurchaseOrder recordReceipt({
    required String partId,
    required int quantity,
  }) {
    // Validate every line before deriving a new order state.
    for (final line in lines) {
      line.validate();
    }
    if (status != PurchaseOrderStatus.submitted &&
        status != PurchaseOrderStatus.partiallyReceived) {
      throw StateError('لا يمكن استلام أصناف في حالة طلب الشراء الحالية.');
    }

    final matchingCount = lines.where((line) => line.partId == partId).length;
    if (matchingCount != 1) {
      throw ArgumentError.value(
        partId,
        'partId',
        'يجب أن يطابق معرف الصنف بنداً واحداً فقط في طلب الشراء.',
      );
    }

    final updatedLines = lines
        .map((line) => line.partId == partId ? line.receive(quantity) : line)
        .toList(growable: false);
    final fullyReceived = updatedLines.isNotEmpty &&
        updatedLines.every((line) => line.isFullyReceived);
    final nextStatus = fullyReceived
        ? PurchaseOrderStatus.received
        : PurchaseOrderStatus.partiallyReceived;

    if (!PurchaseOrderStatus.canTransition(status, nextStatus)) {
      throw StateError('انتقال حالة طلب الشراء غير مسموح.');
    }

    return PurchaseOrder(
      id: id,
      supplierId: supplierId,
      status: nextStatus,
      lines: updatedLines,
      createdAt: createdAt,
      reference: reference,
      notes: notes,
    );
  }

  factory PurchaseOrder.fromJson(Map<String, dynamic> json) {
    final status = _CommerceJson.requiredText(
      json, 'status', maxLength: 32,
    );
    if (!PurchaseOrderStatus.transitions.containsKey(status)) {
      throw const FormatException('حالة طلب الشراء غير معروفة.');
    }
    final rawLines = json['lines'];
    if (rawLines != null && rawLines is! List) {
      throw const FormatException('بنود طلب الشراء غير صالحة.');
    }
    final lines = (rawLines as List<dynamic>? ?? const [])
        .map((line) {
          if (line is! Map<String, dynamic>) {
            throw const FormatException('بند طلب الشراء غير صالح.');
          }
          return PurchaseOrderLine.fromJson(line);
        })
        .toList(growable: false);
    final order = PurchaseOrder(
      id: _CommerceJson.requiredText(json, 'id', maxLength: 80),
      supplierId:
          _CommerceJson.requiredText(json, 'supplier_id', maxLength: 80),
      status: status,
      lines: lines,
      createdAt: _CommerceJson.date(json, 'created_at'),
      reference: _CommerceJson.optionalText(
        json, 'reference', maxLength: 120,
      ),
      notes: _CommerceJson.optionalText(json, 'notes', maxLength: 2000),
    );
    // Force arithmetic and receipt invariants while parsing untrusted rows.
    order.totalMinor;
    order.receivedValueMinor;
    order.remainingValueMinor;
    return order;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'supplier_id': supplierId,
        'status': status,
        'lines': lines.map((line) => line.toJson()).toList(growable: false),
        'created_at': createdAt.toIso8601String(),
        'reference': reference,
        'notes': notes,
      };
}

abstract final class WorkshopInvoiceStatus {
  static const draft = 'draft';
  static const issued = 'issued';
  static const partiallyPaid = 'partially_paid';
  static const paid = 'paid';
  static const voided = 'void';
  static const overdue = 'overdue';

  static const Set<String> values = {
    draft,
    issued,
    partiallyPaid,
    paid,
    voided,
    overdue,
  };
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

  factory WorkshopInvoice.fromJson(Map<String, dynamic> json) {
    final subtotal = _CommerceJson.amount(json, 'subtotal_minor');
    final tax = _CommerceJson.amount(json, 'tax_minor');
    final total = _CommerceJson.amount(json, 'total_minor');
    if (subtotal > _CommerceJson.maxSafeMinor - tax ||
        subtotal + tax != total) {
      throw const FormatException('إجمالي الفاتورة لا يتطابق مع تفاصيلها.');
    }
    final status = _CommerceJson.requiredText(
      json, 'status', maxLength: 40,
    );
    if (!WorkshopInvoiceStatus.values.contains(status)) {
      throw const FormatException('حالة الفاتورة غير معروفة.');
    }
    final workOrderId =
        _CommerceJson.optionalText(json, 'work_order_id', maxLength: 80);
    final dueAt = json['due_at'] == null
        ? null
        : _CommerceJson.date(json, 'due_at');
    return WorkshopInvoice(
      id: _CommerceJson.requiredText(json, 'id', maxLength: 80),
      customerId:
          _CommerceJson.requiredText(json, 'customer_id', maxLength: 80),
      status: status,
      subtotalMinor: subtotal,
      taxMinor: tax,
      totalMinor: total,
      issuedAt: _CommerceJson.date(json, 'issued_at'),
      workOrderId: workOrderId,
      dueAt: dueAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'customer_id': customerId,
        'status': status,
        'subtotal_minor': subtotalMinor,
        'tax_minor': taxMinor,
        'total_minor': totalMinor,
        'issued_at': issuedAt.toIso8601String(),
        'work_order_id': workOrderId,
        'due_at': dueAt?.toIso8601String(),
      };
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
        id: _CommerceJson.requiredText(json, 'id', maxLength: 80),
        invoiceId:
            _CommerceJson.requiredText(json, 'invoice_id', maxLength: 80),
        amountMinor: _CommerceJson.amount(
          json,
          'amount_minor',
          allowZero: false,
        ),
        method: _CommerceJson.requiredText(json, 'method', maxLength: 40),
        paidAt: _CommerceJson.date(json, 'paid_at'),
        reference:
            _CommerceJson.optionalText(json, 'reference', maxLength: 120),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'invoice_id': invoiceId,
        'amount_minor': amountMinor,
        'method': method,
        'paid_at': paidAt.toIso8601String(),
        'reference': reference,
      };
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
        id: _CommerceJson.requiredText(json, 'id', maxLength: 80),
        category:
            _CommerceJson.requiredText(json, 'category', maxLength: 80),
        description:
            _CommerceJson.requiredText(json, 'description', maxLength: 500),
        amountMinor: _CommerceJson.amount(
          json,
          'amount_minor',
          allowZero: false,
        ),
        spentAt: _CommerceJson.date(json, 'spent_at'),
        supplierId:
            _CommerceJson.optionalText(json, 'supplier_id', maxLength: 80),
        reference:
            _CommerceJson.optionalText(json, 'reference', maxLength: 120),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category,
        'description': description,
        'amount_minor': amountMinor,
        'spent_at': spentAt.toIso8601String(),
        'supplier_id': supplierId,
        'reference': reference,
      };
}


/// Server-aggregated month-to-date workshop financial summary.
/// Values are minor currency units; this is not a client-side ledger preview.
class WorkshopFinancialReport {
  const WorkshopFinancialReport({
    required this.invoicedMinor,
    required this.receivedMinor,
    required this.outstandingMinor,
    required this.expensesMinor,
    required this.from,
    required this.to,
  });

  final int invoicedMinor;
  final int receivedMinor;
  final int outstandingMinor;
  final int expensesMinor;
  final DateTime from;
  final DateTime to;

  int get netCashMinor => receivedMinor - expensesMinor;

  static const int _maxSafeMinor = 0x7FFFFFFFFFFFFFFF;

  static int _readMinor(Map<String, dynamic> json, String key) {
    final value = json[key];
    // PostgreSQL BIGINT values must be decoded as exact integers, never
    // rounded floating-point values.
    if (value is! int || value < 0 || value > _maxSafeMinor) {
      throw FormatException('قيمة مالية غير صالحة في التقرير: $key.');
    }
    return value.toInt();
  }

  factory WorkshopFinancialReport.fromJson(Map<String, dynamic> json) {
    final from = _CommerceJson.date(json, 'period_from');
    final to = _CommerceJson.date(json, 'period_to');
    if (!from.isBefore(to) || to.difference(from) > const Duration(days: 400)) {
      throw const FormatException('فترة التقرير المالي غير صالحة.');
    }
    return WorkshopFinancialReport(
      invoicedMinor: _readMinor(json, 'invoiced_minor'),
      receivedMinor: _readMinor(json, 'received_minor'),
      outstandingMinor: _readMinor(json, 'outstanding_minor'),
      expensesMinor: _readMinor(json, 'expenses_minor'),
      from: from,
      to: to,
    );
  }
}
