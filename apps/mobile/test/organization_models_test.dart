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
  group('OrganizationInvitation', () {
    test('parses invitation role, status, expiry and optional branch', () {
      final invitation = OrganizationInvitation.fromJson({
        'id': 'invite-1',
        'organization_id': 'org-1',
        'invited_email': 'tech@example.com',
        'role': 'technician',
        'status': 'pending',
        'expires_at': '2026-12-13T12:00:00Z',
        'branch_id': 'branch-1',
      });
      expect(invitation.id, 'invite-1');
      expect(invitation.organizationId, 'org-1');
      expect(invitation.email, 'tech@example.com');
      expect(invitation.role, 'technician');
      expect(invitation.status, 'pending');
      expect(invitation.expiresAt, DateTime.parse('2026-12-13T12:00:00Z'));
      expect(invitation.branchId, 'branch-1');
    });

    test('allows an invitation without a branch assignment', () {
      final invitation = OrganizationInvitation.fromJson({
        'id': 'invite-2',
        'organization_id': 'org-1',
        'invited_email': 'viewer@example.com',
        'role': 'viewer',
        'status': 'accepted',
        'expires_at': '2026-12-13T12:00:00Z',
      });
      expect(invitation.branchId, isNull);
      expect(invitation.status, 'accepted');
    });
  });


  group('OrganizationMember', () {
    test('parses member role and suspension status', () {
      final member = OrganizationMember.fromJson({
        'organization_id': 'org-1',
        'user_id': 'user-1',
        'role': 'technician',
        'membership_status': 'suspended',
        'created_at': '2026-12-01T09:30:00Z',
      });
      expect(member.organizationId, 'org-1');
      expect(member.userId, 'user-1');
      expect(member.role, 'technician');
      expect(member.status, 'suspended');
      expect(member.createdAt, DateTime.parse('2026-12-01T09:30:00Z'));
    });
  });


  group('OrganizationMemberEvent', () {
    test('parses an auditable role change event', () {
      final event = OrganizationMemberEvent.fromJson({
        'id': 'event-1',
        'organization_id': 'org-1',
        'member_user_id': 'member-1',
        'actor_user_id': 'admin-1',
        'event_type': 'role_changed',
        'old_role': 'viewer',
        'new_role': 'technician',
        'old_status': 'active',
        'new_status': 'active',
        'created_at': '2026-12-06T11:00:00Z',
      });
      expect(event.eventType, 'role_changed');
      expect(event.oldRole, 'viewer');
      expect(event.newRole, 'technician');
      expect(event.actorUserId, 'admin-1');
    });
  });


  group('SpecialtySubscription', () {
    test('parses a server-managed active specialty subscription', () {
      final subscription = SpecialtySubscription.fromJson({
        'id': 'subscription-1',
        'organization_id': 'org-1',
        'subscriber_user_id': 'user-1',
        'specialty_id': 'hvac',
        'status': 'active',
        'starts_at': '2026-12-01T00:00:00Z',
        'ends_at': '2027-01-01T00:00:00Z',
        'grace_ends_at': null,
      });
      expect(subscription.specialtyId, 'hvac');
      expect(subscription.statusLabelAr, 'نشط');
      expect(subscription.startsAt, DateTime.parse('2026-12-01T00:00:00Z'));
      expect(subscription.endsAt, DateTime.parse('2027-01-01T00:00:00Z'));
      expect(subscription.graceEndsAt, isNull);
    });

    test('parses a grace-period subscription and labels unknown statuses safely', () {
      final subscription = SpecialtySubscription.fromJson({
        'id': 'subscription-2',
        'organization_id': 'org-1',
        'subscriber_user_id': 'user-1',
        'specialty_id': 'computers',
        'status': 'grace_period',
        'starts_at': null,
        'ends_at': '2026-12-01T00:00:00Z',
        'grace_ends_at': '2026-12-10T00:00:00Z',
      });
      expect(subscription.statusLabelAr, 'مهلة سماح');
      expect(subscription.startsAt, isNull);
      expect(subscription.graceEndsAt, DateTime.parse('2026-12-10T00:00:00Z'));
      expect(
        const SpecialtySubscription(
          id: 'x',
          organizationId: 'o',
          subscriberUserId: 'u',
          specialtyId: 'unknown',
          status: 'future_status',
        ).statusLabelAr,
        'حالة غير معروفة',
      );
    });
  });


  group('malformed organization responses', () {
    test('rejects blank and oversized organization identifiers', () {
      expect(
        () => OrganizationBranch.fromJson({
          'id': ' ',
          'organization_id': 'org-1',
          'name': 'الفرع الرئيسي',
        }),
        throwsFormatException,
      );
      expect(
        () => OrganizationBranch.fromJson({
          'id': 'branch-1',
          'organization_id': 'x' * 129,
          'name': 'الفرع الرئيسي',
        }),
        throwsFormatException,
      );
    });

    test('rejects a non-boolean default-branch flag', () {
      expect(
        () => OrganizationBranch.fromJson({
          'id': 'branch-1',
          'organization_id': 'org-1',
          'name': 'الفرع الرئيسي',
          'is_default': 'yes',
        }),
        throwsFormatException,
      );
    });

    test('rejects malformed invitation dates and non-text email', () {
      expect(
        () => OrganizationInvitation.fromJson({
          'id': 'invite-1',
          'organization_id': 'org-1',
          'invited_email': 42,
          'role': 'technician',
          'status': 'pending',
          'expires_at': '2026-12-13T12:00:00Z',
        }),
        throwsFormatException,
      );
      expect(
        () => OrganizationInvitation.fromJson({
          'id': 'invite-1',
          'organization_id': 'org-1',
          'invited_email': 'tech@example.com',
          'role': 'technician',
          'status': 'pending',
          'expires_at': 'not-a-date',
        }),
        throwsFormatException,
      );
    });

    test('rejects malformed optional subscription dates', () {
      expect(
        () => SpecialtySubscription.fromJson({
          'id': 'subscription-1',
          'organization_id': 'org-1',
          'subscriber_user_id': 'user-1',
          'specialty_id': 'hvac',
          'status': 'active',
          'starts_at': 'not-a-date',
          'ends_at': null,
          'grace_ends_at': null,
        }),
        throwsFormatException,
      );
    });
  });

}
