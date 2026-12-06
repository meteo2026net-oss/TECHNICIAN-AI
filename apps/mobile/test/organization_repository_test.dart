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
