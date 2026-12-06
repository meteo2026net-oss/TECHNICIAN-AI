import 'package:supabase_flutter/supabase_flutter.dart';

import 'commerce_input_validator.dart';
import 'commerce_models.dart';

/// Supabase access for purchasing and workshop accounting.
///
/// The RPCs and tables are design targets in
/// COMMERCE_TRANSACTIONS_RPC_DRAFT.sql and COMMERCE_SCHEMA_DRAFT.sql.
/// They are unavailable until those drafts are reviewed and deployed to the
/// dedicated TECHNICIAN AI Supabase project.
class CommerceRepository {
  CommerceRepository(this._client);

  final SupabaseClient _client;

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
    _requireAuthenticated();
    if (purchaseOrderLineId.trim().isEmpty) {
      throw ArgumentError.value(
        purchaseOrderLineId, 'purchaseOrderLineId');
    }
    if (quantity <= 0) {
      throw ArgumentError.value(quantity, 'quantity');
    }
    return await _client.rpc('receive_purchase_order_line', params: {
      'p_purchase_order_line_id': purchaseOrderLineId,
      'p_quantity': quantity,
    }) as String;
  }

  Future<List<Map<String, dynamic>>> listPurchaseOrderReceipts(
    String purchaseOrderId,
  ) async {
    final rows = await _client
        .from('purchase_order_receipts')
        .select(
          'id, purchase_order_id, purchase_order_line_id, part_id, quantity, received_by, received_at',
        )
        .eq('owner_id', _ownerId)
        .eq('purchase_order_id', purchaseOrderId)
        .order('received_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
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
    _requireAuthenticated();
    return await _client.rpc('record_invoice_payment', params: {
      'p_invoice_id': invoiceId,
      'p_amount_minor': amountMinor,
      'p_method': CommerceInputValidator.requiredText(
        method, 'method', maxLength: 40),
      'p_reference': reference?.trim().isEmpty == true
          ? null
          : reference?.trim(),
    }) as String;
  }

  Future<List<InvoicePayment>> listInvoicePayments(
    String invoiceId,
  ) async {
    final rows = await _client
        .from('invoice_payments')
        .select()
        .eq('owner_id', _ownerId)
        .eq('invoice_id', invoiceId)
        .order('paid_at', ascending: false);
    return rows.map(InvoicePayment.fromJson).toList(growable: false);
  }
}
