import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:technician_ai/features/specialties/specialty_entitlement_repository.dart';

void main() {
  late SupabaseClient client;
  late SpecialtyEntitlementRepository repository;

  setUp(() {
    client = SupabaseClient(
      'https://example.supabase.co',
      'test-publishable-key',
    );
    repository = SpecialtyEntitlementRepository(client);
  });

  tearDown(() => client.dispose());

  test('does not request an entitlement without an authenticated user', () {
    expect(
      repository.hasActiveEntitlement(
        organizationId: 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
        specialtyId: 'hvac',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('does not list subscription rows without an authenticated user', () {
    expect(
      repository.listMyEntitlements(
        organizationId: 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
      ),
      throwsA(isA<AuthException>()),
    );
  });
}
