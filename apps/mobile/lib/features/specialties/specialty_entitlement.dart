/// Read-only subscription state received from a trusted backend.
///
/// [isDisplayActiveAt] is only a presentation hint for the UI. It must never
/// be used as an authorization decision; server-side entitlements and RLS are
/// authoritative.
class SpecialtyEntitlement {
  const SpecialtyEntitlement({
    required this.organizationId,
    required this.subscriberUserId,
    required this.specialtyId,
    required this.status,
    this.startsAt,
    this.endsAt,
    this.graceEndsAt,
  });

  final String organizationId;
  final String subscriberUserId;
  final String specialtyId;
  final String status;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final DateTime? graceEndsAt;

  factory SpecialtyEntitlement.fromJson(Map<String, dynamic> json) {
    String requiredText(String key) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Invalid entitlement field: $key');
      }
      return value.trim();
    }

    DateTime? date(String key) {
      final value = json[key];
      if (value == null) return null;
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Invalid entitlement date: $key');
      }
      final parsed = DateTime.tryParse(value);
      if (parsed == null) {
        throw FormatException('Invalid entitlement date: $key');
      }
      return parsed;
    }

    return SpecialtyEntitlement(
      organizationId: requiredText('organization_id'),
      subscriberUserId: requiredText('subscriber_user_id'),
      specialtyId: requiredText('specialty_id'),
      status: requiredText('status'),
      startsAt: date('starts_at'),
      endsAt: date('ends_at'),
      graceEndsAt: date('grace_ends_at'),
    );
  }

  /// Indicates whether the UI may label this entitlement as currently active.
  /// The server must independently enforce every paid feature.
  bool isDisplayActiveAt(DateTime now) {
    if (startsAt != null && now.isBefore(startsAt!)) return false;

    if (status == 'active' || status == 'trialing') {
      return endsAt == null || now.isBefore(endsAt!);
    }

    if (status == 'grace_period') {
      return graceEndsAt != null && now.isBefore(graceEndsAt!);
    }

    return false;
  }
}
