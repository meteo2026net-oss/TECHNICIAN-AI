class _OrganizationJson {
  const _OrganizationJson._();

  static String text(
    Map<String, dynamic> json,
    String key, {
    int maxLength = 320,
  }) {
    final value = json[key];
    if (value is! String) {
      throw FormatException('حقل المؤسسة $key يجب أن يكون نصاً.');
    }
    final normalized = value.trim();
    if (normalized.isEmpty || normalized.runes.length > maxLength) {
      throw FormatException('حقل المؤسسة $key فارغ أو أطول من الحد المسموح.');
    }
    return normalized;
  }

  static String? optionalText(
    Map<String, dynamic> json,
    String key, {
    int maxLength = 320,
  }) {
    final value = json[key];
    if (value == null) return null;
    if (value is! String) {
      throw FormatException('حقل المؤسسة $key يجب أن يكون نصاً.');
    }
    final normalized = value.trim();
    if (normalized.isEmpty) return null;
    if (normalized.runes.length > maxLength) {
      throw FormatException('حقل المؤسسة $key أطول من الحد المسموح.');
    }
    return normalized;
  }

  static DateTime dateTime(Map<String, dynamic> json, String key) {
    final value = text(json, key, maxLength: 64);
    try {
      return DateTime.parse(value);
    } on FormatException {
      throw FormatException('تاريخ المؤسسة $key غير صالح.');
    }
  }

  static DateTime? optionalDateTime(Map<String, dynamic> json, String key) {
    final value = optionalText(json, key, maxLength: 64);
    if (value == null) return null;
    try {
      return DateTime.parse(value);
    } on FormatException {
      throw FormatException('تاريخ المؤسسة $key غير صالح.');
    }
  }
}

class OrganizationMembership {
  const OrganizationMembership({
    required this.organizationId,
    required this.organizationName,
    required this.role,
    required this.status,
  });

  final String organizationId;
  final String organizationName;
  final String role;
  final String status;

  factory OrganizationMembership.fromJson(Map<String, dynamic> json) {
    final relation = json['organizations'];
    final organization = relation is Map<String, dynamic> ? relation : null;
    return OrganizationMembership(
      organizationId: _OrganizationJson.text(json, 'organization_id', maxLength: 128),
      organizationName: organization == null
          ? 'مؤسسة'
          : _OrganizationJson.optionalText(organization, 'name', maxLength: 160) ?? 'مؤسسة',
      role: _OrganizationJson.text(json, 'role', maxLength: 40),
      status: _OrganizationJson.text(json, 'membership_status', maxLength: 32),
    );
  }
}

class OrganizationBranch {
  const OrganizationBranch({
    required this.id,
    required this.organizationId,
    required this.name,
    required this.isDefault,
    this.code,
  });

  final String id;
  final String organizationId;
  final String name;
  final bool isDefault;
  final String? code;

  factory OrganizationBranch.fromJson(Map<String, dynamic> json) {
    final isDefault = json['is_default'];
    if (isDefault != null && isDefault is! bool) {
      throw const FormatException('قيمة الفرع الافتراضي غير صالحة.');
    }
    return OrganizationBranch(
      id: _OrganizationJson.text(json, 'id', maxLength: 128),
      organizationId: _OrganizationJson.text(json, 'organization_id', maxLength: 128),
      name: _OrganizationJson.text(json, 'name', maxLength: 120),
      isDefault: isDefault as bool? ?? false,
      code: _OrganizationJson.optionalText(json, 'code', maxLength: 32),
    );
  }
}

class OrganizationInvitation {
  const OrganizationInvitation({
    required this.id,
    required this.organizationId,
    required this.email,
    required this.role,
    required this.status,
    required this.expiresAt,
    this.branchId,
  });

  final String id;
  final String organizationId;
  final String email;
  final String role;
  final String status;
  final DateTime expiresAt;
  final String? branchId;

  factory OrganizationInvitation.fromJson(Map<String, dynamic> json) =>
      OrganizationInvitation(
        id: _OrganizationJson.text(json, 'id', maxLength: 128),
        organizationId: _OrganizationJson.text(json, 'organization_id', maxLength: 128),
        email: _OrganizationJson.text(json, 'invited_email', maxLength: 320),
        role: _OrganizationJson.text(json, 'role', maxLength: 40),
        status: _OrganizationJson.text(json, 'status', maxLength: 32),
        expiresAt: _OrganizationJson.dateTime(json, 'expires_at'),
        branchId: _OrganizationJson.optionalText(json, 'branch_id', maxLength: 128),
      );
}

