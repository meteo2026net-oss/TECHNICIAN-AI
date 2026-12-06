class OrganizationInputValidator {
  const OrganizationInputValidator._();

  static String name(String value, {int maxLength = 160}) {
    final normalized = value.trim();
    if (normalized.isEmpty || normalized.runes.length > maxLength) {
      throw ArgumentError.value(value, 'name', 'الاسم مطلوب ويجب ألا يتجاوز $maxLength محرفاً.');
    }
    return normalized;
  }

  static String? branchCode(String? value, {int maxLength = 32}) {
    final normalized = value?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    if (normalized.runes.length > maxLength) {
      throw ArgumentError.value(value, 'code', 'رمز الفرع أطول من الحد المسموح.');
    }
    return normalized;
  }
}
