import 'package:supabase_flutter/supabase_flutter.dart';

import 'commerce_input_validator.dart';
import 'commerce_models.dart';
import '../workshop/workshop_models.dart';
import '../organizations/organization_scope.dart';

/// Supabase access for purchasing and workshop accounting.
///
/// The RPCs and tables are design targets in
/// COMMERCE_TRANSACTIONS_RPC_DRAFT.sql and COMMERCE_SCHEMA_DRAFT.sql.
/// They are unavailable until those drafts are reviewed and deployed to the
/// dedicated TECHNICIAN AI Supabase project.
class CommerceRepository {
  CommerceRepository(this._client, {this.scope});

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

  void _requireLegacyRpcScope() {
    if (scope != null) {
      throw UnsupportedError(
        'هذه العملية تتطلب نشر إصدار RPC يتحقق من المؤسسة والفرع النشطين.',
      );
    }
  }

  dynamic _applyScope(dynamic query) {
    final active = scope;
    if (active != null) {
      return query
          .eq('organization_id', active.organizationId)
          .eq('branch_id', active.branchId);
    }
    return query.eq('owner_id', _ownerId);
  }

  void _requireAuthenticated() {
    if (_client.auth.currentUser?.id == null) {
      throw const AuthException('يجب تسجيل الدخول أولاً.');
    }
  }

