class WorkshopInputValidator {
  const WorkshopInputValidator._();

  static String requiredText(
    String value,
    String field, {
    int maxLength = 180,
  }) {
    final normalized = value.trim();
    if (normalized.isEmpty || normalized.runes.length > maxLength) {
      throw ArgumentError.value(
        value,
        field,
        'القيمة مطلوبة ويجب ألا تتجاوز $maxLength محرفاً.',
      );
    }
    return normalized;
  }

  static String? optionalText(String? value, {int maxLength = 2000}) {
    final normalized = value?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    if (normalized.runes.length > maxLength) {
      throw ArgumentError.value(
        value,
        'value',
        'النص أطول من الحد المسموح.',
      );
    }
    return normalized;
  }

  static String uuid(String value, String field) {
    final normalized = value.trim();
    final valid = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}
    if (value <= 0) {
      throw ArgumentError.value(value, field, 'يجب أن تكون الكمية أكبر من صفر.');
    }
    return value;
  }

  static int nonNegativeQuantity(int value, String field) {
    if (value < 0) {
      throw ArgumentError.value(value, field, 'لا يمكن أن تكون الكمية سالبة.');
    }
    return value;
  }

  static String? optionalEmail(String? value) {
    final normalized = optionalText(value, maxLength: 254);
    if (normalized == null) return null;
    final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
        .hasMatch(normalized);
    if (!valid) {
      throw ArgumentError.value(
        value,
        'email',
        'يرجى إدخال عنوان بريد إلكتروني صالح.',
      );
    }
    return normalized;
  }
}
,
    ).hasMatch(normalized);
    if (!valid) {
      throw ArgumentError.value(value, field, 'معرّف غير صالح.');
    }
    return normalized.toLowerCase();
  }

  static int positiveQuantity(int value, String field) {
    if (value <= 0) {
      throw ArgumentError.value(value, field, 'يجب أن تكون الكمية أكبر من صفر.');
    }
    return value;
  }

  static int nonNegativeQuantity(int value, String field) {
    if (value < 0) {
      throw ArgumentError.value(value, field, 'لا يمكن أن تكون الكمية سالبة.');
    }
    return value;
  }

  static String? optionalEmail(String? value) {
    final normalized = optionalText(value, maxLength: 254);
    if (normalized == null) return null;
    final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
        .hasMatch(normalized);
    if (!valid) {
      throw ArgumentError.value(
        value,
        'email',
        'يرجى إدخال عنوان بريد إلكتروني صالح.',
      );
    }
    return normalized;
  }
}
