import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/organizations/organization_models.dart';

void main() {
  group('OrganizationMembership', () {
    test('parses organization relation and role fields', () {
      final membership = OrganizationMembership.fromJson({
        'organization_id': 'org-1',
        'role': 'owner',
        'membership_status': 'active',
        'organizations': {'id': 'org-1', 'name': 'فرع التجربة'},
      });
      expect(membership.organizationId, 'org-1');
      expect(membership.organizationName, 'فرع التجربة');
      expect(membership.role, 'owner');
      expect(membership.status, 'active');
    });

    test('uses a safe label when relation is unavailable', () {
      final membership = OrganizationMembership.fromJson({
        'organization_id': 'org-2',
        'role': 'technician',
        'membership_status': 'active',
        'organizations': null,
      });
      expect(membership.organizationName, 'مؤسسة');
    });
  });

  group('OrganizationBranch', () {
    test('parses main branch and optional code', () {
      final branch = OrganizationBranch.fromJson({
        'id': 'branch-1',
        'organization_id': 'org-1',
        'name': 'الفرع الرئيسي',
        'code': 'MAIN',
        'is_default': true,
      });
      expect(branch.id, 'branch-1');
      expect(branch.organizationId, 'org-1');
      expect(branch.name, 'الفرع الرئيسي');
      expect(branch.code, 'MAIN');
      expect(branch.isDefault, isTrue);
    });

    test('defaults missing optional branch values safely', () {
      final branch = OrganizationBranch.fromJson({
        'id': 'branch-2',
        'organization_id': 'org-1',
        'name': 'فرع جديد',
      });
      expect(branch.code, isNull);
      expect(branch.isDefault, isFalse);
    });
  });
}