  String get _ownerId {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw const AuthException('يجب تسجيل الدخول أولاً.');
    }
    return id;
  }

  Future<String> recordPurchaseOrderReceipt({
    required String purchaseOrderLineId,
    required int quantity,
  }) async {
    final lineId = CommerceInputValidator.uuid(
      purchaseOrderLineId, 'purchaseOrderLineId');
    CommerceInputValidator.positiveIntegerQuantity(quantity, 'quantity');
    _requireAuthenticated();
    final active = scope;
    if (active != null) {
      return await _client.rpc('receive_purchase_order_line_scoped', params: {
        'p_purchase_order_line_id': lineId,
        'p_quantity': quantity,
        'p_organization_id': active.organizationId,
        'p_branch_id': active.branchId,
      }) as String;
    }
    return await _client.rpc('receive_purchase_order_line', params: {
      'p_purchase_order_line_id': lineId,
      'p_quantity': quantity,
    }) as String;
  }

  Future<String> recordInventoryMovement({
    required String partId,
    required String movementType,
    required int quantity,
    String? note,
  }) async {
    final validatedPartId = CommerceInputValidator.uuid(partId, 'partId');
    if (movementType != 'in' && movementType != 'out') {
      throw ArgumentError.value(movementType, 'movementType');
    }
    CommerceInputValidator.positiveIntegerQuantity(quantity, 'quantity');
    final validatedNote = _optionalText(note, 500);
    _requireAuthenticated();
    final active = scope;
    if (active != null) {
      return await _client.rpc('record_inventory_movement_scoped', params: {
        'p_part_id': validatedPartId,
        'p_movement_type': movementType,
        'p_quantity': quantity,
        'p_note': validatedNote,
        'p_organization_id': active.organizationId,
        'p_branch_id': active.branchId,
      }) as String;
    }
    return await _client.rpc('record_inventory_movement', params: {
      'p_part_id': validatedPartId,
      'p_movement_type': movementType,
      'p_quantity': quantity,
      'p_note': validatedNote,
    }) as String;
  }

  Future<List<Map<String, dynamic>>> listInventoryMovements(
    String partId,
  ) async {
    final validatedPartId = CommerceInputValidator.uuid(partId, 'partId');
    _requireAuthenticated();
    var query = _client
        .from('inventory_movements')
        .select('id, movement_type, quantity, note, created_at')
        .eq('part_id', validatedPartId);
    query = _applyScope(query);
    final rows = await query
        .order('created_at', ascending: false)
        .limit(100);
    return rows
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }


  /// Returns the append-only stock ledger entries consumed by one repair order.
  /// The owner filter is explicit in addition to backend RLS; work-order IDs are
  /// validated before requiring a session so malformed input never reaches SQL.
  Future<List<InventoryMovement>> listWorkOrderInventoryMovements(
    String workOrderId,
  ) async {
    final validatedWorkOrderId =
        CommerceInputValidator.uuid(workOrderId, 'workOrderId');
    _requireAuthenticated();
    var query = _client
        .from('inventory_movements')
        .select(
          'id, part_id, work_order_id, movement_type, quantity, note, created_at',
        )
        .eq('work_order_id', validatedWorkOrderId);
    query = _applyScope(query);
    final rows = await query
        .order('created_at', ascending: false)
        .limit(200);
    return rows
        .map((row) => InventoryMovement.fromJson(
              Map<String, dynamic>.from(row),
            ))
        .toList(growable: false);
  }

  Future<List<InventoryPart>> listInventoryParts() async {
    _requireAuthenticated();
    var query = _client
        .from('parts_inventory')
        .select('id, owner_id, name, quantity, reorder_level, sku');
    query = _applyScope(query);
    final rows = await query
        .order('name', ascending: true)
        .limit(500);
    return rows.map(InventoryPart.fromJson).toList(growable: false);
  }

  Future<String> createPurchaseOrder({
    required String supplierId,
    required List<PurchaseOrderLine> lines,
    String? reference,
    String? notes,
  }) async {
    final validatedSupplierId = CommerceInputValidator.uuid(supplierId, 'supplierId');
    CommerceInputValidator.validatePurchaseOrderLines(lines);
    final validatedReference = _optionalText(reference, 120);
    final validatedNotes = _optionalText(notes, 1000);
    _requireAuthenticated();
    final active = scope;
    final params = {
      'p_supplier_id': validatedSupplierId,
      'p_reference': validatedReference,
      'p_notes': validatedNotes,
      'p_lines': lines.map((line) => {
        'part_id': line.partId,
        'description': line.description,
        'quantity': line.quantity,
        'unit_cost_minor': line.unitCostMinor,
      }).toList(growable: false),
    };
    final id = active != null
        ? await _client.rpc('create_purchase_order_scoped', params: {
            ...params,
            'p_organization_id': active.organizationId,
            'p_branch_id': active.branchId,
          })
        : await _client.rpc('create_purchase_order', params: params);
    return id as String;
  }

  Future<List<PurchaseOrder>> listPurchaseOrders() async {
    _requireAuthenticated();
    var query = _client
        .from('purchase_orders')
        .select('id, supplier_id, reference, status, notes, created_at, lines:purchase_order_lines(id, part_id, description, quantity, received_quantity, unit_cost_minor)');
    query = _applyScope(query);
    final rows = await query
        .order('created_at', ascending: false)
        .limit(300);
    return rows.map((row) => PurchaseOrder.fromJson(
      Map<String, dynamic>.from(row),
    )).toList(growable: false);
  }

  Future<void> submitPurchaseOrder(String purchaseOrderId) async {
    final validatedOrderId = CommerceInputValidator.uuid(purchaseOrderId, 'purchaseOrderId');
    _requireAuthenticated();
    final active = scope;
    if (active != null) {
      await _client.rpc('submit_purchase_order_scoped', params: {
        'p_purchase_order_id': validatedOrderId,
        'p_organization_id': active.organizationId,
        'p_branch_id': active.branchId,
      });
    } else {
      await _client.rpc('submit_purchase_order', params: {
        'p_purchase_order_id': validatedOrderId,
      });
    }
  }

  Future<void> voidInvoice(String invoiceId) async {
    final validatedInvoiceId = CommerceInputValidator.uuid(invoiceId, 'invoiceId');
    _requireAuthenticated();
    final active = scope;
    if (active != null) {
      await _client.rpc('void_workshop_invoice_scoped', params: {
        'p_invoice_id': validatedInvoiceId,
        'p_organization_id': active.organizationId,
        'p_branch_id': active.branchId,
      });
    } else {
      await _client.rpc('void_workshop_invoice', params: {
        'p_invoice_id': validatedInvoiceId,
      });
    }
  }

  Future<void> cancelPurchaseOrder(String purchaseOrderId) async {
    final validatedOrderId = CommerceInputValidator.uuid(purchaseOrderId, 'purchaseOrderId');
    _requireAuthenticated();
    final active = scope;
    if (active != null) {
      await _client.rpc('cancel_purchase_order_scoped', params: {
        'p_purchase_order_id': validatedOrderId,
        'p_organization_id': active.organizationId,
        'p_branch_id': active.branchId,
      });
    } else {
      await _client.rpc('cancel_purchase_order', params: {
        'p_purchase_order_id': validatedOrderId,
      });
    }
  }

  Future<List<Map<String, dynamic>>> listPurchaseOrderReceipts(
    String purchaseOrderId,
  ) async {
    final validatedOrderId = CommerceInputValidator.uuid(purchaseOrderId, 'purchaseOrderId');
    _requireAuthenticated();
    var query = _client
        .from('purchase_order_receipts')
        .select(
          'id, purchase_order_id, purchase_order_line_id, part_id, quantity, received_by, received_at',
        )
        .eq('purchase_order_id', validatedOrderId);
    query = _applyScope(query);
    final rows = await query
        .order('received_at', ascending: false)
        .limit(200);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList(growable: false);
  }

  Future<String> recordInvoicePayment({
    required String invoiceId,
    required int amountMinor,
    required String method,
    String? reference,
  }) async {
    CommerceInputValidator.validatePayment(
      invoiceId: invoiceId,
      amountMinor: amountMinor,
      method: method,
    );
    final validatedInvoiceId = CommerceInputValidator.uuid(invoiceId, 'invoiceId');
    final validatedMethod = CommerceInputValidator.requiredText(
        method, 'method', maxLength: 40);
    final validatedReference = _optionalText(reference, 120);
    _requireAuthenticated();
    final active = scope;
    if (active != null) {
      return await _client.rpc('record_invoice_payment_scoped', params: {
        'p_invoice_id': validatedInvoiceId,
        'p_amount_minor': amountMinor,
        'p_method': validatedMethod,
        'p_reference': validatedReference,
        'p_organization_id': active.organizationId,
        'p_branch_id': active.branchId,
      }) as String;
    }
    return await _client.rpc('record_invoice_payment', params: {
      'p_invoice_id': validatedInvoiceId,
      'p_amount_minor': amountMinor,
      'p_method': validatedMethod,
      'p_reference': validatedReference,
    }) as String;
  }

  Future<List<InvoicePayment>> listInvoicePayments(
    String invoiceId,
  ) async {
    final validatedInvoiceId = CommerceInputValidator.uuid(invoiceId, 'invoiceId');
    _requireAuthenticated();
    var query = _client
        .from('invoice_payments')
        .select()
        .eq('invoice_id', validatedInvoiceId);
    query = _applyScope(query);
    final rows = await query
        .order('paid_at', ascending: false)
        .limit(200);
    return rows.map(InvoicePayment.fromJson).toList(growable: false);
  }
  Future<List<WorkshopSupplier>> listSuppliers() async {
    _requireAuthenticated();
    var query = _client.from('workshop_suppliers').select();
    query = _applyScope(query);
    final rows = await query
        .order('name', ascending: true)
        .limit(500);
    return rows.map(WorkshopSupplier.fromJson).toList(growable: false);
  }

  Future<WorkshopSupplier> createSupplier({
    required String name,
    String? phone,
    String? email,
    String? taxNumber,
    String? notes,
  }) async {
    CommerceInputValidator.validateSupplier(
      name: name, phone: phone, email: email);
    final validatedName = CommerceInputValidator.requiredText(name, 'name', maxLength: 180);
    final validatedPhone = _optionalText(phone, 40);
    final validatedEmail = _optionalText(email, 254);
    final validatedTaxNumber = _optionalText(taxNumber, 80);
    final validatedNotes = _optionalText(notes, 1000);
    final ownerId = _ownerId;
    final row = await _client.from('workshop_suppliers').insert(_withScope({
      'owner_id': ownerId,
      'name': validatedName,
      'phone': validatedPhone,
      'email': validatedEmail,
      'tax_number': validatedTaxNumber,
      'notes': validatedNotes,
    })).select().single();
    return WorkshopSupplier.fromJson(row);
  }

  Future<String> createInvoice({
    required String customerId,
    String? workOrderId,
    required int subtotalMinor,
    required int taxMinor,
    DateTime? dueAt,
  }) async {
    final validatedCustomerId = CommerceInputValidator.uuid(customerId, 'customerId');
    CommerceInputValidator.validateInvoiceTotals(
      subtotalMinor: subtotalMinor,
      taxMinor: taxMinor,
      totalMinor: subtotalMinor + taxMinor,
    );
    final validatedWorkOrderId = workOrderId == null || workOrderId.trim().isEmpty
        ? null
        : CommerceInputValidator.uuid(workOrderId, 'workOrderId');
    _requireAuthenticated();
    final active = scope;
    if (active != null) {
      return await _client.rpc('create_workshop_invoice_scoped', params: {
        'p_customer_id': validatedCustomerId,
        'p_work_order_id': validatedWorkOrderId,
        'p_subtotal_minor': subtotalMinor,
        'p_tax_minor': taxMinor,
        'p_due_at': dueAt?.toUtc().toIso8601String(),
        'p_organization_id': active.organizationId,
        'p_branch_id': active.branchId,
      }) as String;
    }
    return await _client.rpc('create_workshop_invoice', params: {
      'p_customer_id': validatedCustomerId,
      'p_work_order_id': validatedWorkOrderId,
      'p_subtotal_minor': subtotalMinor,
      'p_tax_minor': taxMinor,
      'p_due_at': dueAt?.toUtc().toIso8601String(),
    }) as String;
  }

  Future<List<WorkshopInvoice>> listInvoices() async {
    _requireAuthenticated();
    if (scope == null) {
      await _client.rpc('refresh_overdue_workshop_invoices');
    }
    var query = _client.from('workshop_invoices').select();
    query = _applyScope(query);
    final rows = await query
        .order('issued_at', ascending: false)
        .limit(300);
    return rows.map(WorkshopInvoice.fromJson).toList(growable: false);
  }

  Future<WorkshopFinancialReport> getFinancialSummary({
    required DateTime fromInclusive,
    required DateTime toExclusive,
  }) async {
    _requireAuthenticated();
    CommerceInputValidator.validatePeriod(
      fromInclusive: fromInclusive,
      toExclusive: toExclusive,
    );
    final active = scope;
    final result = active != null
        ? await _client.rpc(
            'get_workshop_financial_summary_scoped',
            params: {
              'p_from': fromInclusive.toUtc().toIso8601String(),
              'p_to': toExclusive.toUtc().toIso8601String(),
              'p_organization_id': active.organizationId,
              'p_branch_id': active.branchId,
            },
          )
        : await _client.rpc(
            'get_workshop_financial_summary',
            params: {
              'p_from': fromInclusive.toUtc().toIso8601String(),
              'p_to': toExclusive.toUtc().toIso8601String(),
            },
          );
    if (result is! Map) {
      throw StateError('استجابة تقرير الحسابات غير صالحة.');
    }
    return WorkshopFinancialReport.fromJson(
      Map<String, dynamic>.from(result),
    );
  }

  Future<List<WorkshopExpense>> listExpenses({
    DateTime? fromInclusive,
    DateTime? toExclusive,
  }) async {
    _requireAuthenticated();
    if (fromInclusive != null && toExclusive != null) {
      CommerceInputValidator.validatePeriod(
        fromInclusive: fromInclusive,
        toExclusive: toExclusive,
      );
    }
    var query = _applyScope(_client.from('workshop_expenses').select());
    if (fromInclusive != null) {
      query = query.gte('spent_at', fromInclusive.toUtc().toIso8601String());
    }
    if (toExclusive != null) {
      query = query.lt('spent_at', toExclusive.toUtc().toIso8601String());
    }
    final rows = await query.order('spent_at', ascending: false).limit(500);
    return rows.map(WorkshopExpense.fromJson).toList(growable: false);
  }

  Future<WorkshopExpense> createExpense({
    required String category,
    required String description,
    required int amountMinor,
    String? supplierId,
    String? reference,
    DateTime? spentAt,
  }) async {
    CommerceInputValidator.validateExpense(
      category: category, description: description, amountMinor: amountMinor);
    final validatedCategory = CommerceInputValidator.requiredText(category, 'category', maxLength: 80);
    final validatedDescription = CommerceInputValidator.requiredText(description, 'description', maxLength: 500);
    final validatedSupplierId = supplierId == null || supplierId.trim().isEmpty
        ? null
        : CommerceInputValidator.uuid(supplierId, 'supplierId');
    final validatedReference = _optionalText(reference, 120);
    _requireAuthenticated();
    final active = scope;
    final expenseId = active != null
        ? await _client.rpc('create_workshop_expense_scoped', params: {
            'p_category': validatedCategory,
            'p_description': validatedDescription,
            'p_amount_minor': amountMinor,
            'p_supplier_id': validatedSupplierId,
            'p_reference': validatedReference,
            'p_spent_at': (spentAt ?? DateTime.now()).toUtc().toIso8601String(),
            'p_organization_id': active.organizationId,
            'p_branch_id': active.branchId,
          }) as String
        : await _client.rpc('create_workshop_expense', params: {
            'p_category': validatedCategory,
            'p_description': validatedDescription,
            'p_amount_minor': amountMinor,
            'p_supplier_id': validatedSupplierId,
            'p_reference': validatedReference,
            'p_spent_at': (spentAt ?? DateTime.now()).toUtc().toIso8601String(),
          }) as String;
    var query = _client
        .from('workshop_expenses')
        .select()
        .eq('id', expenseId);
    if (active != null) {
      query = query
          .eq('organization_id', active.organizationId)
          .eq('branch_id', active.branchId);
    } else {
      query = query.eq('owner_id', _ownerId);
    }
    final row = await query.single();
    return WorkshopExpense.fromJson(row);
  }

  static String? _optionalText(String? value, int maxLength) {
    final normalized = value?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    if (normalized.runes.length > maxLength) {
      throw ArgumentError.value(value, 'value', 'النص أطول من الحد المسموح.');
    }
    return normalized;
  }

}
