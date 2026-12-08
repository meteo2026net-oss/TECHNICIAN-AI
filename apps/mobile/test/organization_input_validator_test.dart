import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/organizations/organization_input_validator.dart';

void main() {
  test('normalizes valid UUID identifiers', () {
    expect(
      OrganizationInputValidator.uuid(
        'AAAAAAAA-AAAA-4AAA-8AAA-AAAAAAAAAAAA',
        field: 'branchId',
      ),
      'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    );
  });

  test('rejects malformed UUID identifiers', () {
    for (final value in [
      'not-a-uuid',
      '{aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa}',
      'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa-extra',
      'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa',
    ]) {
      expect(
        () => OrganizationInputValidator.uuid(value, field: 'branchId'),
        throwsArgumentError,
        reason: 'Expected "$value" to be rejected.',
      );
    }
  });

  group('OrganizationInputValidator.name', () {
    test('trims names and accepts Arabic text', () {
      expect(OrganizationInputValidator.name('  مؤسسة الصيانة  '), 'مؤسسة الصيانة');
    });

    test('rejects empty names', () {
      expect(() => OrganizationInputValidator.name('   '), throwsArgumentError);
    });

    test('counts Unicode code points rather than UTF-16 units', () {
      expect(OrganizationInputValidator.name('🔧', maxLength: 1), '🔧');
    });

    test('rejects names above the configured limit', () {
      expect(() => OrganizationInputValidator.name('ABCD', maxLength: 3), throwsArgumentError);
    });
  });

  group('OrganizationInputValidator.branchCode', () {
    test('normalizes empty codes to null', () {
      expect(OrganizationInputValidator.branchCode('   '), isNull);
      expect(OrganizationInputValidator.branchCode(null), isNull);
    });

    test('trims valid codes', () {
      expect(OrganizationInputValidator.branchCode('  LDN-01  '), 'LDN-01');
    });

    test('rejects codes above the limit', () {
      expect(() => OrganizationInputValidator.branchCode('12345', maxLength: 4), throwsArgumentError);
    });
  });

  group('identifier validation', () {
    test('trims valid identifiers before repository use', () {
      expect(OrganizationInputValidator.id('  org-1  ', field: 'organizationId'), 'org-1');
    });

    test('rejects blank and oversized identifiers', () {
      expect(() => OrganizationInputValidator.id('   '), throwsArgumentError);
      expect(() => OrganizationInputValidator.id('x' * 129), throwsArgumentError);
    });

    test('normalizes optional UUID identifiers', () {
      expect(OrganizationInputValidator.optionalUuid(null), isNull);
      expect(OrganizationInputValidator.optionalUuid('  '), isNull);
      expect(
        OrganizationInputValidator.optionalUuid(
          'AAAAAAAA-AAAA-4AAA-8AAA-AAAAAAAAAAAA',
          field: 'branchId',
        ),
        'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      );
      expect(
        () => OrganizationInputValidator.optionalUuid('branch-1'),
        throwsArgumentError,
      );
    });

    test('normalizes optional branch identifiers', () {
      expect(OrganizationInputValidator.optionalId(null), isNull);
      expect(OrganizationInputValidator.optionalId('  '), isNull);
      expect(OrganizationInputValidator.optionalId(' branch-1 '), 'branch-1');
      expect(() => OrganizationInputValidator.optionalId('x' * 129), throwsArgumentError);
    });
  });


  group('email validation', () {
    test('normalizes valid email addresses', () {
      expect(OrganizationInputValidator.email('  TECH@example.com '), 'tech@example.com');
    });

    test('rejects malformed and oversized email addresses', () {
      expect(() => OrganizationInputValidator.email('not-an-email'), throwsFormatException);
      expect(() => OrganizationInputValidator.email('a' * 321), throwsFormatException);
    });
  });

  group('role validation', () {
    test('accepts supported organization roles', () {
      for (final role in ['admin', 'manager', 'technician', 'accountant', 'viewer']) {
        expect(OrganizationInputValidator.role(role), role);
      }
    });

    test('rejects owner role for invitations and membership edits', () {
      expect(() => OrganizationInputValidator.role('owner'), throwsArgumentError);
    });

    test('rejects unknown roles', () {
      expect(() => OrganizationInputValidator.role('superuser'), throwsArgumentError);
    });
  });
}
