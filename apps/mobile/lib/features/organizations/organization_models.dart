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
