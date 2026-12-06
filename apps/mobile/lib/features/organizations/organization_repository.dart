import 'package:supabase_flutter/supabase_flutter.dart';
import 'organization_models.dart';

class OrganizationRepository {
  OrganizationRepository(this._client);
  final SupabaseClient _client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw const AuthException('يجب تسجيل الدخول أولاً.');
    return id;
  }

  Future<List<OrganizationMembership>> listMyOrganizations() async {
    final rows = await _client.from('organization_members')
      .select('organization_id, role, membership_status, organizations(id, name)')
      .eq('user_id', _userId)
      .eq('membership_status', 'active')
      .order('created_at', ascending: false);
    return rows.map(OrganizationMembership.fromJson).toList();
  }

  Future<String> createOrganization(String name) async {
    final normalized = name.trim();
    if (normalized.isEmpty || normalized.length > 160) {
      throw ArgumentError.value(name, 'name', 'اسم المؤسسة غير صالح');
    }
    final result = await _client.rpc('create_organization_with_owner', params: {'p_name': normalized});
    if (result is! String || result.isEmpty) throw StateError('لم يُرجع الخادم معرّف المؤسسة.');
    return result;
  }

  Future<List<OrganizationBranch>> listBranches(String organizationId) async {
    final rows = await _client.from('branches')
      .select('id, organization_id, name, code, is_default')
      .eq('organization_id', organizationId)
      .order('is_default', ascending: false)
      .order('name');
    return rows.map(OrganizationBranch.fromJson).toList();
  }

  Future<OrganizationBranch> createBranch({required String organizationId, required String name, String? code}) async {
    final normalizedName = name.trim();
    final normalizedCode = code?.trim();
    if (normalizedName.isEmpty || normalizedName.length > 120) {
      throw ArgumentError.value(name, 'name', 'اسم الفرع غير صالح');
    }
    final row = await _client.from('branches').insert({
      'organization_id': organizationId,
      'name': normalizedName,
      'code': normalizedCode == null || normalizedCode.isEmpty ? null : normalizedCode,
    }).select('id, organization_id, name, code, is_default').single();
    return OrganizationBranch.fromJson(row);
  }
}
