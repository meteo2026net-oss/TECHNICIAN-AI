import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/commerce/commerce_input_validator.dart';

void main() {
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
          partId: 'part-1',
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
          partId: 'part-1',
          description: 'Screen',
          quantity: 0,
          unitCostMinor: 100,
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validatePurchaseOrderLine(
          partId: 'part-1',
          description: 'Screen',
          quantity: 2,
          unitCostMinor: 100,
          receivedQuantity: 3,
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validatePurchaseOrderLine(
          partId: 'part-1',
          description: 'Screen',
          quantity: 2,
          unitCostMinor: -1,
        ),
        throwsArgumentError,
      );
    });
  });

  group('CommerceInputValidator.validatePayment', () {
    test('accepts valid invoice payment details', () {
      expect(
        () => CommerceInputValidator.validatePayment(
          invoiceId: 'invoice-1',
          amountMinor: 2500,
          method: 'bank_transfer',
        ),
        returnsNormally,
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
          invoiceId: 'invoice-1',
          amountMinor: 0,
          method: 'cash',
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validatePayment(
          invoiceId: 'invoice-1',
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
