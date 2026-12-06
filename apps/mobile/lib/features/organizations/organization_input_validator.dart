class OrganizationInputValidator {
  const OrganizationInputValidator._();

  static String name(String value, {int maxLength = 160}) {
    final normalized = value.trim();
    if (normalized.isEmpty || normalized.runes.length > maxLength) {
      throw ArgumentError.value(
        value,
        'name',
        'الاسم مطلوب ويجب ألا يتجاوز $maxLength محرفاً.',
      );
    }
    return normalized;
  }

  /// Normalizes a database identifier supplied by the current UI context.
  ///
  /// This is input hygiene only; PostgreSQL RLS remains the authorization
  /// boundary and must independently verify organization/branch membership.
  static String id(String value, {String field = 'id'}) {
    final normalized = value.trim();
    if (normalized.isEmpty || normalized.length > 128) {
      throw ArgumentError.value(
        value,
        field,
        'معرّف المؤسسة أو العضو أو الفرع غير صالح.',
      );
    }
    return normalized;
  }

  /// Validates identifiers for tables whose primary keys are UUIDs.
  /// This is input validation only; backend authorization remains mandatory.
  static String uuid(String value, {String field = 'id'}) {
    final normalized = id(value, field: field).toLowerCase();
    if (!RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}
    if (value == null || value.trim().isEmpty) return null;
    return id(value, field: field);
  }

  static String? branchCode(String? value, {int maxLength = 32}) {
    final normalized = value?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    if (normalized.runes.length > maxLength) {
      throw ArgumentError.value(
        value,
        'code',
        'رمز الفرع أطول من الحد المسموح.',
      );
    }
    return normalized;
  }

  static String email(String value) {
    final normalized = value.trim().toLowerCase();
    if (normalized.length > 320 ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalized)) {
      throw const FormatException('أدخل بريداً إلكترونياً صحيحاً.');
    }
    return normalized;
  }

  static String role(String value, {bool allowOwner = false}) {
    const roles = {'admin', 'manager', 'technician', 'accountant', 'viewer'};
    if (!roles.contains(value) && !(allowOwner && value == 'owner')) {
      throw ArgumentError.value(value, 'role', 'الدور غير مسموح.');
    }
    return value;
  }
}
,
    ).hasMatch(normalized)) {
      throw ArgumentError.value(
        value,
        field,
        'يجب أن يكون المعرّف بصيغة UUID صحيحة.',
      );
    }
    return normalized;
  }

  static String? optionalId(String? value, {String field = 'id'}) {
    if (value == null || value.trim().isEmpty) return null;
    return id(value, field: field);
  }

  static String? branchCode(String? value, {int maxLength = 32}) {
    final normalized = value?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    if (normalized.runes.length > maxLength) {
      throw ArgumentError.value(
        value,
        'code',
        'رمز الفرع أطول من الحد المسموح.',
      );
    }
    return normalized;
  }

  static String email(String value) {
    final normalized = value.trim().toLowerCase();
    if (normalized.length > 320 ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalized)) {
      throw const FormatException('أدخل بريداً إلكترونياً صحيحاً.');
    }
    return normalized;
  }

  static String role(String value, {bool allowOwner = false}) {
    const roles = {'admin', 'manager', 'technician', 'accountant', 'viewer'};
    if (!roles.contains(value) && !(allowOwner && value == 'owner')) {
      throw ArgumentError.value(value, 'role', 'الدور غير مسموح.');
    }
    return value;
  }
}
