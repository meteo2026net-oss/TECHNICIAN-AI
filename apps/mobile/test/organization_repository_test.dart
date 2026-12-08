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
      repository.listMySpecialtySubscriptions('00000000-0000-4000-8000-000000000001'),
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
      repository.listMembers('00000000-0000-4000-8000-000000000001'),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks membership audit reads without a session', () {
    expect(
      repository.listMemberEvents('00000000-0000-4000-8000-000000000001'),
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
        organizationId: '00000000-0000-4000-8000-000000000001',
        email: 'not-an-email',
        role: 'technician',
      ),
      throwsFormatException,
    );
  });

  test('rejects owner role in invitation before authentication', () async {
    await expectLater(
      repository.createInvitation(
        organizationId: '00000000-0000-4000-8000-000000000001',
        email: 'tech@example.com',
        role: 'owner',
      ),
      throwsArgumentError,
    );
  });

  test('rejects unsupported membership role before authentication', () async {
    await expectLater(
      repository.manageMember(
        organizationId: '00000000-0000-4000-8000-000000000001',
        memberUserId: '00000000-0000-4000-8000-000000000002',
        newRole: 'superuser',
      ),
      throwsArgumentError,
    );
  });

  test('rejects malformed UUIDs before organization RPC calls', () async {
    await expectLater(
      repository.createInvitation(
        organizationId: 'org-not-uuid',
        email: 'tech@example.com',
        role: 'technician',
      ),
      throwsArgumentError,
    );
    await expectLater(
      repository.acceptInvitation('not-a-uuid'),
      throwsArgumentError,
    );
    await expectLater(
      repository.revokeInvitation('not-a-uuid'),
      throwsArgumentError,
    );
  });

  test('validates organization query identifiers before authentication', () async {
    await expectLater(
      repository.listBranches('not-a-uuid'),
      throwsArgumentError,
    );
    await expectLater(
      repository.listMembers('not-a-uuid'),
      throwsArgumentError,
    );
    await expectLater(
      repository.listInvitations('not-a-uuid'),
      throwsArgumentError,
    );
    await expectLater(
      repository.listMySpecialtySubscriptions('not-a-uuid'),
      throwsArgumentError,
    );
    await expectLater(
      repository.createBranch(
        organizationId: 'not-a-uuid',
        name: 'Main branch',
      ),
      throwsArgumentError,
    );
  });

  test('rejects non-admin invitations without a branch before authentication', () {
    expect(
      repository.createInvitation(
        organizationId: '00000000-0000-4000-8000-000000000001',
        email: 'tech@example.com',
        role: 'technician',
      ),
      throwsArgumentError,
    );
    expect(
      repository.createInvitation(
        organizationId: '00000000-0000-4000-8000-000000000001',
        email: 'accountant@example.com',
        role: 'accountant',
      ),
      throwsArgumentError,
    );
    expect(
      repository.createInvitation(
        organizationId: '00000000-0000-4000-8000-000000000001',
        email: 'manager@example.com',
        role: 'manager',
      ),
      throwsArgumentError,
    );
  });

  test('allows an admin invitation without a branch but still requires authentication', () {
    expect(
      repository.createInvitation(
        organizationId: '00000000-0000-4000-8000-000000000001',
        email: 'admin@example.com',
        role: 'admin',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('still requires authentication for a valid branch-scoped invitation', () {
    expect(
      repository.createInvitation(
        organizationId: '00000000-0000-4000-8000-000000000001',
        email: 'tech@example.com',
        role: 'technician',
        branchId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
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
        organizationId: '00000000-0000-4000-8000-000000000001',
        memberUserId: '00000000-0000-4000-8000-000000000002',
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
