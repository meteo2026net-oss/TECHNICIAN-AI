import 'commerce_models.dart';

/// Client-side validation for purchasing and accounting inputs.
/// Server-side validation remains mandatory for persisted transactions.
abstract final class CommerceInputValidator {
  static const int _maxSafeMinor = 0x7FFFFFFFFFFFFFFF;

  static String uuid(String value, String field) {
    final normalized = value.trim();
    final valid = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(normalized);
    if (!valid) {
      throw ArgumentError.value(value, field, 'معرّف غير صالح.');
    }
    return normalized.toLowerCase();
  }

  static String requiredText(String value, String field,
      {int maxLength = 180}) {
    final normalized = value.trim();
    if (normalized.isEmpty || normalized.runes.length > maxLength) {
      throw ArgumentError.value(value, field,
          'القيمة مطلوبة ويجب ألا تتجاوز $maxLength محرفاً.');
    }
    return normalized;
  }

  static const int maxDatabaseInteger = 2147483647;

  /// Validates values persisted in PostgreSQL INTEGER columns.
  static int positiveIntegerQuantity(int value, String field) {
    if (value <= 0 || value > maxDatabaseInteger) {
      throw ArgumentError.value(
        value,
        field,
        'الكمية يجب أن تكون بين 1 و $maxDatabaseInteger.',
      );
    }
    return value;
  }

  /// Parses a user-entered major-unit amount into integer minor units.
  /// Accepts zero (for optional tax) and rejects values outside signed BIGINT.
  static int parseAmountMinor(String value) {
    final normalized = value.trim();
    final pieces = normalized.split('.');
    if (pieces.isEmpty ||
        !RegExp(r'^[0-9]+$').hasMatch(pieces.first) ||
        pieces.length > 2 ||
        (pieces.length == 2 &&
            (pieces[1].isEmpty ||
                pieces[1].length > 2 ||
                !RegExp(r'^[0-9]+$').hasMatch(pieces[1])))) {
      throw const FormatException('أدخل مبلغاً صحيحاً حتى منزلتين عشريتين.');
    }
    final whole = int.parse(pieces.first);
    final fraction = pieces.length == 1
        ? 0
        : int.parse(pieces[1].padRight(2, '0'));
    if (whole > (_maxSafeMinor - fraction) ~/ 100) {
      throw const FormatException('المبلغ يتجاوز الحد المالي المسموح.');
    }
    return whole * 100 + fraction;
  }

  static int positiveAmountMinor(int value, String field) {
    if (value <= 0 || value > _maxSafeMinor) {
      throw ArgumentError.value(value, field, 'يجب أن يكون المبلغ أكبر من صفر.');
    }
    return value;
  }

  static int nonNegativeAmountMinor(int value, String field) {
    if (value < 0 || value > _maxSafeMinor) {
      throw ArgumentError.value(value, field, 'لا يمكن أن يكون المبلغ سالباً.');
    }
    return value;
  }

  static int validReceivedQuantity(int received, int ordered) {
    if (ordered <= 0 || received < 0 || received > ordered) {
      throw ArgumentError.value(
        received,
        'received',
        'الكمية المستلمة يجب أن تكون بين صفر والكمية المطلوبة.',
      );
    }
    return received;
  }

  static void validateInvoiceTotals({
    required int subtotalMinor,
    required int taxMinor,
    required int totalMinor,
  }) {
    nonNegativeAmountMinor(subtotalMinor, 'subtotalMinor');
    nonNegativeAmountMinor(taxMinor, 'taxMinor');
    nonNegativeAmountMinor(totalMinor, 'totalMinor');
    if (subtotalMinor > _maxSafeMinor - taxMinor ||
        subtotalMinor + taxMinor != totalMinor) {
      throw ArgumentError('إجمالي الفاتورة لا يساوي المجموع مع الضريبة.');
    }
  }

  static void validatePurchaseOrderLine({
    required String partId,
    required String description,
    required int quantity,
    required int unitCostMinor,
    int receivedQuantity = 0,
  }) {
    uuid(partId, 'partId');
    requiredText(description, 'description');
    positiveIntegerQuantity(quantity, 'quantity');
    nonNegativeAmountMinor(unitCostMinor, 'unitCostMinor');
    validReceivedQuantity(receivedQuantity, quantity);
    if (unitCostMinor != 0 && quantity > _maxSafeMinor ~/ unitCostMinor) {
      throw ArgumentError('قيمة بند الشراء تتجاوز الحد العددي المسموح.');
    }
  }



