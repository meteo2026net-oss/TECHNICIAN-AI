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
    if (normalized.length > maxLength) {
      throw ArgumentError.value(
        value,
        'value',
        'النص أطول من الحد المسموح.',
      );
    }
    return normalized;
  }
}
