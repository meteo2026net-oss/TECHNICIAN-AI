class OrganizationMembership {
  const OrganizationMembership({required this.organizationId, required this.organizationName, required this.role, required this.status});
  final String organizationId;
  final String organizationName;
  final String role;
  final String status;
  factory OrganizationMembership.fromJson(Map<String, dynamic> json) {
    final organization = json['organizations'] as Map<String, dynamic>?;
    return OrganizationMembership(
      organizationId: json['organization_id'] as String,
      organizationName: organization?['name'] as String? ?? 'مؤسسة',
      role: json['role'] as String,
      status: json['membership_status'] as String,
    );
  }
}

class OrganizationBranch {
  const OrganizationBranch({required this.id, required this.organizationId, required this.name, required this.isDefault, this.code});
  final String id;
  final String organizationId;
  final String name;
  final bool isDefault;
  final String? code;
  factory OrganizationBranch.fromJson(Map<String, dynamic> json) => OrganizationBranch(
    id: json['id'] as String,
    organizationId: json['organization_id'] as String,
    name: json['name'] as String,
    isDefault: json['is_default'] as bool? ?? false,
    code: json['code'] as String?,
  );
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
        id: json['id'] as String,
        organizationId: json['organization_id'] as String,
        email: json['invited_email'] as String,
        role: json['role'] as String,
        status: json['status'] as String,
        expiresAt: DateTime.parse(json['expires_at'] as String),
        branchId: json['branch_id'] as String?,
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
        organizationId: json['organization_id'] as String,
        userId: json['user_id'] as String,
        role: json['role'] as String,
        status: json['membership_status'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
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
        id: json['id'] as String,
        organizationId: json['organization_id'] as String,
        memberUserId: json['member_user_id'] as String,
        actorUserId: json['actor_user_id'] as String,
        eventType: json['event_type'] as String,
        oldRole: json['old_role'] as String,
        newRole: json['new_role'] as String,
        oldStatus: json['old_status'] as String,
        newStatus: json['new_status'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}
