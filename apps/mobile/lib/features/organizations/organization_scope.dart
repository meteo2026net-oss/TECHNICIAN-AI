import 'organization_input_validator.dart';

/// A branch the signed-in member is explicitly assigned to.
///
/// This is a client-side navigation context only. PostgreSQL RLS and every
/// operational RPC must independently verify the same membership and branch.
class OrganizationOperationalScope {
  const OrganizationOperationalScope({
    required this.organizationId,
    required this.organizationName,
    required this.role,
    required this.branchId,
    required this.branchName,
    required this.isDefaultBranch,
  });

  final String organizationId;
  final String organizationName;
  final String role;
  final String branchId;
  final String branchName;
  final bool isDefaultBranch;

  factory OrganizationOperationalScope.fromJson(
    Map<String, dynamic> json,
  ) {
    final organizationId = OrganizationInputValidator.uuid(
      json['organization_id'] as String? ?? '',
      field: 'organizationId',
    );
    final branchOrganizationId = OrganizationInputValidator.uuid(
      json['branch_organization_id'] as String? ?? '',
      field: 'branchOrganizationId',
    );
    if (organizationId != branchOrganizationId) {
      throw const FormatException('الفرع لا يتبع المؤسسة المحددة.');
    }

    final organizationName = _requiredText(
      json['organization_name'],
      'organizationName',
      160,
    );
    final role = _requiredText(json['role'], 'role', 40);
    const allowedRoles = {
      'owner',
      'admin',
      'manager',
      'technician',
      'accountant',
      'viewer',
    };
    if (!allowedRoles.contains(role)) {
      throw const FormatException('دور العضوية غير معروف.');
    }
    final branchId = OrganizationInputValidator.uuid(
      json['branch_id'] as String? ?? '',
      field: 'branchId',
    );
    final branchName = _requiredText(json['branch_name'], 'branchName', 120);
    final isDefault = json['is_default'];
    if (isDefault is! bool) {
      throw const FormatException('حالة الفرع الافتراضي غير صالحة.');
    }

    return OrganizationOperationalScope(
      organizationId: organizationId,
      organizationName: organizationName,
      role: role,
      branchId: branchId,
      branchName: branchName,
      isDefaultBranch: isDefault,
    );
  }

  static String _requiredText(Object? value, String field, int maxLength) {
    if (value is! String) {
      throw FormatException('حقل $field يجب أن يكون نصاً.');
    }
    final normalized = value.trim();
    if (normalized.isEmpty || normalized.runes.length > maxLength) {
      throw FormatException('حقل $field فارغ أو يتجاوز الحد المسموح.');
    }
    return normalized;
  }
}


/// Keeps the current branch when it is still available after refreshing the
/// member's scopes. Falls back to the organization's default branch, then the
/// first permitted scope. An empty list means there is no active scope.
OrganizationOperationalScope? selectOperationalScope({
  required List<OrganizationOperationalScope> scopes,
  OrganizationOperationalScope? preferred,
}) {
  if (scopes.isEmpty) return null;

  if (preferred != null) {
    for (final scope in scopes) {
      if (scope.organizationId == preferred.organizationId &&
          scope.branchId == preferred.branchId) {
        return scope;
      }
    }
  }

  for (final scope in scopes) {
    if (scope.isDefaultBranch) return scope;
  }
  return scopes.first;
}

/// Mirrors the UI's branch visibility rule. It is not a security boundary:
/// PostgreSQL RLS remains responsible for enforcing the same authorization.
class OrganizationScopePolicy {
  const OrganizationScopePolicy._();

  static bool canSelectBranch({
    required String role,
    required String branchId,
    required Set<String> assignedBranchIds,
  }) {
    if (role == 'owner' || role == 'admin') return true;
    return assignedBranchIds.contains(branchId);
  }
}