  /// Validates a complete purchase order before it is sent to the backend.
  ///
  /// The current receipt workflow addresses a line by its part ID, so each
  /// part must appear only once in an order. Aggregate totals are bounded
  /// before submission as well as each individual line.
  static void validatePurchaseOrderLines(Iterable<PurchaseOrderLine> lines) {
    const maxSafeMinor = 0x7FFFFFFFFFFFFFFF;
    final seenPartIds = <String>{};
    var totalMinor = 0;
    var lineCount = 0;
    for (final line in lines) {
      lineCount++;
      validatePurchaseOrderLine(
        partId: line.partId,
        description: line.description,
        quantity: line.quantity,
        unitCostMinor: line.unitCostMinor,
        receivedQuantity: line.receivedQuantity,
      );
      // UUID text is case-insensitive in PostgreSQL; canonicalize before
      // duplicate detection so mixed-case spellings cannot bypass the guard.
      final partId = uuid(line.partId, 'partId');
      if (!seenPartIds.add(partId)) {
        throw ArgumentError.value(
          partId,
          'partId',
          'لا يمكن تكرار الصنف نفسه في أكثر من بند ضمن طلب الشراء الحالي.',
        );
      }
      final lineTotal = line.quantity * line.unitCostMinor;
      if (totalMinor > maxSafeMinor - lineTotal) {
        throw ArgumentError('إجمالي طلب الشراء يتجاوز الحد العددي المسموح.');
      }
      totalMinor += lineTotal;
    }
    if (lineCount == 0) {
      throw ArgumentError('يجب إضافة بند واحد على الأقل إلى طلب الشراء.');
    }
  }

  static void validatePeriod({
    required DateTime fromInclusive,
    required DateTime toExclusive,
    int maxDays = 400,
  }) {
    if (maxDays <= 0 ||
        !fromInclusive.isBefore(toExclusive) ||
        toExclusive.difference(fromInclusive) > Duration(days: maxDays)) {
      throw ArgumentError('الفترة الزمنية غير صالحة أو تتجاوز الحد المسموح.');
    }
  }

  static void validatePayment({
    required String invoiceId,
    required int amountMinor,
    required String method,
  }) {
    uuid(invoiceId, 'invoiceId');
    positiveAmountMinor(amountMinor, 'amountMinor');
    requiredText(method, 'method', maxLength: 40);
  }

  static void validateExpense({
    required String category,
    required String description,
    required int amountMinor,
  }) {
    requiredText(category, 'category', maxLength: 80);
    requiredText(description, 'description', maxLength: 500);
    positiveAmountMinor(amountMinor, 'amountMinor');
  }

