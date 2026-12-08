import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'organization_models.dart';
import 'organization_repository.dart';
import '../specialties/specialty_catalog.dart';

class OrganizationManagementPage extends StatefulWidget {
  const OrganizationManagementPage({super.key});
  @override
  State<OrganizationManagementPage> createState() => _OrganizationManagementPageState();
}

class _OrganizationManagementPageState extends State<OrganizationManagementPage> {
  late final OrganizationRepository _repository;
  late Future<List<OrganizationMembership>> _memberships;
  Future<List<OrganizationBranch>>? _branches;
  Future<List<OrganizationInvitation>>? _invitations;
  Future<List<OrganizationMember>>? _members;
  Future<List<OrganizationMemberEvent>>? _memberEvents;
  Future<List<SpecialtySubscription>>? _specialtySubscriptions;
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
      _invitations = _repository.listInvitations(_selectedOrganizationId!);
      _members = _repository.listMembers(_selectedOrganizationId!);
      _memberEvents = _repository.listMemberEvents(_selectedOrganizationId!);
      _specialtySubscriptions =
          _repository.listMySpecialtySubscriptions(_selectedOrganizationId!);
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
      _invitations = selected == null ? null : _repository.listInvitations(selected);
      _members = selected == null ? null : _repository.listMembers(selected);
      _memberEvents = selected == null ? null : _repository.listMemberEvents(selected);
      _specialtySubscriptions = selected == null
          ? null
          : _repository.listMySpecialtySubscriptions(selected);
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


