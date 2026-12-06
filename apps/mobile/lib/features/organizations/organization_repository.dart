import 'package:supabase_flutter/supabase_flutter.dart';
import 'organization_models.dart';
import 'organization_input_validator.dart';
import '../specialties/specialty_catalog.dart';

class OrganizationRepository {
  OrganizationRepository(this._client);
  final SupabaseClient _client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw const AuthException('يجب تسجيل الدخول أولاً.');
    return id;
  }

  Future<List<OrganizationMembership>> listMyOrganizations() async {
    final rows = await _client
        .from('organization_members')
        .select('organization_id, role, membership_status, organizations(id, name)')
        .eq('user_id', _userId)
        .eq('membership_status', 'active')
        .order('created_at', ascending: false);
    return rows.map(OrganizationMembership.fromJson).toList();
  }

  /// Lists only the signed-in technician's subscription records in one organization.
  /// The result is informational; each privileged backend operation must enforce
  /// specialty entitlement independently using the server-side helper.
  Future<List<SpecialtySubscription>> listMySpecialtySubscriptions(
    String organizationId,
  ) async {
    final userId = _userId;
    final scopeId = OrganizationInputValidator.id(
      organizationId,
      field: 'organizationId',
    );
    final rows = await _client
        .from('specialty_subscriptions')
        .select(
          'id, organization_id, subscriber_user_id, specialty_id, status, starts_at, ends_at, grace_ends_at',
        )
        .eq('organization_id', scopeId)
        .eq('subscriber_user_id', userId)
        .order('created_at', ascending: false);
    return rows
        .map((row) => SpecialtySubscription.fromJson(
              Map<String, dynamic>.from(row),
            ))
        .toList(growable: false);
  }

  /// Asks the server whether the signed-in technician currently has access
  /// to a specialty in this organization. This is a UI hint only: every
  /// privileged write/read RPC must repeat the entitlement check server-side.
  Future<bool> hasSpecialtyEntitlement({
    required String organizationId,
    required String specialtyId,
  }) async {
    final scopeId = OrganizationInputValidator.id(
      organizationId,
      field: 'organizationId',
    );
    if (SpecialtyCatalog.byId(specialtyId) == null) {
      throw ArgumentError.value(specialtyId, 'specialtyId', 'Unknown specialty');
    }
    _userId;
    final result = await _client.rpc(
      'has_active_specialty_entitlement',
      params: {
        'p_organization_id': scopeId,
        'p_specialty_id': specialtyId,
      },
    );
    if (result is! bool) {
      throw StateError('لم يُرجع الخادم نتيجة صلاحية تخصص صالحة.');
    }
    return result;
  }

  Future<String> createOrganization(String name) async {
    final normalized = OrganizationInputValidator.name(name);
    final result = await _client.rpc(
      'create_organization_with_owner',
      params: {'p_name': normalized},
    );
    if (result is! String || result.isEmpty) {
      throw StateError('لم يُرجع الخادم معرّف المؤسسة.');
    }
    return result;
  }

  Future<List<OrganizationBranch>> listBranches(String organizationId) async {
    _userId;
    final scopeId = OrganizationInputValidator.id(organizationId, field: 'organizationId');
    final rows = await _client
        .from('branches')
        .select('id, organization_id, name, code, is_default')
        .eq('organization_id', scopeId)
        .order('is_default', ascending: false)
        .order('name');
    return rows.map(OrganizationBranch.fromJson).toList();
  }

  Future<OrganizationBranch> createBranch({
    required String organizationId,
    required String name,
    String? code,
  }) async {
    _userId;
    final scopeId = OrganizationInputValidator.id(organizationId, field: 'organizationId');
    final normalizedName =
        OrganizationInputValidator.name(name, maxLength: 120);
    final normalizedCode = OrganizationInputValidator.branchCode(code);
    final row = await _client.from('branches').insert({
      'organization_id': scopeId,
      'name': normalizedName,
      'code': normalizedCode,
    }).select('id, organization_id, name, code, is_default').single();
    return OrganizationBranch.fromJson(row);
  }

  Future<List<OrganizationMember>> listMembers(String organizationId) async {
    _userId;
    final scopeId = OrganizationInputValidator.id(organizationId, field: 'organizationId');
    final rows = await _client
        .from('organization_members')
        .select('organization_id, user_id, role, membership_status, created_at')
        .eq('organization_id', scopeId)
        .order('created_at');
    return rows.map(OrganizationMember.fromJson).toList(growable: false);
  }

  Future<List<OrganizationMemberEvent>> listMemberEvents(
    String organizationId,
  ) async {
    _userId;
    final scopeId = OrganizationInputValidator.id(organizationId, field: 'organizationId');
    final rows = await _client
        .from('organization_member_events')
        .select(
          'id, organization_id, member_user_id, actor_user_id, event_type, old_role, new_role, old_status, new_status, created_at',
        )
        .eq('organization_id', scopeId)
        .order('created_at', ascending: false)
        .limit(100);
    return rows
        .map(OrganizationMemberEvent.fromJson)
        .toList(growable: false);
  }

  Future<void> manageMember({
    required String organizationId,
    required String memberUserId,
    String? newRole,
    String? newStatus,
  }) async {
    _userId;
    final scopeId = OrganizationInputValidator.id(organizationId, field: 'organizationId');
    final memberId = OrganizationInputValidator.id(memberUserId, field: 'memberUserId');
    const roles = {'admin', 'manager', 'technician', 'accountant', 'viewer'};
    const statuses = {'active', 'suspended'};
    if (newRole != null && !roles.contains(newRole)) {
      throw ArgumentError.value(newRole, 'newRole');
    }
    if (newStatus != null && !statuses.contains(newStatus)) {
      throw ArgumentError.value(newStatus, 'newStatus');
    }
    if (newRole == null && newStatus == null) {
      throw ArgumentError('At least one membership change is required.');
    }
    await _client.rpc('manage_organization_member', params: {
      'p_organization_id': scopeId,
      'p_member_user_id': memberId,
      'p_new_role': newRole,
      'p_new_status': newStatus,
    });
  }

  Future<List<OrganizationInvitation>> listInvitations(
    String organizationId,
  ) async {
    _userId;
    final scopeId = OrganizationInputValidator.id(organizationId, field: 'organizationId');
    final rows = await _client
        .from('organization_invitations')
        .select(
          'id, organization_id, invited_email, role, status, expires_at, branch_id',
        )
        .eq('organization_id', scopeId)
        .order('created_at', ascending: false)
        .limit(100);
    return rows
        .map(OrganizationInvitation.fromJson)
        .toList(growable: false);
  }

  Future<String> createInvitation({
    required String organizationId,
    required String email,
    required String role,
    String? branchId,
  }) async {
    _userId;
    final scopeId = OrganizationInputValidator.id(organizationId, field: 'organizationId');
    final normalizedBranchId = OrganizationInputValidator.optionalId(branchId, field: 'branchId');
    final normalizedEmail = email.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
            .hasMatch(normalizedEmail) ||
        normalizedEmail.length > 320) {
      throw const FormatException('أدخل بريداً إلكترونياً صحيحاً.');
    }
    const roles = {'admin', 'manager', 'technician', 'accountant', 'viewer'};
    if (!roles.contains(role)) {
      throw ArgumentError.value(role, 'role');
    }
    final result = await _client.rpc(
      'create_organization_invitation',
      params: {
        'p_organization_id': scopeId,
        'p_invited_email': normalizedEmail,
        'p_role': role,
        'p_branch_id': normalizedBranchId,
      },
    );
    if (result is! String || result.isEmpty) {
      throw StateError('لم يُرجع الخادم معرّف الدعوة.');
    }
    return result;
  }

  Future<void> revokeInvitation(String invitationId) async {
    _userId;
    final normalizedId = OrganizationInputValidator.id(invitationId, field: 'invitationId');
    await _client.rpc(
      'revoke_organization_invitation',
      params: {'p_invitation_id': normalizedId},
    );
  }

  Future<String> acceptInvitation(String invitationId) async {
    _userId;
    final normalizedId = OrganizationInputValidator.id(invitationId, field: 'invitationId');
    final result = await _client.rpc(
      'accept_organization_invitation',
      params: {'p_invitation_id': normalizedId},
    );
    if (result is! String || result.isEmpty) {
      throw StateError('تعذر قبول الدعوة.');
    }
    return result;
  }
}
