import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/specialties/specialty_entitlement.dart';

void main() {
  final now = DateTime.utc(2026, 12, 6, 12);

  SpecialtyEntitlement entitlement({
    String status = 'active',
    DateTime? startsAt,
    DateTime? endsAt,
    DateTime? graceEndsAt,
  }) => SpecialtyEntitlement(
    organizationId: 'org-1',
    subscriberUserId: 'user-1',
    specialtyId: 'hvac',
    status: status,
    startsAt: startsAt,
    endsAt: endsAt,
    graceEndsAt: graceEndsAt,
  );

  group('SpecialtyEntitlement display state', () {
    test('active subscription within its dates is display-active', () {
      expect(entitlement(
        startsAt: DateTime.utc(2026, 12, 1),
        endsAt: DateTime.utc(2027, 1, 1),
      ).isDisplayActiveAt(now), isTrue);
    });

    test('future subscription is not display-active yet', () {
      expect(entitlement(
        startsAt: DateTime.utc(2026, 12, 7),
      ).isDisplayActiveAt(now), isFalse);
    });

    test('expired active subscription is not display-active', () {
      expect(entitlement(
        endsAt: DateTime.utc(2026, 12, 5),
      ).isDisplayActiveAt(now), isFalse);
    });

    test('trialing subscription is display-active before its end', () {
      expect(entitlement(
        status: 'trialing',
        endsAt: DateTime.utc(2026, 12, 8),
      ).isDisplayActiveAt(now), isTrue);
    });

    test('grace period requires a future grace end', () {
      expect(entitlement(
        status: 'grace_period',
        graceEndsAt: DateTime.utc(2026, 12, 7),
      ).isDisplayActiveAt(now), isTrue);
      expect(entitlement(
        status: 'grace_period',
        graceEndsAt: DateTime.utc(2026, 12, 5),
      ).isDisplayActiveAt(now), isFalse);
    });

    test('cancelled and expired states are never display-active', () {
      expect(entitlement(status: 'cancelled').isDisplayActiveAt(now), isFalse);
      expect(entitlement(status: 'expired').isDisplayActiveAt(now), isFalse);
    });

    test('parses trusted subscription response dates', () {
      final parsed = SpecialtyEntitlement.fromJson({
        'organization_id': 'org-1',
        'subscriber_user_id': 'user-1',
        'specialty_id': 'hvac',
        'status': 'active',
        'starts_at': '2026-12-01T00:00:00Z',
        'ends_at': '2027-01-01T00:00:00Z',
        'grace_ends_at': null,
      });
      expect(parsed.specialtyId, 'hvac');
      expect(parsed.startsAt, DateTime.utc(2026, 12, 1));
      expect(parsed.endsAt, DateTime.utc(2027, 1, 1));
      expect(parsed.graceEndsAt, isNull);
    });

    test('rejects missing or blank required identity fields', () {
      for (final field in [
        'organization_id',
        'subscriber_user_id',
        'specialty_id',
        'status',
      ]) {
        final json = <String, dynamic>{
          'organization_id': 'org-1',
          'subscriber_user_id': 'user-1',
          'specialty_id': 'hvac',
          'status': 'active',
        }..[field] = '  ';

        expect(
          () => SpecialtyEntitlement.fromJson(json),
          throwsFormatException,
          reason: 'Field $field must be a non-empty string',
        );
      }
    });

    test('rejects non-string optional date values', () {
      expect(
        () => SpecialtyEntitlement.fromJson({
          'organization_id': 'org-1',
          'subscriber_user_id': 'user-1',
          'specialty_id': 'hvac',
          'status': 'active',
          'starts_at': 123,
        }),
        throwsFormatException,
      );
    });

    test('treats the exact subscription end as inactive', () {
      expect(
        entitlement(endsAt: now).isDisplayActiveAt(now),
        isFalse,
      );
    });

    test('rejects malformed date values', () {
      expect(
        () => SpecialtyEntitlement.fromJson({
          'organization_id': 'org-1',
          'subscriber_user_id': 'user-1',
          'specialty_id': 'hvac',
          'status': 'active',
          'starts_at': 'not-a-date',
        }),
        throwsFormatException,
      );
    });
  });
}