  Future<void> _manageMemberBranches(OrganizationMember member) async {
    late final List<OrganizationBranch> branches;
    late final Set<String> assigned;
    try {
      branches = await _repository.listBranches(member.organizationId);
      assigned = await _repository.listMemberBranchIds(
        organizationId: member.organizationId,
        memberUserId: member.userId,
      );
    } catch (_) {
      _message('تعذر تحميل نطاق الفروع. تحقق من الاتصال والصلاحيات ثم أعد المحاولة.');
      return;
    }
    if (!mounted) return;
    final selected = Set<String>.from(assigned);
    final result = await showDialog<Set<String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('تحديد فروع العضو'),
          content: SizedBox(
            width: 420,
            child: branches.isEmpty
                ? const Text('لا توجد فروع متاحة في هذه المؤسسة.')
                : ListView(
                    shrinkWrap: true,
                    children: branches.map((branch) => CheckboxListTile(
                      value: selected.contains(branch.id),
                      title: Text(branch.name),
                      subtitle: Text(branch.code ?? 'دون رمز'),
                      controlAffinity: ListTileControlAffinity.leading,
                      onChanged: (checked) => setDialogState(() {
                        if (checked == true) {
                          selected.add(branch.id);
                        } else {
                          selected.remove(branch.id);
                        }
                      }),
                    )).toList(growable: false),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                Set<String>.from(selected),
              ),
              child: const Text('حفظ النطاق'),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;
    try {
      await _repository.setMemberBranches(
        organizationId: member.organizationId,
        memberUserId: member.userId,
        branchIds: result,
      );
      if (mounted) _message('تم تحديث فروع العضو وتسجيل التغييرات في سجل التدقيق.');
    } catch (_) {
      _message('تعذر تحديث فروع العضو. تحقق من الصلاحيات ثم أعد المحاولة.');
    }
  }

  Future<void> _manageMember(
    OrganizationMember member,
    OrganizationMembership actor,
  ) async {
    if (!{'owner', 'admin'}.contains(actor.role) ||
        member.role == 'owner' ||
        (actor.role == 'admin' && member.role == 'admin')) {
      return;
    }
    String? newRole;
    final roles = actor.role == 'owner'
        ? const ['admin', 'manager', 'technician', 'accountant', 'viewer']
        : const ['manager', 'technician', 'accountant', 'viewer'];
    final selectedRole = await showDialog<String?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تغيير دور العضو'),
        content: DropdownButtonFormField<String>(
          initialValue: roles.contains(member.role) ? member.role : roles.last,
          items: roles.map((role) => DropdownMenuItem(
            value: role,
            child: Text(_roleLabel(role)),
          )).toList(growable: false),
          onChanged: (value) => newRole = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, newRole),
            child: const Text('حفظ الدور'),
          ),
        ],
      ),
    );
    if (selectedRole == null || selectedRole == member.role) return;
    try {
      await _repository.manageMember(
        organizationId: member.organizationId,
        memberUserId: member.userId,
        newRole: selectedRole,
      );
      if (mounted) {
        setState(() => _members = _repository.listMembers(member.organizationId));
        _message('تم تحديث دور العضو وتسجيل العملية في سجل التدقيق.');
      }
    } catch (_) {
      _message('تعذر تغيير الدور. تحقق من الصلاحيات ثم أعد المحاولة.');
    }
  }

  Future<void> _toggleMemberSuspension(OrganizationMember member) async {
    final suspend = member.status != 'suspended';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(suspend ? 'تعليق عضوية الموظف' : 'إعادة تفعيل العضوية'),
        content: Text(suspend
            ? 'سيتم تعليق عضويته وصلاحياته ضمن نطاق المؤسسة الذي يطبق فحوص العضوية. لا يعني ذلك إيقاف تسجيل دخوله إلى التطبيق كله قبل اكتمال ترحيل جميع الوحدات إلى صلاحيات المؤسسات، ولن تُحذف بياناته.'
            : 'هل تريد إعادة تفعيل عضوية هذا الحساب؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(suspend ? 'تعليق العضوية' : 'إعادة التفعيل'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.manageMember(
        organizationId: member.organizationId,
        memberUserId: member.userId,
        newStatus: suspend ? 'suspended' : 'active',
      );
      if (mounted) {
        setState(() => _members = _repository.listMembers(member.organizationId));
        _message(suspend ? 'تم تعليق العضوية.' : 'تمت إعادة تفعيل العضوية.');
      }
    } catch (_) {
      _message('تعذر تحديث حالة العضوية. تحقق من الصلاحيات ثم أعد المحاولة.');
    }
  }

  Future<void> _createInvitation(OrganizationMembership membership) async {
    if (!{'owner', 'admin', 'manager'}.contains(membership.role)) return;
    late final List<OrganizationBranch> branches;
    try {
      branches = await _repository.listBranches(membership.organizationId);
    } catch (_) {
      _message('تعذر تحميل الفروع. تحقق من الاتصال والصلاحيات ثم أعد المحاولة.');
      return;
    }
    if (!mounted) return;
    final email = TextEditingController();
    String role = 'technician';
    String? branchId;
    final roles = membership.role == 'manager'
        ? const ['technician', 'viewer']
        : const ['admin', 'manager', 'technician', 'accountant', 'viewer'];
    try {
      final values = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('دعوة عضو إلى المؤسسة'),
            content: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'البريد الإلكتروني *'),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: role,
                    decoration: const InputDecoration(labelText: 'الدور'),
                    items: roles.map((value) => DropdownMenuItem(
                      value: value,
                      child: Text(_roleLabel(value)),
                    )).toList(growable: false),
                    onChanged: (value) {
                      if (value != null) setDialogState(() => role = value);
                    },
                  ),
                  DropdownButtonFormField<String?>(
                    initialValue: branchId,
                    decoration: InputDecoration(
                      labelText: role == 'admin'
                          ? 'الفرع (اختياري لمسؤول المؤسسة)'
                          : 'الفرع (مطلوب لهذا الدور)',
                    ),
                    items: [
                      if (role == 'admin')
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('كل فروع المؤسسة'),
                        ),
                      ...branches.map((branch) => DropdownMenuItem<String?>(
                        value: branch.id,
                        child: Text(branch.name),
                      )),
                    ],
                    onChanged: (value) => setDialogState(() => branchId = value),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'الدعوة مرتبطة بالبريد الإلكتروني، ويجب على المدعو تسجيل الدخول ببريد موثّق لقبولها.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: role == 'admin' || branchId != null
                    ? () => Navigator.pop(dialogContext, {
                        'email': email.text,
                        'role': role,
                        'branchId': branchId ?? '',
                      })
                    : null,
                child: const Text('إنشاء الدعوة'),
              ),
            ],
          ),
        ),
      );
      if (values == null) return;
      final invitationId = await _repository.createInvitation(
        organizationId: membership.organizationId,
        email: values['email']!,
        role: values['role']!,
        branchId: values['branchId']!.isEmpty ? null : values['branchId'],
      );
      if (!mounted) return;
      setState(() {
        _invitations = _repository.listInvitations(membership.organizationId);
      });
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('تم إنشاء الدعوة'),
          content: SelectableText(
            'معرّف الدعوة:\n$invitationId\n\nأرسله إلى الشخص المدعو. يجب أن يستخدم الحساب بريده الإلكتروني الموثّق المطابق.',
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: invitationId));
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              child: const Text('نسخ المعرّف'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      );
    } catch (_) {
      _message('تعذر إنشاء الدعوة. تحقق من البريد والصلاحيات ثم أعد المحاولة.');
    } finally {
      email.dispose();
    }
  }

  Future<void> _revokeInvitation(
    OrganizationInvitation invitation,
    OrganizationMembership membership,
  ) async {
    if (invitation.status != 'pending') return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إلغاء الدعوة'),
        content: Text('هل تريد إلغاء الدعوة المرسلة إلى ${invitation.email}؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('إلغاء الدعوة'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.revokeInvitation(invitation.id);
      if (mounted) {
        setState(() {
          _invitations = _repository.listInvitations(membership.organizationId);
        });
        _message('تم إلغاء الدعوة.');
      }
    } catch (_) {
      _message('تعذر إلغاء الدعوة. تحقق من الصلاحيات ثم أعد المحاولة.');
    }
  }

  Future<void> _acceptInvitation() async {
    final invitationId = TextEditingController();
    try {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('قبول دعوة مؤسسة'),
          content: TextField(
            controller: invitationId,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'معرّف الدعوة'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('قبول الدعوة'),
            ),
          ],
        ),
      );
      if (accepted != true) return;
      final organizationId =
          await _repository.acceptInvitation(invitationId.text);
      await _reload(selectOrganizationId: organizationId);
      _message('تم قبول الدعوة والانضمام إلى المؤسسة.');
    } catch (_) {
      _message('تعذر قبول الدعوة. تحقق من صلاحية الدعوة ثم أعد المحاولة.');
    } finally {
      invitationId.dispose();
    }
  }

  Widget _retryMessage(String message, VoidCallback onRetry) => Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(message),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('إعادة المحاولة'),
          ),
        ],
      );

  Widget _specialtySubscriptionsCard(String organizationId) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'اشتراكات التخصصات المسجلة لحسابك',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'عرض معلومات فقط؛ صلاحية استخدام كل تخصص يتحقق منها الخادم عند تنفيذ العمليات.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              FutureBuilder<List<SpecialtySubscription>>(
                future: _specialtySubscriptions ??
                    _repository.listMySpecialtySubscriptions(organizationId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const LinearProgressIndicator(minHeight: 2);
                  }
                  if (snapshot.hasError) {
                    return _retryMessage(
                      'تعذر تحميل الاشتراكات. تحقق من الاتصال والصلاحيات.',
                      () => setState(() {
                        _specialtySubscriptions =
                            _repository.listMySpecialtySubscriptions(organizationId);
                      }),
                    );
                  }
                  final subscriptions = snapshot.data ?? const [];
                  if (subscriptions.isEmpty) {
                    return const Text(
                      'لا توجد اشتراكات تخصصات مسجلة لهذا الحساب في هذه المؤسسة.',
                    );
                  }
                  return Column(
                    children: subscriptions.map((subscription) {
                      final specialty =
                          SpecialtyCatalog.byId(subscription.specialtyId);
                      final expiry =
                          subscription.graceEndsAt ?? subscription.endsAt;
                      final expiryText = expiry == null
                          ? 'دون تاريخ انتهاء محدد'
                          : 'حتى ${MaterialLocalizations.of(context).formatMediumDate(expiry.toLocal())}';
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.workspace_premium_outlined),
                        title: Text(specialty?.nameAr ?? subscription.specialtyId),
                        subtitle: Text(
                          '${subscription.statusLabelAr} • $expiryText',
                        ),
                        dense: true,
                      );
                    }).toList(growable: false),
                  );
                },
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('المؤسسات والفروع'),
          actions: [
            IconButton(
              tooltip: 'قبول دعوة',
              onPressed: _acceptInvitation,
              icon: const Icon(Icons.mark_email_unread_outlined),
            ),
          ],
        ),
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
                              _invitations = _repository.listInvitations(value);
                              _members = _repository.listMembers(value);
                              _memberEvents = _repository.listMemberEvents(value);
                              _specialtySubscriptions =
                                  _repository.listMySpecialtySubscriptions(value);
                            });
                          },
                        ),
                        const SizedBox(height: 8),
                        Text('الدور: ${_roleLabel(selected.role)}'),
                      ],
                    ),
                  ),
                ),
                _specialtySubscriptionsCard(selectedId!),
                if ({'owner', 'admin', 'manager'}.contains(selected.role))
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      onPressed: () => _createInvitation(selected),
                      icon: const Icon(Icons.person_add_alt_1),
                      label: const Text('دعوة موظف'),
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
                    if ({'owner', 'admin'}.contains(selected.role))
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
                      return _retryMessage(
                        'تعذر تحميل الفروع. تحقق من صلاحيات الوصول.',
                        () => setState(() {
                          _branches = _repository.listBranches(selectedId);
                        }),
                      );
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
                if ({'owner', 'admin'}.contains(selected.role)) ...[
                  const SizedBox(height: 20),
                  const Text(
                    'أعضاء المؤسسة',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  FutureBuilder<List<OrganizationMember>>(
                    future: _members,
                    builder: (context, memberSnapshot) {
                      if (memberSnapshot.connectionState == ConnectionState.waiting) {
                        return const LinearProgressIndicator();
                      }
                      if (memberSnapshot.hasError) {
                        return _retryMessage(
                          'تعذر تحميل أعضاء المؤسسة.',
                          () => setState(() {
                            _members = _repository.listMembers(selectedId);
                          }),
                        );
                      }
                      final members = memberSnapshot.data ?? [];
                      if (members.isEmpty) {
                        return const Text('لا يوجد أعضاء مسجلون.');
                      }
                      return Column(
                        children: members.map((member) {
                          final canManageMembers =
                              {'owner', 'admin'}.contains(selected.role);
                          final protected = member.role == 'owner' ||
                              member.userId == Supabase.instance.client.auth.currentUser?.id ||
                              (selected.role == 'admin' && member.role == 'admin');
                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                child: Icon(member.status == 'suspended'
                                    ? Icons.person_off_outlined
                                    : Icons.person_outline),
                              ),
                              title: Text('عضو • ${member.userId.substring(0, 8)}'),
                              subtitle: Text(
                                '${_roleLabel(member.role)} • ${member.status == 'suspended' ? 'معلّق' : 'نشط'}',
                              ),
                              trailing: protected || !canManageMembers
                                  ? Chip(
                                      label: Text(canManageMembers ? 'محمي' : 'عرض فقط'),
                                    )
                                  : PopupMenuButton<String>(
                                      onSelected: (action) {
                                        if (action == 'role') {
                                          _manageMember(member, selected);
                                        } else if (action == 'status') {
                                          _toggleMemberSuspension(member);
                                        } else if (action == 'branches') {
                                          _manageMemberBranches(member);
                                        }
                                      },
                                      itemBuilder: (context) => [
                                        const PopupMenuItem(
                                          value: 'role',
                                          child: Text('تغيير الدور'),
                                        ),
                                        PopupMenuItem(
                                          value: 'status',
                                          child: Text(member.status == 'suspended'
                                              ? 'إعادة التفعيل'
                                              : 'تعليق العضوية'),
                                        ),
                                        if (member.status == 'active')
                                          const PopupMenuItem(
                                            value: 'branches',
                                            child: Text('إدارة الفروع المسموحة'),
                                          ),
                                      ],
                                    ),
                            ),
                          );
                        }).toList(growable: false),
                      );
                    },
                  ),
                ],
                if ({'owner', 'admin'}.contains(selected.role)) ...[
                  const SizedBox(height: 20),
                  const Text(
                    'سجل تدقيق العضويات',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  FutureBuilder<List<OrganizationMemberEvent>>(
                    future: _memberEvents,
                    builder: (context, eventSnapshot) {
                      if (eventSnapshot.connectionState == ConnectionState.waiting) {
                        return const LinearProgressIndicator();
                      }
                      if (eventSnapshot.hasError) {
                        return _retryMessage(
                          'تعذر تحميل سجل التدقيق.',
                          () => setState(() {
                            _memberEvents =
                                _repository.listMemberEvents(selectedId);
                          }),
                        );
                      }
                      final events = eventSnapshot.data ?? [];
                      if (events.isEmpty) {
                        return const Text('لا توجد تغييرات مسجلة على العضويات.');
                      }
                      return Column(
                        children: events.map((event) {
                          final date = event.createdAt.toLocal();
                          final when =
                              '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
                          final action = switch (event.eventType) {
                            'suspended' => 'تعليق عضوية',
                            'reactivated' => 'إعادة تفعيل عضوية',
                            _ => 'تغيير دور',
                          };
                          return ListTile(
                            dense: true,
                            leading: const Icon(Icons.policy_outlined),
                            title: Text('$action • ${event.memberUserId.substring(0, 8)}'),
                            subtitle: Text(
                              '${_roleLabel(event.oldRole)} ← ${_roleLabel(event.newRole)} • $when',
                            ),
                          );
                        }).toList(growable: false),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 20),
                const Text(
                  'الدعوات المرسلة',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                FutureBuilder<List<OrganizationInvitation>>(
                  future: _invitations,
                  builder: (context, invitationSnapshot) {
                    if (invitationSnapshot.connectionState == ConnectionState.waiting) {
                      return const LinearProgressIndicator();
                    }
                    if (invitationSnapshot.hasError) {
                      return _retryMessage(
                        'تعذر تحميل الدعوات بهذه الصلاحية.',
                        () => setState(() {
                          _invitations = _repository.listInvitations(selectedId);
                        }),
                      );
                    }
                    final invitations = invitationSnapshot.data ?? [];
                    if (invitations.isEmpty) {
                      return const Text('لا توجد دعوات مسجلة.');
                    }
                    return Column(
                      children: invitations.map((invitation) => Card(
                        child: ListTile(
                          leading: Icon(
                            invitation.status == 'pending'
                                ? Icons.mark_email_unread_outlined
                                : Icons.verified_outlined,
                          ),
                          title: Text(invitation.email),
                          subtitle: Text(
                            '${_roleLabel(invitation.role)} • ${invitation.status} • تنتهي: ${invitation.expiresAt.toLocal().toString().split(' ').first}',
                          ),
                          trailing: Wrap(
                            spacing: 0,
                            children: [
                              IconButton(
                                tooltip: 'نسخ معرّف الدعوة',
                                onPressed: () async {
                                  await Clipboard.setData(
                                    ClipboardData(text: invitation.id),
                                  );
                                  _message('تم نسخ معرّف الدعوة.');
                                },
                                icon: const Icon(Icons.copy),
                              ),
                              if (invitation.status == 'pending' &&
                                  {'owner', 'admin', 'manager'}.contains(selected.role))
                                IconButton(
                                  tooltip: 'إلغاء الدعوة',
                                  onPressed: () => _revokeInvitation(invitation, selected),
                                  icon: const Icon(Icons.cancel_outlined),
                                ),
                            ],
                          ),
                        ),
                      )).toList(growable: false),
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
