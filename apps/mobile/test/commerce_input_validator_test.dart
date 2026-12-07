import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/commerce/commerce_input_validator.dart';
import 'package:technician_ai/features/commerce/commerce_models.dart';

void main() {
  group('CommerceInputValidator.parseAmountMinor', () {
    test('parses whole and fractional amounts exactly', () {
      expect(CommerceInputValidator.parseAmountMinor('12'), 1200);
      expect(CommerceInputValidator.parseAmountMinor('12.3'), 1230);
      expect(CommerceInputValidator.parseAmountMinor('12.34'), 1234);
      expect(CommerceInputValidator.parseAmountMinor('0.00'), 0);
    });

    test('rejects malformed and excessive amounts', () {
      for (final value in ['', '-1', '1.234', '1,25', 'abc']) {
        expect(() => CommerceInputValidator.parseAmountMinor(value),
            throwsFormatException);
      }
      const maxSafeMinor = 0x7FFFFFFFFFFFFFFF;
      final tooLargeWhole = (maxSafeMinor ~/ 100 + 1).toString();
      expect(() => CommerceInputValidator.parseAmountMinor(tooLargeWhole),
          throwsFormatException);
    });
  });

  group('CommerceInputValidator.uuid', () {
    test('normalizes valid UUIDs and rejects malformed identifiers', () {
      expect(
        CommerceInputValidator.uuid(
          'AAAAAAAA-BBBB-4CCC-8DDD-EEEEEEEEEEEE', 'id'),
        'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
      );
      expect(
        () => CommerceInputValidator.uuid('invoice-1', 'id'),
        throwsArgumentError,
      );
    });
  });

  group('CommerceInputValidator.positiveIntegerQuantity', () {
    test('rejects quantities outside PostgreSQL INTEGER range', () {
      expect(
        () => CommerceInputValidator.positiveIntegerQuantity(
          2147483648,
          'quantity',
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.positiveIntegerQuantity(0, 'quantity'),
        throwsArgumentError,
      );
      expect(
        CommerceInputValidator.positiveIntegerQuantity(
          2147483647,
          'quantity',
        ),
        2147483647,
      );
    });

  });

  group('CommerceInputValidator.requiredText', () {
    test('trims valid text', () {
      expect(
        CommerceInputValidator.requiredText('  Supplier  ', 'name'),
        'Supplier',
      );
    });

    test('rejects empty and oversized text', () {
      expect(
        () => CommerceInputValidator.requiredText('  ', 'name'),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.requiredText(
          'x' * 181,
          'name',
        ),
        throwsArgumentError,
      );
    });
  });

  group('CommerceInputValidator.validateSupplier', () {
    test('accepts a supplier with valid optional contact details', () {
      expect(
        () => CommerceInputValidator.validateSupplier(
          name: 'Parts supplier',
          email: 'orders@example.co.uk',
          phone: '+44 20 1234 5678',
        ),
        returnsNormally,
      );
    });

    test('rejects malformed and oversized email addresses', () {
      expect(
        () => CommerceInputValidator.validateSupplier(
          name: 'Parts supplier',
          email: 'not-an-email',
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validateSupplier(
          name: 'Parts supplier',
          email: '${'a' * 250}@example.com',
        ),
        throwsArgumentError,
      );
    });

    test('rejects an oversized phone number', () {
      expect(
        () => CommerceInputValidator.validateSupplier(
          name: 'Parts supplier',
          phone: '1' * 41,
        ),
        throwsArgumentError,
      );
    });
  });

  group('CommerceInputValidator.validatePurchaseOrderLine', () {
    test('accepts valid line details', () {
      expect(
        () => CommerceInputValidator.validatePurchaseOrderLine(
          partId: '11111111-2222-4333-8444-555555555555',
          description: 'Replacement screen',
          quantity: 4,
          unitCostMinor: 2500,
          receivedQuantity: 2,
        ),
        returnsNormally,
      );
    });

    test('rejects invalid quantities and negative unit costs', () {
      expect(
        () => CommerceInputValidator.validatePurchaseOrderLine(
          partId: '11111111-2222-4333-8444-555555555555',
          description: 'Screen',
          quantity: 0,
          unitCostMinor: 100,
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validatePurchaseOrderLine(
          partId: '11111111-2222-4333-8444-555555555555',
          description: 'Screen',
          quantity: 2,
          unitCostMinor: 100,
          receivedQuantity: 3,
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validatePurchaseOrderLine(
          partId: '11111111-2222-4333-8444-555555555555',
          description: 'Screen',
          quantity: 2,
          unitCostMinor: -1,
        ),
        throwsArgumentError,
      );
    });
  });


  group('CommerceInputValidator.validatePurchaseOrderLines', () {
    test('accepts a valid order with distinct inventory parts', () {
      expect(
        () => CommerceInputValidator.validatePurchaseOrderLines([
          const PurchaseOrderLine(
            partId: '11111111-2222-4333-8444-555555555555',
            description: 'Screen',
            quantity: 2,
            unitCostMinor: 1500,
          ),
          const PurchaseOrderLine(
            partId: '22222222-3333-4444-8555-666666666666',
            description: 'Battery',
            quantity: 3,
            unitCostMinor: 900,
          ),
        ]),
        returnsNormally,
      );
    });

    test('rejects duplicate part IDs that cannot be received unambiguously', () {
      expect(
        () => CommerceInputValidator.validatePurchaseOrderLines([
          const PurchaseOrderLine(
            partId: '11111111-2222-4333-8444-555555555555',
            description: 'Screen',
            quantity: 1,
            unitCostMinor: 100,
          ),
          const PurchaseOrderLine(
            partId: '11111111-2222-4333-8444-555555555555',
            description: 'Screen with another cost',
            quantity: 2,
            unitCostMinor: 200,
          ),
        ]),
        throwsArgumentError,
      );
    });

    test('rejects duplicate UUIDs even when their letter casing differs', () {
      expect(
        () => CommerceInputValidator.validatePurchaseOrderLines([
          const PurchaseOrderLine(
            partId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
            description: 'Screen',
            quantity: 1,
            unitCostMinor: 100,
          ),
          const PurchaseOrderLine(
            partId: 'AAAAAAAA-BBBB-4CCC-8DDD-EEEEEEEEEEEE',
            description: 'Same screen with uppercase UUID',
            quantity: 1,
            unitCostMinor: 100,
          ),
        ]),
        throwsArgumentError,
      );
    });

    test('rejects empty orders and aggregate totals outside safe range', () {
      const maxSafeMinor = 0x7FFFFFFFFFFFFFFF;
      expect(
        () => CommerceInputValidator.validatePurchaseOrderLines(const []),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validatePurchaseOrderLines([
          const PurchaseOrderLine(
            partId: '11111111-2222-4333-8444-555555555555',
            description: 'First',
            quantity: 1,
            unitCostMinor: maxSafeMinor,
          ),
          const PurchaseOrderLine(
            partId: '22222222-3333-4444-8555-666666666666',
            description: 'Second',
            quantity: 1,
            unitCostMinor: 1,
          ),
        ]),
        throwsArgumentError,
      );
    });
  });

  group('CommerceInputValidator.validatePayment', () {
    test('accepts valid invoice payment details', () {
      expect(
        () => CommerceInputValidator.validatePayment(
          invoiceId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
          amountMinor: 2500,
          method: 'bank_transfer',
        ),
        returnsNormally,
      );
    });

    test('rejects payment methods longer than the database limit and amounts above BIGINT', () {
      expect(
        () => CommerceInputValidator.validatePayment(
          invoiceId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
          amountMinor: 2500,
          method: 'x' * 41,
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validatePayment(
          invoiceId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
          amountMinor: 0x7FFFFFFFFFFFFFFF + 1,
          method: 'cash',
        ),
        throwsArgumentError,
      );
    });

    test('rejects missing identity, non-positive amount and method', () {
      expect(
        () => CommerceInputValidator.validatePayment(
          invoiceId: ' ',
          amountMinor: 2500,
          method: 'cash',
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validatePayment(
          invoiceId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
          amountMinor: 0,
          method: 'cash',
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validatePayment(
          invoiceId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
          amountMinor: 2500,
          method: ' ',
        ),
        throwsArgumentError,
      );
    });
  });

  group('CommerceInputValidator.validateExpense', () {
    test('accepts valid expense details', () {
      expect(
        () => CommerceInputValidator.validateExpense(
          category: 'Transport',
          description: 'Parts delivery',
          amountMinor: 1800,
        ),
        returnsNormally,
      );
    });

    test('rejects missing text and non-positive amounts', () {
      expect(
        () => CommerceInputValidator.validateExpense(
          category: ' ',
          description: 'Parts delivery',
          amountMinor: 1800,
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validateExpense(
          category: 'Transport',
          description: ' ',
          amountMinor: 1800,
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validateExpense(
          category: 'Transport',
          description: 'Parts delivery',
          amountMinor: -1,
        ),
        throwsArgumentError,
      );
    });
  });

  group('CommerceInputValidator.parseDateOnly', () {
    test('accepts valid calendar dates and leap days', () {
      expect(
        CommerceInputValidator.parseDateOnly('2024-02-29'),
        DateTime.utc(2024, 2, 29),
      );
      expect(
        CommerceInputValidator.parseDateOnly('2026-12-31'),
        DateTime.utc(2026, 12, 31),
      );
    });

    test('rejects impossible dates and non-canonical formats', () {
      for (final value in [
        '2026-02-30',
        '2026-13-01',
        '2026-04-31',
        '2025-02-29',
        '26-01-01',
        '2026-1-01',
        '2026-01-01T00:00:00Z',
      ]) {
        expect(
          () => CommerceInputValidator.parseDateOnly(value),
          throwsFormatException,
          reason: value,
        );
      }
    });
  });

  group('CommerceInputValidator.validateInvoiceTotals', () {
    test('accepts a matching subtotal, tax and total', () {
      expect(
        () => CommerceInputValidator.validateInvoiceTotals(
          subtotalMinor: 10000,
          taxMinor: 2000,
          totalMinor: 12000,
        ),
        returnsNormally,
      );
    });

    test('rejects mismatched and negative totals', () {
      expect(
        () => CommerceInputValidator.validateInvoiceTotals(
          subtotalMinor: 10000,
          taxMinor: 2000,
          totalMinor: 11999,
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validateInvoiceTotals(
          subtotalMinor: -1,
          taxMinor: 0,
          totalMinor: 0,
        ),
        throwsArgumentError,
      );
    });
  });
}
