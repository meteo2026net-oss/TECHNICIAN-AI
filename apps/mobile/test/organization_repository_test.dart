import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:technician_ai/features/organizations/organization_repository.dart';

void main() {
  late SupabaseClient client;
  late OrganizationRepository repository;

  setUp(() {
    client = SupabaseClient(
      'https://example.supabase.co',
      'test-publishable-key',
    );
    repository = OrganizationRepository(client);
  });

  tearDown(() => client.dispose());

  test('blocks operational scope reads without a session', () {
    expect(
      repository.listMyOperationalScopes(),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks specialty subscription reads without a session', () {
    expect(
      repository.listMySpecialtySubscriptions('org-1'),
      throwsA(isA<AuthException>()),
    );
  });


  test('rejects malformed organization before entitlement lookup', () async {
    await expectLater(
      repository.hasSpecialtyEntitlement(
        organizationId: '   ',
        specialtyId: 'hvac',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects unknown specialty before entitlement lookup', () async {
    await expectLater(
      repository.hasSpecialtyEntitlement(
        organizationId: '00000000-0000-4000-8000-000000000001',
        specialtyId: 'unknown-specialty',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('requires an authenticated user for entitlement lookup', () async {
    expect(
      repository.hasSpecialtyEntitlement(
        organizationId: '00000000-0000-4000-8000-000000000001',
        specialtyId: 'hvac',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('rejects malformed organization before specialty preference read', () async {
    await expectLater(
      repository.listMySpecialtyPreferences('not-a-uuid'),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('requires authentication to read specialty preferences', () {
    expect(
      repository.listMySpecialtyPreferences(
        '00000000-0000-4000-8000-000000000001',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('rejects unknown specialty before saving preferences', () async {
    await expectLater(
      repository.saveMySpecialtyPreferences(
        organizationId: '00000000-0000-4000-8000-000000000001',
        specialtyIds: ['hvac', 'unknown-specialty'],
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('requires authentication to save valid specialty preferences', () {
    expect(
      repository.saveMySpecialtyPreferences(
        organizationId: '00000000-0000-4000-8000-000000000001',
        specialtyIds: ['hvac', 'smartphones'],
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks organization member reads without a session', () {
    expect(
      repository.listMembers('org-1'),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks membership audit reads without a session', () {
    expect(
      repository.listMemberEvents('org-1'),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks membership role changes without a session', () {
    expect(
      repository.manageMember(
        organizationId: '00000000-0000-4000-8000-000000000001',
        memberUserId: '00000000-0000-4000-8000-000000000002',
        newRole: 'technician',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks membership suspension without a session', () {
    expect(
      repository.manageMember(
        organizationId: '00000000-0000-4000-8000-000000000001',
        memberUserId: '00000000-0000-4000-8000-000000000002',
        newStatus: 'suspended',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('rejects malformed invitation email before authentication', () async {
    await expectLater(
      repository.createInvitation(
        organizationId: 'org-1',
        email: 'not-an-email',
        role: 'technician',
      ),
      throwsFormatException,
    );
  });

  test('rejects owner role in invitation before authentication', () async {
    await expectLater(
      repository.createInvitation(
        organizationId: 'org-1',
        email: 'tech@example.com',
        role: 'owner',
      ),
      throwsArgumentError,
    );
  });

  test('rejects unsupported membership role before authentication', () async {
    await expectLater(
      repository.manageMember(
        organizationId: 'org-1',
        memberUserId: 'user-2',
        newRole: 'superuser',
      ),
      throwsArgumentError,
    );
  });

  test('still requires authentication for a valid invitation', () {
    expect(
      repository.createInvitation(
        organizationId: 'org-1',
        email: 'tech@example.com',
        role: 'technician',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('requires authentication to create a branch', () {
    expect(
      repository.createBranch(
        organizationId: '00000000-0000-4000-8000-000000000001',
        name: 'Service branch',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks member branch reads without a session', () {
    expect(
      repository.listMemberBranchIds(
        organizationId: 'org-1',
        memberUserId: 'user-2',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('rejects empty branch identifiers before authentication', () async {
    await expectLater(
      repository.setMemberBranches(
        organizationId: '00000000-0000-4000-8000-000000000001',
        memberUserId: '00000000-0000-4000-8000-000000000002',
        branchIds: {''},
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects malformed UUID branch identifiers before authentication', () async {
    await expectLater(
      repository.setMemberBranches(
        organizationId: '00000000-0000-4000-8000-000000000001',
        memberUserId: '00000000-0000-4000-8000-000000000002',
        branchIds: {'not-a-uuid'},
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('requires authentication to replace member branch scope', () {
    expect(
      repository.setMemberBranches(
        organizationId: '00000000-0000-4000-8000-000000000001',
        memberUserId: '00000000-0000-4000-8000-000000000002',
        branchIds: const {},
      ),
      throwsA(isA<AuthException>()),
    );
  });
}
