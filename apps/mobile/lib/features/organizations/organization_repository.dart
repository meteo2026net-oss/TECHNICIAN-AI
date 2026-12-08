import 'package:supabase_flutter/supabase_flutter.dart';
import 'organization_models.dart';
import 'organization_scope.dart';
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

  /// Lists organization branches explicitly assigned to the signed-in member.
  ///
  /// Unassigned branches are intentionally omitted. The result is only the
  /// active UI context; backend RLS/RPC authorization remains authoritative.
  Future<List<OrganizationOperationalScope>> listMyOperationalScopes() async {
    final memberships = await listMyOrganizations();
    if (memberships.isEmpty) return const [];

    final userId = _userId;
    final organizationIds =
        memberships.map((membership) => membership.organizationId).toList();
    final assignmentRows = await _client
        .from('branch_members')
        .select('organization_id, branch_id')
        .eq('user_id', userId)
        .inFilter('organization_id', organizationIds);

    final assignedByOrganization = <String, Set<String>>{};
    for (final row in assignmentRows) {
      final organizationId = OrganizationInputValidator.uuid(
        row['organization_id'] as String? ?? '',
        field: 'organizationId',
      );
      final branchId = OrganizationInputValidator.uuid(
        row['branch_id'] as String? ?? '',
        field: 'branchId',
      );
      assignedByOrganization.putIfAbsent(organizationId, () => <String>{})
        .add(branchId);
    }
    final branchRows = await _client
        .from('branches')
        .select('id, organization_id, name, is_default')
        .inFilter('organization_id', organizationIds);

    final membershipByOrganization = {
      for (final membership in memberships)
        membership.organizationId: membership,
    };
    final scopes = <OrganizationOperationalScope>[];
    for (final row in branchRows) {
      final branchId = row['id'] as String?;
      final organizationId = row['organization_id'] as String?;
      if (branchId == null || organizationId == null) continue;
      final membership = membershipByOrganization[organizationId];
      if (membership == null) continue;
      if (!OrganizationScopePolicy.canSelectBranch(
        role: membership.role,
        branchId: branchId,
        assignedBranchIds:
            assignedByOrganization[organizationId] ?? const <String>{},
      )) {
        continue;
      }

      scopes.add(OrganizationOperationalScope.fromJson({
        'organization_id': membership.organizationId,
        'branch_organization_id': organizationId,
        'organization_name': membership.organizationName,
        'role': membership.role,
        'branch_id': branchId,
        'branch_name': row['name'],
        'is_default': row['is_default'],
      }));
    }
    scopes.sort((a, b) {
      final organizationOrder =
          a.organizationName.compareTo(b.organizationName);
      if (organizationOrder != 0) return organizationOrder;
      if (a.isDefaultBranch != b.isDefaultBranch) {
        return a.isDefaultBranch ? -1 : 1;
      }
      return a.branchName.compareTo(b.branchName);
    });
    return scopes;
  }

  /// Lists only the signed-in technician's subscription records in one organization.
  /// The result is informational; each privileged backend operation must enforce
  /// specialty entitlement independently using the server-side helper.
  Future<List<SpecialtySubscription>> listMySpecialtySubscriptions(
    String organizationId,
  ) async {
    final scopeId = OrganizationInputValidator.uuid(
      organizationId,
      field: 'organizationId',
    );
    final userId = _userId;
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
    final scopeId = OrganizationInputValidator.uuid(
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

  /// Loads the signed-in member's selected specialties for one active organization.
  /// Preferences are navigation defaults only and never grant paid access.
  Future<List<String>> listMySpecialtyPreferences(
    String organizationId,
  ) async {
    final scopeId = OrganizationInputValidator.uuid(
      organizationId,
      field: 'organizationId',
    );
    _userId;
    final result = await _client.rpc(
      'get_my_specialty_preferences',
      params: {'p_organization_id': scopeId},
    );
    if (result is! List) {
      throw StateError('لم يُرجع الخادم قائمة تخصصات صالحة.');
    }
    final ids = result.map((value) {
      if (value is! String) {
        throw const FormatException('معرّف التخصص المحفوظ غير صالح.');
      }
      return value;
    }).toList(growable: false);
    return SpecialtyCatalog.resolveSelection(ids)
        .map((item) => item.id)
        .toList(growable: false);
  }

  /// Atomically replaces the caller's specialty preferences.
  /// This operation cannot create or modify a paid specialty subscription.
  Future<List<String>> saveMySpecialtyPreferences({
    required String organizationId,
    required Iterable<String> specialtyIds,
  }) async {
    final scopeId = OrganizationInputValidator.uuid(
      organizationId,
      field: 'organizationId',
    );
    final normalized = SpecialtyCatalog.resolveSelection(specialtyIds)
        .map((item) => item.id)
        .toList(growable: false);
    _userId;
    final result = await _client.rpc(
      'set_my_specialty_preferences',
      params: {
        'p_organization_id': scopeId,
        'p_specialty_ids': normalized,
      },
    );
    if (result is! List) {
      throw StateError('لم يؤكد الخادم حفظ التخصصات.');
    }
    final saved = result.map((value) {
      if (value is! String) {
        throw const FormatException('معرّف التخصص المحفوظ غير صالح.');
      }
      return value;
    }).toList(growable: false);
    return SpecialtyCatalog.resolveSelection(saved)
        .map((item) => item.id)
        .toList(growable: false);
  }

  Future<String> createOrganization(String name) async {
    final normalized = OrganizationInputValidator.name(name);
    final result = await _client.rpc(
      'create_organization_with_owner',
      params: {'p_name': normalized},
    );
    if (result is! String) {
      throw StateError('لم يُرجع الخادم معرّف المؤسسة.');
    }
    return OrganizationInputValidator.uuid(result, field: 'organizationId');
  }

  Future<List<OrganizationBranch>> listBranches(String organizationId) async {
    final scopeId = OrganizationInputValidator.uuid(
      organizationId,
      field: 'organizationId',
    );
    _userId;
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
    final scopeId = OrganizationInputValidator.uuid(
      organizationId,
      field: 'organizationId',
    );
    final normalizedName =
        OrganizationInputValidator.name(name, maxLength: 120);
    final normalizedCode = OrganizationInputValidator.branchCode(code);
    _userId;
    final result = await _client.rpc(
      'create_organization_branch',
      params: {
        'p_organization_id': scopeId,
        'p_name': normalizedName,
        'p_code': normalizedCode,
      },
    );
    if (result is! Map) {
      throw StateError('لم يُرجع الخادم بيانات الفرع المنشأ.');
    }
    return OrganizationBranch.fromJson(Map<String, dynamic>.from(result));
  }

  Future<List<OrganizationMember>> listMembers(String organizationId) async {
    final scopeId = OrganizationInputValidator.uuid(
      organizationId,
      field: 'organizationId',
    );
    _userId;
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
    final scopeId = OrganizationInputValidator.uuid(
      organizationId,
      field: 'organizationId',
    );
    _userId;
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


  /// Returns the assigned branches for a member. RLS exposes other members'
  /// assignments only to authorized organization managers.
  Future<Set<String>> listMemberBranchIds({
    required String organizationId,
    required String memberUserId,
  }) async {
    final scopeId = OrganizationInputValidator.uuid(
      organizationId,
      field: 'organizationId',
    );
    final memberId = OrganizationInputValidator.uuid(
      memberUserId,
      field: 'memberUserId',
    );
    _userId;
    final rows = await _client
        .from('branch_members')
        .select('branch_id')
        .eq('organization_id', scopeId)
        .eq('user_id', memberId);
    return rows
        .map((row) => OrganizationInputValidator.uuid(
              row['branch_id'] as String,
              field: 'branchId',
            ))
        .toSet();
  }

  /// Replaces a member's branch scope atomically and records each change.
  Future<void> setMemberBranches({
    required String organizationId,
    required String memberUserId,
    required Set<String> branchIds,
  }) async {
    final scopeId = OrganizationInputValidator.uuid(
      organizationId,
      field: 'organizationId',
    );
    final memberId = OrganizationInputValidator.uuid(
      memberUserId,
      field: 'memberUserId',
    );
    final normalizedBranchIds = branchIds
        .map((id) => OrganizationInputValidator.uuid(id, field: 'branchId'))
        .toList(growable: false);
    _userId;
    await _client.rpc('set_organization_member_branches', params: {
      'p_organization_id': scopeId,
      'p_member_user_id': memberId,
      'p_branch_ids': normalizedBranchIds,
    });
  }

  Future<void> manageMember({
    required String organizationId,
    required String memberUserId,
    String? newRole,
    String? newStatus,
  }) async {
    final scopeId = OrganizationInputValidator.uuid(organizationId, field: 'organizationId');
    final memberId = OrganizationInputValidator.uuid(memberUserId, field: 'memberUserId');
    const statuses = {'active', 'suspended'};
    if (newRole != null) OrganizationInputValidator.role(newRole);
    if (newStatus != null && !statuses.contains(newStatus)) {
      throw ArgumentError.value(newStatus, 'newStatus');
    }
    if (newRole == null && newStatus == null) {
      throw ArgumentError('At least one membership change is required.');
    }
    _userId;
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
    final scopeId = OrganizationInputValidator.uuid(
      organizationId,
      field: 'organizationId',
    );
    _userId;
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
    final scopeId = OrganizationInputValidator.uuid(organizationId, field: 'organizationId');
    final normalizedBranchId = OrganizationInputValidator.optionalUuid(branchId, field: 'branchId');
    final normalizedEmail = OrganizationInputValidator.email(email);
    final normalizedRole = OrganizationInputValidator.role(role);
    if (normalizedRole != 'admin' && normalizedBranchId == null) {
      throw ArgumentError.value(
        branchId,
        'branchId',
        'يجب تحديد فرع لكل عضو لا يحمل دور مسؤول المؤسسة.',
      );
    }
    _userId;
    final result = await _client.rpc(
      'create_organization_invitation',
      params: {
        'p_organization_id': scopeId,
        'p_invited_email': normalizedEmail,
        'p_role': normalizedRole,
        'p_branch_id': normalizedBranchId,
      },
    );
    if (result is! String) {
      throw StateError('لم يُرجع الخادم معرّف الدعوة.');
    }
    return OrganizationInputValidator.uuid(result, field: 'invitationId');
  }

  Future<void> revokeInvitation(String invitationId) async {
    final normalizedId = OrganizationInputValidator.uuid(invitationId, field: 'invitationId');
    _userId;
    await _client.rpc(
      'revoke_organization_invitation',
      params: {'p_invitation_id': normalizedId},
    );
  }

  Future<String> acceptInvitation(String invitationId) async {
    final normalizedId = OrganizationInputValidator.uuid(invitationId, field: 'invitationId');
    _userId;
    final result = await _client.rpc(
      'accept_organization_invitation',
      params: {'p_invitation_id': normalizedId},
    );
    if (result is! String) {
      throw StateError('تعذر قبول الدعوة.');
    }
    return OrganizationInputValidator.uuid(result, field: 'organizationId');
  }
}
