import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'organization_models.dart';
import 'organization_repository.dart';

class OrganizationManagementPage extends StatefulWidget {
  const OrganizationManagementPage({super.key});
  @override
  State<OrganizationManagementPage> createState() => _OrganizationManagementPageState();
}

class _OrganizationManagementPageState extends State<OrganizationManagementPage> {
  late final OrganizationRepository _repository;
  late Future<List<OrganizationMembership>> _memberships;
  Future<List<OrganizationBranch>>? _branches;
  String? _selectedOrganizationId;

  @override
  void initState() {
    super.initState();
    _repository = OrganizationRepository(Supabase.instance.client);
    _memberships = _loadMemberships();
  }

  Future<List<OrganizationMembership>> _loadMemberships() async {
    final memberships = await _repository.listMyOrganizations();
    if (mounted && _selectedOrganizationId == null && memberships.isNotEmpty) {
      _selectedOrganizationId = memberships.first.organizationId;
      _branches = _repository.listBranches(_selectedOrganizationId!);
    }
    return memberships;
  }

  Future<void> _reload({String? selectOrganizationId}) async {
    final memberships = await _repository.listMyOrganizations();
    if (!mounted) return;
    final selected = selectOrganizationId ??
        (_selectedOrganizationId != null &&
                memberships.any((m) => m.organizationId == _selectedOrganizationId)
            ? _selectedOrganizationId
            : memberships.isEmpty
                ? null
                : memberships.first.organizationId);
    setState(() {
      _selectedOrganizationId = selected;
      _memberships = Future.value(memberships);
      _branches = selected == null ? null : _repository.listBranches(selected);
    });
  }

  void _message(String value) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
    }
  }

  Future<void> _createOrganization() async {
    final name = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إنشاء مؤسسة'),
        content: TextField(
          controller: name,
          autofocus: true,
          maxLength: 160,
          decoration: const InputDecoration(labelText: 'اسم المؤسسة'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              name.text.trim().isNotEmpty,
            ),
            child: const Text('إنشاء'),
          ),
        ],
      ),
    );
    if (saved == true) {
      try {
        final id = await _repository.createOrganization(name.text);
        await _reload(selectOrganizationId: id);
        _message('تم إنشاء المؤسسة والفرع الرئيسي.');
      } catch (_) {
        _message('تعذر إنشاء المؤسسة. تأكد من تطبيق مخطط المؤسسات على Supabase.');
      }
    }
    name.dispose();
  }

  Future<void> _createBranch() async {
    final organizationId = _selectedOrganizationId;
    if (organizationId == null) return;
    final name = TextEditingController();
    final code = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إضافة فرع'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'اسم الفرع'),
            ),
            TextField(
              controller: code,
              maxLength: 40,
              decoration: const InputDecoration(labelText: 'رمز الفرع (اختياري)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              name.text.trim().isNotEmpty,
            ),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (saved == true) {
      try {
        await _repository.createBranch(
          organizationId: organizationId,
          name: name.text,
          code: code.text,
        );
        if (mounted) {
          setState(() {
            _branches = _repository.listBranches(organizationId);
          });
        }
      } catch (_) {
        _message('تعذر إضافة الفرع. تحقق من صلاحيات المؤسسة ومخطط قاعدة البيانات.');
      }
    }
    name.dispose();
    code.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('المؤسسات والفروع')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _createOrganization,
          icon: const Icon(Icons.add_business),
          label: const Text('مؤسسة جديدة'),
        ),
        body: FutureBuilder<List<OrganizationMembership>>(
          future: _memberships,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _FailureState(
                message: 'تعذر تحميل المؤسسات. قد لا يكون مخطط المؤسسات مطبقاً بعد.',
                onRetry: () => setState(() => _memberships = _loadMemberships()),
              );
            }
            final memberships = snapshot.data ?? [];
            if (memberships.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(28),
                  child: Text(
                    'لا توجد مؤسسة مرتبطة بحسابك بعد. أنشئ مؤسسة للبدء بإدارة الفروع.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            final selectedId = memberships.any(
              (m) => m.organizationId == _selectedOrganizationId,
            )
                ? _selectedOrganizationId
                : memberships.first.organizationId;
            final selected = memberships.firstWhere(
              (m) => m.organizationId == selectedId,
            );
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'المؤسسة النشطة',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          initialValue: selectedId,
                          isExpanded: true,
                          items: memberships
                              .map(
                                (m) => DropdownMenuItem(
                                  value: m.organizationId,
                                  child: Text(m.organizationName),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() {
                              _selectedOrganizationId = value;
                              _branches = _repository.listBranches(value);
                            });
                          },
                        ),
                        const SizedBox(height: 8),
                        Text('الدور: ${_roleLabel(selected.role)}'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'الفروع',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _createBranch,
                      icon: const Icon(Icons.add),
                      label: const Text('إضافة فرع'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FutureBuilder<List<OrganizationBranch>>(
                  future: _branches,
                  builder: (context, branchSnapshot) {
                    if (branchSnapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (branchSnapshot.hasError) {
                      return const Text('تعذر تحميل الفروع. تحقق من صلاحيات الوصول.');
                    }
                    final branches = branchSnapshot.data ?? [];
                    if (branches.isEmpty) {
                      return const Text('لا توجد فروع لهذه المؤسسة.');
                    }
                    return Column(
                      children: branches
                          .map(
                            (branch) => Card(
                              child: ListTile(
                                leading: Icon(
                                  branch.isDefault
                                      ? Icons.home_work_outlined
                                      : Icons.store_outlined,
                                ),
                                title: Text(branch.name),
                                subtitle: Text(branch.code ?? 'دون رمز'),
                                trailing: branch.isDefault
                                    ? const Chip(label: Text('رئيسي'))
                                    : null,
                              ),
                            ),
                          )
                          .toList(),
                    );
                  },
                ),
              ],
            );
          },
        ),
      );

  String _roleLabel(String role) => switch (role) {
        'owner' => 'مالك',
        'admin' => 'مدير النظام',
        'manager' => 'مدير',
        'technician' => 'فني',
        'accountant' => 'محاسب',
        'viewer' => 'مشاهد',
        _ => role,
      };
}

class _FailureState extends StatelessWidget {
  const _FailureState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 40),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              TextButton(
                onPressed: onRetry,
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
}
