import 'package:supabase_flutter/supabase_flutter.dart';

import 'specialty_entitlement.dart';
import 'specialty_catalog.dart';

/// Reads subscription state and asks the database to authorize specialty use.
/// Client-side dates are presentation hints only; this RPC is authoritative.
class SpecialtyEntitlementRepository {
  SpecialtyEntitlementRepository(this._client);

  final SupabaseClient _client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw const AuthException('يجب تسجيل الدخول أولاً.');
    }
    return id;
  }

  String _organizationId(String value) {
    const uuidPattern =
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$';
    if (!RegExp(uuidPattern).hasMatch(value.trim())) {
      throw ArgumentError.value(value, 'organizationId', 'معرّف المؤسسة غير صالح.');
    }
    return value.trim().toLowerCase();
  }

  Future<bool> hasActiveEntitlement({
    required String organizationId,
    required String specialtyId,
  }) async {
    final userId = _userId;
    final orgId = _organizationId(organizationId);
    if (SpecialtyCatalog.byId(specialtyId) == null) {
      throw ArgumentError.value(specialtyId, 'specialtyId', 'تخصص غير معروف.');
    }

    final result = await _client.rpc(
      'has_active_specialty_entitlement',
      params: {
        'p_organization_id': orgId,
        'p_specialty_id': specialtyId,
      },
    );
    if (result is! bool) {
      throw const FormatException('استجابة صلاحية التخصص غير صالحة.');
    }
    // The RPC binds the caller to auth.uid(); this local read also ensures
    // this repository never makes an entitlement request anonymously.
    if (userId.isEmpty) {
      throw const AuthException('جلسة المستخدم غير صالحة.');
    }
    return result;
  }

  Future<List<SpecialtyEntitlement>> listMyEntitlements({
    required String organizationId,
  }) async {
    final userId = _userId;
    final orgId = _organizationId(organizationId);
    final rows = await _client
        .from('specialty_subscriptions')
        .select()
        .eq('organization_id', orgId)
        .eq('subscriber_user_id', userId)
        .order('specialty_id', ascending: true);
    return rows
        .map(SpecialtyEntitlement.fromJson)
        .toList(growable: false);
  }
}