  static void validateSupplier({
    required String name,
    String? email,
    String? phone,
  }) {
    requiredText(name, 'name', maxLength: 180);
    if (email != null && email.trim().isNotEmpty) {
      final normalized = email.trim();
      if (normalized.length > 254 ||
          !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
              .hasMatch(normalized)) {
        throw ArgumentError.value(
          email, 'email', 'صيغة البريد الإلكتروني غير صحيحة.');
      }
    }
    if (phone != null && phone.trim().length > 40) {
      throw ArgumentError.value(phone, 'phone', 'رقم الهاتف طويل جداً.');
    }
  }
}
).hasMatch(normalized)) {
      throw const FormatException('أدخل مبلغاً صحيحاً حتى منزلتين عشريتين.');
    }
    final pieces = normalized.split('.');
    final whole = int.parse(pieces[0]);
    final fraction = pieces.length == 1
        ? 0
        : int.parse(pieces[1].padRight(2, '0'));
    if (whole > (_maxSafeMinor - fraction) ~/ 100) {
      throw const FormatException('المبلغ يتجاوز الحد المالي المسموح.');
    }
    return whole * 100 + fraction;
  }

  static int positiveAmountMinor(int value, String field) {
    if (value <= 0 || value > _maxSafeMinor) {
      throw ArgumentError.value(value, field, 'يجب أن يكون المبلغ أكبر من صفر.');
    }
    return value;
  }

  static int nonNegativeAmountMinor(int value, String field) {
    if (value < 0 || value > _maxSafeMinor) {
      throw ArgumentError.value(value, field, 'لا يمكن أن يكون المبلغ سالباً.');
    }
    return value;
  }

  static int validReceivedQuantity(int received, int ordered) {
    if (ordered <= 0 || received < 0 || received > ordered) {
      throw ArgumentError.value(
        received,
        'received',
        'الكمية المستلمة يجب أن تكون بين صفر والكمية المطلوبة.',
      );
    }
    return received;
  }

  static void validateInvoiceTotals({
    required int subtotalMinor,
    required int taxMinor,
    required int totalMinor,
  }) {
    nonNegativeAmountMinor(subtotalMinor, 'subtotalMinor');
    nonNegativeAmountMinor(taxMinor, 'taxMinor');
    nonNegativeAmountMinor(totalMinor, 'totalMinor');
    if (subtotalMinor > _maxSafeMinor - taxMinor ||
        subtotalMinor + taxMinor != totalMinor) {
      throw ArgumentError('إجمالي الفاتورة لا يساوي المجموع مع الضريبة.');
    }
  }

  static void validatePurchaseOrderLine({
    required String partId,
    required String description,
    required int quantity,
    required int unitCostMinor,
    int receivedQuantity = 0,
  }) {
    uuid(partId, 'partId');
    requiredText(description, 'description');
    positiveIntegerQuantity(quantity, 'quantity');
    nonNegativeAmountMinor(unitCostMinor, 'unitCostMinor');
    validReceivedQuantity(receivedQuantity, quantity);
    if (unitCostMinor != 0 && quantity > _maxSafeMinor ~/ unitCostMinor) {
      throw ArgumentError('قيمة بند الشراء تتجاوز الحد العددي المسموح.');
    }
  }



  /// Validates a complete purchase order before it is sent to the backend.
  ///
  /// The current receipt workflow addresses a line by its part ID, so each
  /// part must appear only once in an order. Aggregate totals are bounded
  /// before submission as well as each individual line.
  static void validatePurchaseOrderLines(Iterable<PurchaseOrderLine> lines) {
    const maxSafeMinor = 0x7FFFFFFFFFFFFFFF;
    final seenPartIds = <String>{};
    var totalMinor = 0;
    var lineCount = 0;
    for (final line in lines) {
      lineCount++;
      validatePurchaseOrderLine(
        partId: line.partId,
        description: line.description,
        quantity: line.quantity,
        unitCostMinor: line.unitCostMinor,
        receivedQuantity: line.receivedQuantity,
      );
      // UUID text is case-insensitive in PostgreSQL; canonicalize before
      // duplicate detection so mixed-case spellings cannot bypass the guard.
      final partId = uuid(line.partId, 'partId');
      if (!seenPartIds.add(partId)) {
        throw ArgumentError.value(
          partId,
          'partId',
          'لا يمكن تكرار الصنف نفسه في أكثر من بند ضمن طلب الشراء الحالي.',
        );
      }
      final lineTotal = line.quantity * line.unitCostMinor;
      if (totalMinor > maxSafeMinor - lineTotal) {
        throw ArgumentError('إجمالي طلب الشراء يتجاوز الحد العددي المسموح.');
      }
      totalMinor += lineTotal;
    }
    if (lineCount == 0) {
      throw ArgumentError('يجب إضافة بند واحد على الأقل إلى طلب الشراء.');
    }
  }

  static void validatePeriod({
    required DateTime fromInclusive,
    required DateTime toExclusive,
    int maxDays = 400,
  }) {
    if (maxDays <= 0 ||
        !fromInclusive.isBefore(toExclusive) ||
        toExclusive.difference(fromInclusive) > Duration(days: maxDays)) {
      throw ArgumentError('الفترة الزمنية غير صالحة أو تتجاوز الحد المسموح.');
    }
  }

  static void validatePayment({
    required String invoiceId,
    required int amountMinor,
    required String method,
  }) {
    uuid(invoiceId, 'invoiceId');
    positiveAmountMinor(amountMinor, 'amountMinor');
    requiredText(method, 'method', maxLength: 40);
  }

  static void validateExpense({
    required String category,
    required String description,
    required int amountMinor,
  }) {
    requiredText(category, 'category', maxLength: 80);
    requiredText(description, 'description', maxLength: 500);
    positiveAmountMinor(amountMinor, 'amountMinor');
  }

  static void validateSupplier({
    required String name,
    String? email,
    String? phone,
  }) {
    requiredText(name, 'name', maxLength: 180);
    if (email != null && email.trim().isNotEmpty) {
      final normalized = email.trim();
      if (normalized.length > 254 ||
          !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
              .hasMatch(normalized)) {
        throw ArgumentError.value(
          email, 'email', 'صيغة البريد الإلكتروني غير صحيحة.');
      }
    }
    if (phone != null && phone.trim().length > 40) {
      throw ArgumentError.value(phone, 'phone', 'رقم الهاتف طويل جداً.');
    }
  }
}
