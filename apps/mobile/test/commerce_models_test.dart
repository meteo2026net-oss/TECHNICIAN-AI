import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/commerce/commerce_input_validator.dart';
import 'package:technician_ai/features/commerce/commerce_models.dart';

void main() {
  group('CommerceInputValidator - core', () {
    test('rejects monetary values outside the supported signed 64-bit range', () {
      expect(
        () => CommerceInputValidator.positiveAmountMinor(0x7FFFFFFFFFFFFFFF + 1, 'amount'),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.nonNegativeAmountMinor(0x7FFFFFFFFFFFFFFF + 1, 'tax'),
        throwsArgumentError,
      );
    });

    test('rejects invoice subtotal and tax addition overflow', () {
      expect(
        () => CommerceInputValidator.validateInvoiceTotals(
          subtotalMinor: 0x7FFFFFFFFFFFFFFF,
          taxMinor: 1,
          totalMinor: 0,
        ),
        throwsArgumentError,
      );
    });

    test('rejects purchase line multiplication overflow', () {
      expect(
        () => CommerceInputValidator.validatePurchaseOrderLine(
          partId: '11111111-2222-4333-8444-555555555555',
          description: 'Screen',
          quantity: 2,
          unitCostMinor: 0x4000000000000000,
        ),
        throwsArgumentError,
      );
    });

    test('trims required text and rejects blank text', () {
      expect(CommerceInputValidator.requiredText('  Supplier  ', 'name'),
          'Supplier');
      expect(() => CommerceInputValidator.requiredText(' ', 'name'),
          throwsArgumentError);
    });

    test('validates money in integer minor units', () {
      expect(CommerceInputValidator.positiveAmountMinor(1250, 'amount'), 1250);
      expect(() => CommerceInputValidator.positiveAmountMinor(0, 'amount'),
          throwsArgumentError);
      expect(CommerceInputValidator.nonNegativeAmountMinor(0, 'tax'), 0);
      expect(() => CommerceInputValidator.nonNegativeAmountMinor(-1, 'tax'),
          throwsArgumentError);
    });

    test('received quantity cannot exceed ordered quantity', () {
      expect(CommerceInputValidator.validReceivedQuantity(2, 5), 2);
      expect(CommerceInputValidator.validReceivedQuantity(0, 5), 0);
      expect(() => CommerceInputValidator.validReceivedQuantity(6, 5),
          throwsArgumentError);
      expect(() => CommerceInputValidator.validReceivedQuantity(-1, 5),
          throwsArgumentError);
    });

    test('invoice totals must reconcile exactly', () {
      CommerceInputValidator.validateInvoiceTotals(
        subtotalMinor: 10000,
        taxMinor: 500,
        totalMinor: 10500,
      );
      expect(
        () => CommerceInputValidator.validateInvoiceTotals(
          subtotalMinor: 10000,
          taxMinor: 500,
          totalMinor: 11000,
        ),
        throwsArgumentError,
      );
    });
  });

  group('CommerceInputValidator', () {
    test('validates purchase order line fields and receipt bounds', () {
      CommerceInputValidator.validatePurchaseOrderLine(
        partId: '11111111-2222-4333-8444-555555555555',
        description: 'Screen',
        quantity: 4,
        unitCostMinor: 1200,
        receivedQuantity: 2,
      );
      expect(
        () => CommerceInputValidator.validatePurchaseOrderLine(
          partId: '11111111-2222-4333-8444-555555555555',
          description: 'Screen',
          quantity: 0,
          unitCostMinor: 1200,
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validatePurchaseOrderLine(
          partId: '11111111-2222-4333-8444-555555555555',
          description: 'Screen',
          quantity: 4,
          unitCostMinor: -1,
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validatePurchaseOrderLine(
          partId: '11111111-2222-4333-8444-555555555555',
          description: 'Screen',
          quantity: 4,
          unitCostMinor: 1200,
          receivedQuantity: 5,
        ),
        throwsArgumentError,
      );
    });

    test('validates supplier name and optional email', () {
      CommerceInputValidator.validateSupplier(
        name: '  Parts supplier ',
        email: 'parts@example.com',
      );
      expect(
        () => CommerceInputValidator.validateSupplier(name: ' '),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validateSupplier(
          name: 'Supplier',
          email: 'not-an-email',
        ),
        throwsArgumentError,
      );
    });
  });

  group('CommerceInputValidator - payments and expenses', () {
    test('accepts a valid financial reporting period', () {
      CommerceInputValidator.validatePeriod(
        fromInclusive: DateTime.utc(2026, 1, 1),
        toExclusive: DateTime.utc(2027, 1, 1),
      );
    });


    test('accepts the exact maximum financial reporting period', () {
      CommerceInputValidator.validatePeriod(
        fromInclusive: DateTime.utc(2025, 1, 1),
        toExclusive: DateTime.utc(2026, 2, 5),
      );
    });

    test('rejects reversed and overlong financial reporting periods', () {
      expect(
        () => CommerceInputValidator.validatePeriod(
          fromInclusive: DateTime.utc(2026, 2, 1),
          toExclusive: DateTime.utc(2026, 1, 1),
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validatePeriod(
          fromInclusive: DateTime.utc(2025, 1, 1),
          toExclusive: DateTime.utc(2026, 3, 1),
        ),
        throwsArgumentError,
      );
    });

    test('requires valid positive invoice payments', () {
      CommerceInputValidator.validatePayment(
        invoiceId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
        amountMinor: 2500,
        method: 'cash',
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
          invoiceId: ' ',
          amountMinor: 100,
          method: 'cash',
        ),
        throwsArgumentError,
      );
    });

    test('requires categorized positive workshop expenses', () {
      CommerceInputValidator.validateExpense(
        category: 'parts',
        description: 'Replacement display',
        amountMinor: 3000,
      );
      expect(
        () => CommerceInputValidator.validateExpense(
          category: ' ',
          description: 'Replacement display',
          amountMinor: 3000,
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validateExpense(
          category: 'parts',
          description: ' ',
          amountMinor: 3000,
        ),
        throwsArgumentError,
      );
      expect(
        () => CommerceInputValidator.validateExpense(
          category: 'parts',
          description: 'Replacement display',
          amountMinor: -1,
        ),
        throwsArgumentError,
      );
    });
  });

  group('WorkshopFinancialReport response validation', () {
    Map<String, dynamic> report({
      Object invoiced = 1000,
      Object received = 400,
      Object outstanding = 600,
      Object expenses = 100,
      String from = '2026-12-01T00:00:00.000Z',
      String to = '2027-01-01T00:00:00.000Z',
    }) => {
      'invoiced_minor': invoiced,
      'received_minor': received,
      'outstanding_minor': outstanding,
      'expenses_minor': expenses,
      'period_from': from,
      'period_to': to,
    };

    test('parses a valid bounded financial summary', () {
      final result = WorkshopFinancialReport.fromJson(report());
      expect(result.invoicedMinor, 1000);
      expect(result.receivedMinor, 400);
      expect(result.outstandingMinor, 600);
      expect(result.expensesMinor, 100);
      expect(result.netCashMinor, 300);
    });

    test('rejects negative, fractional, and over-limit financial values', () {
      for (final value in <Object>[
        -1,
        1.5,
        0x7FFFFFFFFFFFFFFF + 1,
      ]) {
        expect(
          () => WorkshopFinancialReport.fromJson(report(received: value)),
          throwsFormatException,
        );
      }
    });

    test('rejects missing or non-numeric aggregate values', () {
      expect(
        () => WorkshopFinancialReport.fromJson(report(expenses: '100')),
        throwsFormatException,
      );
      final missing = report()..remove('outstanding_minor');
      expect(
        () => WorkshopFinancialReport.fromJson(missing),
        throwsFormatException,
      );
    });

    test('rejects floating-point monetary values even when mathematically whole', () {
      expect(
        () => WorkshopFinancialReport.fromJson(report(received: 400.0)),
        throwsFormatException,
      );
      expect(
        () => WorkshopFinancialReport.fromJson(report(expenses: 100.0)),
        throwsFormatException,
      );
    });

    test('rejects reversed and overlong report periods', () {
      expect(
        () => WorkshopFinancialReport.fromJson(report(
          from: '2027-01-02T00:00:00.000Z',
          to: '2027-01-01T00:00:00.000Z',
        )),
        throwsFormatException,
      );
      expect(
        () => WorkshopFinancialReport.fromJson(report(
          from: '2025-01-01T00:00:00.000Z',
          to: '2026-03-01T00:00:00.000Z',
        )),
        throwsFormatException,
      );
    });

    test('rejects impossible calendar dates instead of normalizing them', () {
      expect(
        () => WorkshopFinancialReport.fromJson(report(
          from: '2026-02-30T00:00:00.000Z',
        )),
        throwsFormatException,
      );
      expect(
        () => WorkshopFinancialReport.fromJson(report(
          to: '2026-13-01T00:00:00.000Z',
        )),
        throwsFormatException,
      );
    });
  });

  group('PurchaseOrderStatus', () {
    test('allows only defined transitions', () {
      expect(PurchaseOrderStatus.canTransition(
          PurchaseOrderStatus.draft, PurchaseOrderStatus.submitted), isTrue);
      expect(PurchaseOrderStatus.canTransition(
          PurchaseOrderStatus.received, PurchaseOrderStatus.submitted), isFalse);
      expect(PurchaseOrderStatus.canTransition(
          PurchaseOrderStatus.cancelled, PurchaseOrderStatus.received), isFalse);
    });
  });

  group('PurchaseOrderLine', () {
    test('calculates line totals and outstanding quantities', () {
      const line = PurchaseOrderLine(
        partId: '11111111-2222-4333-8444-555555555555',
        description: 'Screen',
        quantity: 5,
        unitCostMinor: 1250,
        receivedQuantity: 2,
      );
      expect(line.lineTotalMinor, 6250);
      expect(line.remainingQuantity, 3);
      expect(line.isPartiallyReceived, isTrue);
      expect(line.isFullyReceived, isFalse);
    });

    test('purchase order lines reject quantities above PostgreSQL INTEGER range', () {
      const validPartId = '11111111-2222-4333-8444-555555555555';
      expect(
        () => const PurchaseOrderLine(
          partId: validPartId,
          description: 'Display',
          quantity: 2147483648,
          unitCostMinor: 100,
        ).lineTotalMinor,
        throwsArgumentError,
      );
      expect(
        const PurchaseOrderLine(
          partId: validPartId,
          description: 'Display',
          quantity: 2147483647,
          unitCostMinor: 1,
        ).lineTotalMinor,
        2147483647,
      );
    });

    test('recognizes a fully received line', () {
      const line = PurchaseOrderLine(
        partId: '11111111-2222-4333-8444-555555555555',
        description: 'Screen',
        quantity: 3,
        unitCostMinor: 1250,
        receivedQuantity: 3,
      );
      expect(line.remainingQuantity, 0);
      expect(line.isFullyReceived, isTrue);
      expect(line.isPartiallyReceived, isFalse);
    });

    test('receives additional units without mutating the original line', () {
      const original = PurchaseOrderLine(
        id: 'line-3',
        partId: 'part-3',
        description: 'Charging port',
        quantity: 5,
        unitCostMinor: 700,
        receivedQuantity: 1,
      );

      final updated = original.receive(2);

      expect(original.receivedQuantity, 1);
      expect(updated.id, original.id);
      expect(updated.receivedQuantity, 3);
      expect(updated.remainingQuantity, 2);
      expect(updated.isPartiallyReceived, isTrue);
    });

    test('rejects zero, negative, and excessive receipts', () {
      const line = PurchaseOrderLine(
        partId: 'part-3',
        description: 'Charging port',
        quantity: 5,
        unitCostMinor: 700,
        receivedQuantity: 4,
      );

      expect(() => line.receive(0), throwsArgumentError);
      expect(() => line.receive(-1), throwsArgumentError);
      expect(() => line.receive(2), throwsArgumentError);
    });

    test('round-trips line data', () {
      const line = PurchaseOrderLine(
        partId: 'part-2',
        description: 'Battery',
        quantity: 2,
        unitCostMinor: 990,
      );
      expect(PurchaseOrderLine.fromJson(line.toJson()).lineTotalMinor, 1980);
      expect(PurchaseOrderLine.fromJson(line.toJson()).remainingQuantity, 2);
    });
  });

  group('PurchaseOrder value reconciliation', () {
    test('separates received and remaining purchase value', () {
      final order = PurchaseOrder(
        id: 'order-values',
        supplierId: 'supplier-1',
        status: PurchaseOrderStatus.partiallyReceived,
        createdAt: DateTime.utc(2026, 12, 6),
        lines: const [
          PurchaseOrderLine(
            partId: '11111111-2222-4333-8444-555555555555',
            description: 'Display',
            quantity: 5,
            unitCostMinor: 1250,
            receivedQuantity: 2,
          ),
          PurchaseOrderLine(
            partId: '22222222-3333-4444-8555-666666666666',
            description: 'Battery',
            quantity: 3,
            unitCostMinor: 500,
            receivedQuantity: 1,
          ),
        ],
      );

      expect(order.totalMinor, 7750);
      expect(order.receivedValueMinor, 3000);
      expect(order.remainingValueMinor, 4750);
      expect(order.receivedValueMinor + order.remainingValueMinor,
          order.totalMinor);
    });

    test('rejects overflow while aggregating received purchase value', () {
      final order = PurchaseOrder(
        id: 'order-overflow',
        supplierId: 'supplier-1',
        status: PurchaseOrderStatus.partiallyReceived,
        createdAt: DateTime.utc(2026, 12, 6),
        lines: const [
          PurchaseOrderLine(
            partId: '11111111-2222-4333-8444-555555555555',
            description: 'Part A',
            quantity: 1,
            unitCostMinor: 0x7FFFFFFFFFFFFFFF,
            receivedQuantity: 1,
          ),
          PurchaseOrderLine(
            partId: '22222222-3333-4444-8555-666666666666',
            description: 'Part B',
            quantity: 1,
            unitCostMinor: 1,
            receivedQuantity: 1,
          ),
        ],
      );

      expect(() => order.receivedValueMinor, throwsArgumentError);
    });
  });

  group('PurchaseOrder receipt processing', () {
    PurchaseOrder makeOrder({
      String status = PurchaseOrderStatus.submitted,
      int received = 0,
    }) =>
        PurchaseOrder(
          id: 'order-receipt',
          supplierId: 'supplier-1',
          status: status,
          createdAt: DateTime.utc(2026, 12, 6),
          lines: [
            PurchaseOrderLine(
              partId: '11111111-2222-4333-8444-555555555555',
              description: 'Display',
              quantity: 5,
              unitCostMinor: 1000,
              receivedQuantity: received,
            ),
            const PurchaseOrderLine(
              partId: 'part-2',
              description: 'Battery',
              quantity: 2,
              unitCostMinor: 500,
            ),
          ],
        );

    test('records partial receipt and preserves original order', () {
      final original = makeOrder();
      final updated = original.recordReceipt(partId: '11111111-2222-4333-8444-555555555555', quantity: 2);

      expect(original.totalReceivedUnits, 0);
      expect(updated.totalReceivedUnits, 2);
      expect(updated.status, PurchaseOrderStatus.partiallyReceived);
      expect(updated.totalRemainingUnits, 5);
    });

    test('marks order received only after every line is complete', () {
      final partial = makeOrder(
        status: PurchaseOrderStatus.partiallyReceived,
        received: 5,
      );
      final completed =
          partial.recordReceipt(partId: 'part-2', quantity: 2);

      expect(completed.isFullyReceived, isTrue);
      expect(completed.status, PurchaseOrderStatus.received);
    });

    test('rejects receipts for draft and terminal orders', () {
      expect(
        () => makeOrder(status: PurchaseOrderStatus.draft)
            .recordReceipt(partId: '11111111-2222-4333-8444-555555555555', quantity: 1),
        throwsStateError,
      );
      expect(
        () => makeOrder(status: PurchaseOrderStatus.cancelled)
            .recordReceipt(partId: '11111111-2222-4333-8444-555555555555', quantity: 1),
        throwsStateError,
      );
    });

    test('rejects unknown or duplicate part identifiers', () {
      final duplicate = PurchaseOrder(
        id: 'duplicate',
        supplierId: 'supplier-1',
        status: PurchaseOrderStatus.submitted,
        createdAt: DateTime.utc(2026, 12, 6),
        lines: const [
          PurchaseOrderLine(
            partId: 'same',
            description: 'A',
            quantity: 1,
            unitCostMinor: 1,
          ),
          PurchaseOrderLine(
            partId: 'same',
            description: 'B',
            quantity: 1,
            unitCostMinor: 1,
          ),
        ],
      );

      expect(
        () => makeOrder().recordReceipt(partId: 'missing', quantity: 1),
        throwsArgumentError,
      );
      expect(
        () => duplicate.recordReceipt(partId: 'same', quantity: 1),
        throwsArgumentError,
      );
    });
  });

  group('PurchaseOrder receiving summary', () {
    test('rejects purchase quantity aggregates beyond signed 64-bit range', () {
      final order = PurchaseOrder(
        id: 'order-overflow',
        supplierId: 'supplier-1',
        status: PurchaseOrderStatus.draft,
        createdAt: DateTime.utc(2026, 12, 6),
        lines: const [
          PurchaseOrderLine(
            partId: 'part-a',
            description: 'Part A',
            quantity: 0x7FFFFFFFFFFFFFFF,
            unitCostMinor: 0,
          ),
          PurchaseOrderLine(
            partId: 'part-b',
            description: 'Part B',
            quantity: 1,
            unitCostMinor: 0,
          ),
        ],
      );
      expect(() => order.totalOrderedUnits, throwsArgumentError);
    });

    test('validates received quantities before aggregating', () {
      final order = PurchaseOrder(
        id: 'order-invalid-received',
        supplierId: 'supplier-1',
        status: PurchaseOrderStatus.draft,
        createdAt: DateTime.utc(2026, 12, 6),
        lines: const [
          PurchaseOrderLine(
            partId: 'part-a',
            description: 'Part A',
            quantity: 2,
            unitCostMinor: 0,
            receivedQuantity: 3,
          ),
        ],
      );
      expect(() => order.totalReceivedUnits, throwsArgumentError);
    });

    test('aggregates received and remaining quantities across lines', () {
      final order = PurchaseOrder(
        id: 'order-1',
        supplierId: 'supplier-1',
        status: PurchaseOrderStatus.partiallyReceived,
        createdAt: DateTime.utc(2026, 12, 6),
        lines: const [
          PurchaseOrderLine(
            partId: '11111111-2222-4333-8444-555555555555',
            description: 'Screen',
            quantity: 5,
            unitCostMinor: 1000,
            receivedQuantity: 2,
          ),
          PurchaseOrderLine(
            partId: 'part-2',
            description: 'Battery',
            quantity: 3,
            unitCostMinor: 500,
            receivedQuantity: 1,
          ),
        ],
      );

      expect(order.totalOrderedUnits, 8);
      expect(order.totalReceivedUnits, 3);
      expect(order.totalRemainingUnits, 5);
      expect(order.isPartiallyReceived, isTrue);
      expect(order.isFullyReceived, isFalse);
    });

    test('does not mark an empty order as fully received', () {
      final order = PurchaseOrder(
        id: 'order-2',
        supplierId: 'supplier-1',
        status: PurchaseOrderStatus.draft,
        createdAt: DateTime.utc(2026, 12, 6),
        lines: const [],
      );
      expect(order.isFullyReceived, isFalse);
      expect(order.isPartiallyReceived, isFalse);
    });
  });

  group('Commerce model JSON serialization', () {
    test('round-trips supplier contact and tax details', () {
      const supplier = WorkshopSupplier(
        id: 'supplier-json',
        name: 'Parts partner',
        phone: '+44 20 1234 5678',
        email: 'orders@example.co.uk',
        taxNumber: 'GB123456789',
        notes: 'Preferred supplier',
      );

      final restored = WorkshopSupplier.fromJson(supplier.toJson());

      expect(restored.id, supplier.id);
      expect(restored.name, supplier.name);
      expect(restored.phone, supplier.phone);
      expect(restored.email, supplier.email);
      expect(restored.taxNumber, supplier.taxNumber);
      expect(restored.notes, supplier.notes);
    });

    test('round-trips purchase order and nested lines', () {
      final order = PurchaseOrder(
        id: 'order-json',
        supplierId: 'supplier-json',
        status: PurchaseOrderStatus.partiallyReceived,
        createdAt: DateTime.utc(2026, 12, 6, 10),
        reference: 'PO-100',
        notes: 'Urgent',
        lines: const [
          PurchaseOrderLine(
            id: 'line-json',
            partId: 'part-json',
            description: 'Screen',
            quantity: 3,
            unitCostMinor: 1250,
            receivedQuantity: 1,
          ),
        ],
      );

      final restored = PurchaseOrder.fromJson(order.toJson());

      expect(restored.id, order.id);
      expect(restored.supplierId, order.supplierId);
      expect(restored.status, order.status);
      expect(restored.createdAt, order.createdAt);
      expect(restored.reference, order.reference);
      expect(restored.notes, order.notes);
      expect(restored.lines.single.id, order.lines.single.id);
      expect(restored.lines.single.toJson(), order.lines.single.toJson());
    });

    test('round-trips invoice dates, totals and optional relations', () {
      final invoice = WorkshopInvoice(
        id: 'invoice-json',
        customerId: 'customer-json',
        status: 'issued',
        subtotalMinor: 10000,
        taxMinor: 1500,
        totalMinor: 11500,
        issuedAt: DateTime.utc(2026, 12, 6, 9),
        workOrderId: 'work-order-json',
        dueAt: DateTime.utc(2026, 12, 20, 9),
      );

      final restored = WorkshopInvoice.fromJson(invoice.toJson());

      expect(restored.id, invoice.id);
      expect(restored.customerId, invoice.customerId);
      expect(restored.totalMinor, invoice.totalMinor);
      expect(restored.issuedAt, invoice.issuedAt);
      expect(restored.dueAt, invoice.dueAt);
      expect(restored.workOrderId, invoice.workOrderId);
    });

    test('round-trips invoice payment and workshop expense records', () {
      final payment = InvoicePayment(
        id: 'payment-json',
        invoiceId: 'invoice-json',
        amountMinor: 5000,
        method: 'card',
        paidAt: DateTime.utc(2026, 12, 6, 11),
        reference: 'TX-100',
      );
      final expense = WorkshopExpense(
        id: 'expense-json',
        category: 'parts',
        description: 'Replacement component',
        amountMinor: 1200,
        spentAt: DateTime.utc(2026, 12, 6, 12),
        supplierId: 'supplier-json',
        reference: 'EXP-100',
      );

      final restoredPayment = InvoicePayment.fromJson(payment.toJson());
      final restoredExpense = WorkshopExpense.fromJson(expense.toJson());

      expect(restoredPayment.id, payment.id);
      expect(restoredPayment.invoiceId, payment.invoiceId);
      expect(restoredPayment.amountMinor, payment.amountMinor);
      expect(restoredPayment.paidAt, payment.paidAt);
      expect(restoredPayment.reference, payment.reference);
      expect(restoredExpense.id, expense.id);
      expect(restoredExpense.category, expense.category);
      expect(restoredExpense.amountMinor, expense.amountMinor);
      expect(restoredExpense.spentAt, expense.spentAt);
      expect(restoredExpense.supplierId, expense.supplierId);
      expect(restoredExpense.reference, expense.reference);
    });
  });


  group('Commerce response validation', () {
    final invoiceJson = {
      'id': 'invoice-1',
      'customer_id': 'customer-1',
      'status': 'issued',
      'subtotal_minor': 1000,
      'tax_minor': 100,
      'total_minor': 1100,
      'issued_at': '2026-12-06T09:00:00Z',
      'work_order_id': null,
      'due_at': null,
    };

    test('rejects malformed supplier identity and oversized contact fields', () {
      final supplier = {
        'id': 'supplier-1',
        'name': 'Parts supplier',
        'phone': null,
        'email': null,
        'tax_number': null,
        'notes': null,
      };
      expect(
        () => WorkshopSupplier.fromJson({...supplier, 'id': 42}),
        throwsFormatException,
      );
      expect(
        () => WorkshopSupplier.fromJson({...supplier, 'name': ' '}),
        throwsFormatException,
      );
      expect(
        () => WorkshopSupplier.fromJson({...supplier, 'email': 'x' * 255}),
        throwsFormatException,
      );
      expect(
        () => WorkshopSupplier.fromJson({...supplier, 'notes': 'x' * 2001}),
        throwsFormatException,
      );
    });

    test('rejects unknown invoice statuses', () {
      expect(
        () => WorkshopInvoice.fromJson({...invoiceJson, 'status': 'refunded'}),
        throwsFormatException,
      );
    });

    test('rejects floating-point monetary fields in invoices', () {
      expect(
        () => WorkshopInvoice.fromJson({...invoiceJson, 'subtotal_minor': 1000.0}),
        throwsFormatException,
      );
      expect(
        () => WorkshopInvoice.fromJson({...invoiceJson, 'tax_minor': 100.0}),
        throwsFormatException,
      );
    });

    test('rejects malformed purchase order state and nested line values', () {
      final order = {
        'id': 'order-1',
        'supplier_id': 'supplier-1',
        'status': PurchaseOrderStatus.submitted,
        'created_at': '2026-12-06T10:00:00Z',
        'reference': null,
        'notes': null,
        'lines': [
          {
            'id': 'line-1',
            'part_id': 'part-1',
            'description': 'Screen',
            'quantity': 3,
            'unit_cost_minor': 1250,
            'received_quantity': 1,
          },
        ],
      };
      expect(
        () => PurchaseOrder.fromJson({...order, 'status': 'unknown'}),
        throwsFormatException,
      );
      expect(
        () => PurchaseOrder.fromJson({...order, 'lines': 'not-a-list'}),
        throwsFormatException,
      );
      expect(
        () => PurchaseOrder.fromJson({...order, 'lines': [42]}),
        throwsFormatException,
      );
      final line = (order['lines'] as List).single as Map<String, dynamic>;
      expect(
        () => PurchaseOrder.fromJson({
          ...order,
          'lines': [{...line, 'quantity': 1.5}],
        }),
        throwsFormatException,
      );
      expect(
        () => PurchaseOrder.fromJson({
          ...order,
          'lines': [{...line, 'received_quantity': 4}],
        }),
        throwsArgumentError,
      );
      expect(
        () => PurchaseOrder.fromJson({...order, 'created_at': 'not-a-date'}),
        throwsFormatException,
      );
    });

    test('rejects invoice totals that do not reconcile or exceed limits', () {
      expect(
        () => WorkshopInvoice.fromJson({...invoiceJson, 'total_minor': 1200}),
        throwsFormatException,
      );
      expect(
        () => WorkshopInvoice.fromJson({...invoiceJson, 'tax_minor': -1}),
        throwsFormatException,
      );
      expect(
        () => WorkshopInvoice.fromJson({...invoiceJson, 'subtotal_minor': 1.5}),
        throwsFormatException,
      );
      expect(
        () => WorkshopInvoice.fromJson({
          ...invoiceJson,
          'subtotal_minor': 0x7FFFFFFFFFFFFFFF,
          'tax_minor': 1,
          'total_minor': 0,
        }),
        throwsFormatException,
      );
      expect(
        () => WorkshopInvoice.fromJson({...invoiceJson, 'issued_at': 'not-a-date'}),
        throwsFormatException,
      );
    });

    test('rejects invalid payment amount, method and reference', () {
      final paymentJson = {
        'id': 'payment-1',
        'invoice_id': 'invoice-1',
        'amount_minor': 500,
        'method': 'card',
        'paid_at': '2026-12-06T10:00:00Z',
        'reference': null,
      };
      expect(
        () => InvoicePayment.fromJson({...paymentJson, 'amount_minor': 0}),
        throwsFormatException,
      );
      expect(
        () => InvoicePayment.fromJson({...paymentJson, 'amount_minor': -1}),
        throwsFormatException,
      );
      expect(
        () => InvoicePayment.fromJson({...paymentJson, 'amount_minor': 1.25}),
        throwsFormatException,
      );
      expect(
        () => InvoicePayment.fromJson({...paymentJson, 'method': 'x' * 41}),
        throwsFormatException,
      );
      expect(
        () => InvoicePayment.fromJson({...paymentJson, 'reference': 'x' * 121}),
        throwsFormatException,
      );
    });

    test('rejects invalid expense amounts and descriptive fields', () {
      final expenseJson = {
        'id': 'expense-1',
        'category': 'parts',
        'description': 'Replacement component',
        'amount_minor': 200,
        'spent_at': '2026-12-06T11:00:00Z',
        'supplier_id': null,
        'reference': null,
      };
      expect(
        () => WorkshopExpense.fromJson({...expenseJson, 'amount_minor': -5}),
        throwsFormatException,
      );
      expect(
        () => WorkshopExpense.fromJson({...expenseJson, 'amount_minor': 0}),
        throwsFormatException,
      );
      expect(
        () => WorkshopExpense.fromJson({...expenseJson, 'category': ' '}),
        throwsFormatException,
      );
      expect(
        () => WorkshopExpense.fromJson({...expenseJson, 'description': 'x' * 501}),
        throwsFormatException,
      );
    });
  });

  group('WorkshopFinancialReport', () {
    test('parses server totals and derives net cash', () {
      final summary = WorkshopFinancialReport.fromJson({
        'invoiced_minor': 125000,
        'received_minor': 90000,
        'outstanding_minor': 35000,
        'expenses_minor': 22000,
        'period_from': '2026-12-01T00:00:00Z',
        'period_to': '2027-01-01T00:00:00Z',
      });
      expect(summary.invoicedMinor, 125000);
      expect(summary.receivedMinor, 90000);
      expect(summary.outstandingMinor, 35000);
      expect(summary.expensesMinor, 22000);
      expect(summary.netCashMinor, 68000);
    });

    test('rejects non-text and malformed financial report dates', () {
      final valid = {
        'invoiced_minor': 100,
        'received_minor': 80,
        'outstanding_minor': 20,
        'expenses_minor': 10,
        'period_from': '2026-12-01T00:00:00Z',
        'period_to': '2027-01-01T00:00:00Z',
      };
      expect(
        () => WorkshopFinancialReport.fromJson({
          ...valid,
          'period_from': 42,
        }),
        throwsFormatException,
      );
      expect(
        () => WorkshopFinancialReport.fromJson({
          ...valid,
          'period_to': 'not-a-date',
        }),
        throwsFormatException,
      );
    });

    test('supports integer JSON values from PostgREST', () {
      final summary = WorkshopFinancialReport.fromJson({
        'invoiced_minor': 100,
        'received_minor': 80,
        'outstanding_minor': 20,
        'expenses_minor': 10,
        'period_from': '2026-12-01T00:00:00Z',
        'period_to': '2027-01-01T00:00:00Z',
      });
      expect(summary.netCashMinor, 70);
    });
  });

}