class OrganizationMember {
  const OrganizationMember({
    required this.organizationId,
    required this.userId,
    required this.role,
    required this.status,
    required this.createdAt,
  });

  final String organizationId;
  final String userId;
  final String role;
  final String status;
  final DateTime createdAt;

  factory OrganizationMember.fromJson(Map<String, dynamic> json) =>
      OrganizationMember(
        organizationId: _OrganizationJson.text(json, 'organization_id', maxLength: 128),
        userId: _OrganizationJson.text(json, 'user_id', maxLength: 128),
        role: _OrganizationJson.text(json, 'role', maxLength: 40),
        status: _OrganizationJson.text(json, 'membership_status', maxLength: 32),
        createdAt: _OrganizationJson.dateTime(json, 'created_at'),
      );
}

class OrganizationMemberEvent {
  const OrganizationMemberEvent({
    required this.id,
    required this.organizationId,
    required this.memberUserId,
    required this.actorUserId,
    required this.eventType,
    required this.oldRole,
    required this.newRole,
    required this.oldStatus,
    required this.newStatus,
    required this.createdAt,
  });

  final String id;
  final String organizationId;
  final String memberUserId;
  final String actorUserId;
  final String eventType;
  final String oldRole;
  final String newRole;
  final String oldStatus;
  final String newStatus;
  final DateTime createdAt;

  factory OrganizationMemberEvent.fromJson(Map<String, dynamic> json) =>
      OrganizationMemberEvent(
        id: _OrganizationJson.text(json, 'id', maxLength: 128),
        organizationId: _OrganizationJson.text(json, 'organization_id', maxLength: 128),
        memberUserId: _OrganizationJson.text(json, 'member_user_id', maxLength: 128),
        actorUserId: _OrganizationJson.text(json, 'actor_user_id', maxLength: 128),
        eventType: _OrganizationJson.text(json, 'event_type', maxLength: 48),
        oldRole: _OrganizationJson.text(json, 'old_role', maxLength: 40),
        newRole: _OrganizationJson.text(json, 'new_role', maxLength: 40),
        oldStatus: _OrganizationJson.text(json, 'old_status', maxLength: 32),
        newStatus: _OrganizationJson.text(json, 'new_status', maxLength: 32),
        createdAt: _OrganizationJson.dateTime(json, 'created_at'),
      );
}

/// Read-only view of a technician's server-managed specialty entitlement.
/// This model is informational only; privileged operations must verify access
/// again on the backend and must not trust client-side status labels.
class SpecialtySubscription {
  const SpecialtySubscription({
    required this.id,
    required this.organizationId,
    required this.subscriberUserId,
    required this.specialtyId,
    required this.status,
    this.startsAt,
    this.endsAt,
    this.graceEndsAt,
  });

  final String id;
  final String organizationId;
  final String subscriberUserId;
  final String specialtyId;
  final String status;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final DateTime? graceEndsAt;

  String get statusLabelAr => switch (status) {
        'trialing' => 'فترة تجريبية',
        'active' => 'نشط',
        'past_due' => 'متأخر السداد',
        'grace_period' => 'مهلة سماح',
        'expired' => 'منتهي',
        'cancelled' => 'ملغي',
        _ => 'حالة غير معروفة',
      };

  factory SpecialtySubscription.fromJson(Map<String, dynamic> json) =>
      SpecialtySubscription(
        id: _OrganizationJson.text(json, 'id', maxLength: 128),
        organizationId: _OrganizationJson.text(json, 'organization_id', maxLength: 128),
        subscriberUserId: _OrganizationJson.text(json, 'subscriber_user_id', maxLength: 128),
        specialtyId: _OrganizationJson.text(json, 'specialty_id', maxLength: 80),
        status: _OrganizationJson.text(json, 'status', maxLength: 32),
        startsAt: _OrganizationJson.optionalDateTime(json, 'starts_at'),
        endsAt: _OrganizationJson.optionalDateTime(json, 'ends_at'),
        graceEndsAt: _OrganizationJson.optionalDateTime(json, 'grace_ends_at'),
      );
}
