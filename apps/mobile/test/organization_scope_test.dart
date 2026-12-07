import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/organizations/organization_scope.dart';

void main() {
  const valid = <String, dynamic>{
    'organization_id': 'c0000000-0000-4000-8000-00000000000c',
    'branch_organization_id': 'c0000000-0000-4000-8000-00000000000c',
    'organization_name': 'مؤسسة الصيانة',
    'role': 'technician',
    'branch_id': 'd0000000-0000-4000-8000-00000000000d',
    'branch_name': 'الفرع الرئيسي',
    'is_default': true,
  };

  test('parses a valid assigned organization branch scope', () {
    final scope = OrganizationOperationalScope.fromJson(valid);
    expect(scope.organizationId, valid['organization_id']);
    expect(scope.branchId, valid['branch_id']);
    expect(scope.role, 'technician');
    expect(scope.isDefaultBranch, isTrue);
  });

  test('rejects a branch belonging to another organization', () {
    expect(
      () => OrganizationOperationalScope.fromJson({
        ...valid,
        'branch_organization_id':
            'e0000000-0000-4000-8000-00000000000e',
      }),
      throwsFormatException,
    );
  });

  test('rejects malformed organization and branch identifiers', () {
    expect(
      () => OrganizationOperationalScope.fromJson({
        ...valid,
        'organization_id': 'not-a-uuid',
      }),
      throwsArgumentError,
    );
    expect(
      () => OrganizationOperationalScope.fromJson({
        ...valid,
        'branch_id': '',
      }),
      throwsArgumentError,
    );
  });

  test('rejects invalid role, names, and default flag', () {
    expect(
      () => OrganizationOperationalScope.fromJson({
        ...valid,
        'role': '',
      }),
      throwsFormatException,
    );
    expect(
      () => OrganizationOperationalScope.fromJson({
        ...valid,
        'is_default': 'true',
      }),
      throwsFormatException,
    );
    expect(
      () => OrganizationOperationalScope.fromJson({
        ...valid,
        'role': 'superuser',
      }),
      throwsFormatException,
    );
  });
  group('selectOperationalScope', () {
    const mainBranch = OrganizationOperationalScope(
      organizationId: 'c0000000-0000-4000-8000-00000000000c',
      organizationName: 'مؤسسة الصيانة',
      role: 'owner',
      branchId: 'd0000000-0000-4000-8000-00000000000d',
      branchName: 'الفرع الرئيسي',
      isDefaultBranch: true,
    );
    const secondaryBranch = OrganizationOperationalScope(
      organizationId: 'c0000000-0000-4000-8000-00000000000c',
      organizationName: 'مؤسسة الصيانة',
      role: 'owner',
      branchId: 'e0000000-0000-4000-8000-00000000000e',
      branchName: 'الفرع الثاني',
      isDefaultBranch: false,
    );

    test('preserves the selected permitted branch after refresh', () {
      final selected = selectOperationalScope(
        scopes: const [mainBranch, secondaryBranch],
        preferred: secondaryBranch,
      );
      expect(selected?.branchId, secondaryBranch.branchId);
    });

    test('falls back to the default branch when the previous branch is gone',
        () {
      final selected = selectOperationalScope(
        scopes: const [secondaryBranch, mainBranch],
        preferred: OrganizationOperationalScope(
          organizationId: mainBranch.organizationId,
          organizationName: mainBranch.organizationName,
          role: mainBranch.role,
          branchId: 'f0000000-0000-4000-8000-00000000000f',
          branchName: 'فرع لم يعد متاحاً',
          isDefaultBranch: false,
        ),
      );
      expect(selected?.branchId, mainBranch.branchId);
    });

    test('returns null when no operational scope is available', () {
      expect(
        selectOperationalScope(scopes: const [], preferred: mainBranch),
        isNull,
      );
    });

    test('does not preserve a branch from a different organization', () {
      final preferredFromOtherOrganization = OrganizationOperationalScope(
        organizationId: 'f0000000-0000-4000-8000-00000000000f',
        organizationName: 'مؤسسة أخرى',
        role: 'owner',
        branchId: secondaryBranch.branchId,
        branchName: secondaryBranch.branchName,
        isDefaultBranch: false,
      );
      final selected = selectOperationalScope(
        scopes: const [mainBranch, secondaryBranch],
        preferred: preferredFromOtherOrganization,
      );
      expect(selected?.organizationId, mainBranch.organizationId);
      expect(selected?.branchId, mainBranch.branchId);
    });
  });

  group('OrganizationScopePolicy', () {
    test('owner and admin can select any organization branch', () {
      for (final role in ['owner', 'admin']) {
        expect(
          OrganizationScopePolicy.canSelectBranch(
            role: role,
            branchId: 'branch-b',
            assignedBranchIds: {'branch-a'},
          ),
          isTrue,
        );
      }
    });

    test('non-admin roles require an explicit branch assignment', () {
      for (final role in [
        'manager',
        'technician',
        'accountant',
        'viewer',
      ]) {
        expect(
          OrganizationScopePolicy.canSelectBranch(
            role: role,
            branchId: 'branch-a',
            assignedBranchIds: {'branch-a'},
          ),
          isTrue,
          reason: '$role should see its assigned branch',
        );
        expect(
          OrganizationScopePolicy.canSelectBranch(
            role: role,
            branchId: 'branch-b',
            assignedBranchIds: {'branch-a'},
          ),
          isFalse,
          reason: '$role must not see an unassigned branch',
        );
      }
    });

    test('an empty assignment set grants no branch to non-admin roles', () {
      expect(
        OrganizationScopePolicy.canSelectBranch(
          role: 'technician',
          branchId: 'branch-a',
          assignedBranchIds: const {},
        ),
        isFalse,
      );
    });
  });

}
