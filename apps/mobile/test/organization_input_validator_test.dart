import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/organizations/organization_input_validator.dart';

void main() {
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
}
