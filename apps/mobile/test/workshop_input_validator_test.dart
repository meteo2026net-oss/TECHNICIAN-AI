import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/workshop/workshop_input_validator.dart';

void main() {

  group('WorkshopInputValidator.uuid', () {
    test('normalizes valid UUIDs to lowercase', () {
      expect(
        WorkshopInputValidator.uuid(
          ' AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE ',
          'id',
        ),
        'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
      );
    });

    test('rejects blank and malformed identifiers', () {
      expect(
        () => WorkshopInputValidator.uuid(' ', 'id'),
        throwsArgumentError,
      );
      expect(
        () => WorkshopInputValidator.uuid('not-a-uuid', 'id'),
        throwsArgumentError,
      );
      expect(
        () => WorkshopInputValidator.uuid(
          'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee-extra',
          'id',
        ),
        throwsArgumentError,
      );
    });
  });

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
  group('WorkshopInputValidator.optionalEmail', () {
    test('normalizes blank optional email to null', () {
      expect(WorkshopInputValidator.optionalEmail(null), isNull);
      expect(WorkshopInputValidator.optionalEmail('   '), isNull);
    });

    test('trims a valid email address', () {
      expect(
        WorkshopInputValidator.optionalEmail('  customer@example.com  '),
        'customer@example.com',
      );
    });

    test('rejects malformed email addresses', () {
      expect(
        () => WorkshopInputValidator.optionalEmail('not-an-email'),
        throwsArgumentError,
      );
      expect(
        () => WorkshopInputValidator.optionalEmail('customer@invalid'),
        throwsArgumentError,
      );
    });

    test('rejects email addresses longer than 254 characters', () {
      final localPart = List.filled(250, 'a').join();
      expect(
        () => WorkshopInputValidator.optionalEmail('$localPart@example.com'),
        throwsArgumentError,
      );
    });
  });

  group('WorkshopInputValidator stock quantities', () {
    test('accepts positive stock movement quantities', () {
      expect(WorkshopInputValidator.positiveQuantity(1, 'quantity'), 1);
      expect(WorkshopInputValidator.positiveQuantity(250, 'quantity'), 250);
      expect(
        WorkshopInputValidator.positiveQuantity(
          WorkshopInputValidator.maxDatabaseInteger,
          'quantity',
        ),
        WorkshopInputValidator.maxDatabaseInteger,
      );
    });

    test('rejects stock movement quantities above the database integer range', () {
      expect(
        () => WorkshopInputValidator.positiveQuantity(
          WorkshopInputValidator.maxDatabaseInteger + 1,
          'quantity',
        ),
        throwsArgumentError,
      );
    });

    test('rejects zero and negative movement quantities', () {
      expect(
        () => WorkshopInputValidator.positiveQuantity(0, 'quantity'),
        throwsArgumentError,
      );
      expect(
        () => WorkshopInputValidator.positiveQuantity(-1, 'quantity'),
        throwsArgumentError,
      );
    });

    test('accepts zero for initial stock and reorder threshold', () {
      expect(WorkshopInputValidator.nonNegativeQuantity(0, 'quantity'), 0);
      expect(WorkshopInputValidator.nonNegativeQuantity(5, 'reorderLevel'), 5);
      expect(
        WorkshopInputValidator.nonNegativeQuantity(
          WorkshopInputValidator.maxDatabaseInteger,
          'reorderLevel',
        ),
        WorkshopInputValidator.maxDatabaseInteger,
      );
    });

    test('rejects initial stock and reorder thresholds above database range', () {
      expect(
        () => WorkshopInputValidator.nonNegativeQuantity(
          WorkshopInputValidator.maxDatabaseInteger + 1,
          'quantity',
        ),
        throwsArgumentError,
      );
      expect(
        () => WorkshopInputValidator.nonNegativeQuantity(
          WorkshopInputValidator.maxDatabaseInteger + 1,
          'reorderLevel',
        ),
        throwsArgumentError,
      );
    });

    test('rejects negative initial stock and reorder thresholds', () {
      expect(
        () => WorkshopInputValidator.nonNegativeQuantity(-1, 'quantity'),
        throwsArgumentError,
      );
      expect(
        () => WorkshopInputValidator.nonNegativeQuantity(-1, 'reorderLevel'),
        throwsArgumentError,
      );
    });
  });

}
