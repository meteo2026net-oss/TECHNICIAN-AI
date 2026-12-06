import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/workshop/workshop_input_validator.dart';

void main() {
  group('WorkshopInputValidator.requiredText', () {
    test('trims surrounding whitespace', () {
      expect(
        WorkshopInputValidator.requiredText('  Customer name  ', 'name'),
        'Customer name',
      );
    });

    test('rejects blank values', () {
      expect(
        () => WorkshopInputValidator.requiredText('   ', 'name'),
        throwsArgumentError,
      );
    });

    test('rejects values above the configured limit', () {
      expect(
        () => WorkshopInputValidator.requiredText(
          'abcd',
          'name',
          maxLength: 3,
        ),
        throwsArgumentError,
      );
    });

    test('counts an emoji as one Unicode character', () {
      expect(
        WorkshopInputValidator.requiredText('😀😀', 'name', maxLength: 2),
        '😀😀',
      );
    });

    test('accepts a value exactly at the configured limit', () {
      expect(
        WorkshopInputValidator.requiredText('abc', 'name', maxLength: 3),
        'abc',
      );
    });
  });

  group('WorkshopInputValidator.optionalText', () {
    test('normalizes null and whitespace-only values to null', () {
      expect(WorkshopInputValidator.optionalText(null), isNull);
      expect(WorkshopInputValidator.optionalText('   '), isNull);
    });

    test('trims a non-empty optional value', () {
      expect(
        WorkshopInputValidator.optionalText('  note  '),
        'note',
      );
    });

    test('rejects values above the configured limit', () {
      expect(
        () => WorkshopInputValidator.optionalText('abcd', maxLength: 3),
        throwsArgumentError,
      );
    });

    test('counts an emoji as one Unicode character', () {
      expect(
        WorkshopInputValidator.optionalText('😀😀', maxLength: 2),
        '😀😀',
      );
    });

    test('accepts a value exactly at the configured limit', () {
      expect(
        WorkshopInputValidator.optionalText('abc', maxLength: 3),
        'abc',
      );
    });
  });
}
