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

  test('blocks specialty subscription reads without a session', () {
    expect(
      repository.listMySpecialtySubscriptions('org-1'),
      throwsA(isA<AuthException>()),
    );
  });


  test('rejects malformed organization before entitlement lookup', () async {
    await expectLater(
      repository.hasSpecialtyEntitlement(
        organizationId: 'not-a-uuid',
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
        organizationId: 'org-1',
        memberUserId: 'user-2',
        newRole: 'technician',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks membership suspension without a session', () {
    expect(
      repository.manageMember(
        organizationId: 'org-1',
        memberUserId: 'user-2',
        newStatus: 'suspended',
      ),
      throwsA(isA<AuthException>()),
    );
  });
}
