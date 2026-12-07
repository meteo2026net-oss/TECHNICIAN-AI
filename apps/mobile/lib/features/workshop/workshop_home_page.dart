import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../organizations/organization_management_page.dart';
import '../organizations/organization_repository.dart';
import '../organizations/organization_scope.dart';
import '../commerce/commerce_management_page.dart';
import '../commerce/commerce_repository.dart';
import '../specialties/specialty_catalog_page.dart';
import '../specialties/specialty_access_page.dart';
import '../specialties/specialty_subscriptions_page.dart';
import 'workshop_models.dart';
import 'workshop_repository.dart';

class WorkshopHomePage extends StatefulWidget {
  const WorkshopHomePage({super.key});

  @override
  State<WorkshopHomePage> createState() => _WorkshopHomePageState();
}

class _WorkshopHomePageState extends State<WorkshopHomePage>
    with SingleTickerProviderStateMixin {
  late WorkshopRepository _repository;
  late final TabController _tabs;
  late Future<List<OrganizationOperationalScope>> _scopeFuture;
  int _scopeLoadGeneration = 0;
  int _specialtyPreferenceLoadGeneration = 0;
  OrganizationOperationalScope? _activeScope;
  late Future<List<WorkshopCustomer>> _customers;
  late Future<List<WorkOrder>> _orders;
  late Future<List<CustomerDevice>> _devices;
  late Future<List<InventoryPart>> _inventory;
  late Future<WorkshopDashboardMetrics> _dashboard;
  final Set<String> _selectedSpecialtyIds = <String>{};
  String _searchQuery = '';
  String _orderStatusFilter = 'all';

  @override
  void initState() {
    super.initState();
    _repository = WorkshopRepository(Supabase.instance.client);
    _tabs = TabController(length: 4, vsync: this);
    _customers = Future.value(const <WorkshopCustomer>[]);
    _orders = Future.value(const <WorkOrder>[]);
    _devices = Future.value(const <CustomerDevice>[]);
    _inventory = Future.value(const <InventoryPart>[]);
    _dashboard = Future.value(WorkshopDashboardMetrics.from(
      workOrders: const [],
      inventory: const [],
    ));
    _scopeFuture = _loadOperationalScopes();
  }

  Future<List<OrganizationOperationalScope>> _loadOperationalScopes() async {
    final generation = ++_scopeLoadGeneration;
    final scopes = await OrganizationRepository(
      Supabase.instance.client,
    ).listMyOperationalScopes();
    // A slower earlier refresh must never overwrite a newer result or the
    // branch the user selected while this request was in flight.
    if (!mounted || generation != _scopeLoadGeneration) return scopes;
    final preferredScope = _activeScope;
    setState(() {
      _activeScope = selectOperationalScope(
        scopes: scopes,
        preferred: preferredScope,
      );
      _repository = WorkshopRepository(
        Supabase.instance.client,
        scope: _activeScope,
      );
      if (_activeScope != null) {
        _reload();
      } else {
        _selectedSpecialtyIds.clear();
        _customers = Future.value(const <WorkshopCustomer>[]);
        _orders = Future.value(const <WorkOrder>[]);
        _devices = Future.value(const <CustomerDevice>[]);
        _inventory = Future.value(const <InventoryPart>[]);
        _dashboard = Future.value(WorkshopDashboardMetrics.from(
          workOrders: const [],
          inventory: const [],
        ));
      }
    });
    final activeScope = _activeScope;
    if (activeScope != null) {
      await _loadSpecialtyPreferences(activeScope);
    }
    return scopes;
  }

  Future<void> _loadSpecialtyPreferences(OrganizationOperationalScope scope) async {
    final generation = ++_specialtyPreferenceLoadGeneration;
    try {
      final ids = await OrganizationRepository(Supabase.instance.client)
          .listMySpecialtyPreferences(scope.organizationId);
      if (!mounted ||
          generation != _specialtyPreferenceLoadGeneration ||
          _activeScope?.organizationId != scope.organizationId) {
        return;
      }
      setState(() {
        _selectedSpecialtyIds..clear()..addAll(ids);
      });
    } catch (_) {
      if (mounted && generation == _specialtyPreferenceLoadGeneration) {
        _showError('تعذر تحميل التخصصات المحفوظة. تحقق من الاتصال ثم أعد المحاولة.');
      }
    }
  }

  Future<void> _openOrganizationManagement() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const OrganizationManagementPage(),
    ));
    if (!mounted) return;
    setState(() {
      _scopeFuture = _loadOperationalScopes();
    });
  }

  Widget _operationalScopeSelector() {
    return FutureBuilder<List<OrganizationOperationalScope>>(
      future: _scopeFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: LinearProgressIndicator(minHeight: 2),
          );
        }
        if (snapshot.hasError) {
          return Card(
            margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: ListTile(
              leading: const Icon(Icons.error_outline),
              title: const Text('تعذر تحميل المؤسسة والفرع'),
              subtitle: const Text('تحقق من اتصال الخلفية وصلاحيات العضوية.'),
              trailing: IconButton(
                tooltip: 'إعادة المحاولة',
                onPressed: () => setState(() {
                  _scopeFuture = _loadOperationalScopes();
                }),
                icon: const Icon(Icons.refresh),
              ),
            ),
          );
        }
        final scopes = snapshot.data ?? const <OrganizationOperationalScope>[];
        if (scopes.isEmpty) {
          return Card(
            margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: ListTile(
              leading: const Icon(Icons.business_outlined),
              title: const Text('لا توجد مؤسسة أو فروع متاحة'),
              subtitle: const Text('أنشئ مؤسسة أو اطلب من المدير إسناد فرع لحسابك.'),
              trailing: TextButton(
                onPressed: _openOrganizationManagement,
                child: const Text('إدارة المؤسسات'),
              ),
            ),
          );
        }
        final selected = _activeScope;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: DropdownButtonFormField<String>(
            initialValue: selected?.branchId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'المؤسسة والفرع النشط',
              prefixIcon: Icon(Icons.account_tree_outlined),
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: scopes.map((scope) => DropdownMenuItem<String>(
              value: scope.branchId,
              child: Text(
                '${scope.organizationName} — ${scope.branchName} (${scope.role})',
                overflow: TextOverflow.ellipsis,
              ),
            )).toList(growable: false),
            onChanged: (branchId) {
              if (branchId == null) return;
              final next = scopes.firstWhere(
                (scope) => scope.branchId == branchId,
              );
              final previousOrganizationId = _activeScope?.organizationId;
              setState(() {
                _activeScope = next;
                _repository = WorkshopRepository(
                  Supabase.instance.client,
                  scope: next,
                );
                if (previousOrganizationId != next.organizationId) {
                  // Never carry a previous organization's specialty selection
                  // into the newly selected organization while preferences load.
                  _selectedSpecialtyIds.clear();
                }
                _reload();
              });
              if (previousOrganizationId != next.organizationId) {
                _loadSpecialtyPreferences(next);
              }
            },
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _reload() {
    _customers = _repository.listCustomers();
    _orders = _repository.listWorkOrders();
    _devices = _repository.listDevices();
    _inventory = _repository.listInventory();
    _dashboard = _loadDashboardMetrics();
  }

  Future<WorkshopDashboardMetrics> _loadDashboardMetrics() async {
    final values = await Future.wait<Object>([_orders, _inventory]);
    return WorkshopDashboardMetrics.from(
      workOrders: values[0] as List<WorkOrder>,
      inventory: values[1] as List<InventoryPart>,
    );
  }

  Widget _dashboardSummary() => FutureBuilder<WorkshopDashboardMetrics>(
        future: _dashboard,
        builder: (context, snapshot) {
          // A replacement future can retain the previous branch's metrics
          // while the new scope is loading. Never display those stale values.
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LinearProgressIndicator(minHeight: 2);
          }
          if (snapshot.hasError) {
            return Card(
              margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: ListTile(
                leading: Icon(
                  Icons.error_outline,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: const Text('تعذر تحميل ملخص الورشة'),
                subtitle: const Text('تحقق من الاتصال ثم أعد المحاولة.'),
                trailing: IconButton(
                  tooltip: 'إعادة المحاولة',
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh),
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const LinearProgressIndicator(minHeight: 2);
          }
          final metrics = snapshot.data!;
          final color = Theme.of(context).colorScheme;
          Widget metric(String label, int value, IconData icon) =>
              Chip(avatar: Icon(icon, size: 18), label: Text('$label: $value'));
          return Card(
            margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Wrap(
                spacing: 6,
                runSpacing: 0,
                children: [
                  metric('أوامر مفتوحة', metrics.openWorkOrders, Icons.build_circle_outlined),
                  metric('مستلمة', metrics.receivedWorkOrders, Icons.move_to_inbox_outlined),
                  metric('قيد الفحص', metrics.diagnosingWorkOrders, Icons.search),
                  metric('بانتظار الموافقة', metrics.awaitingApprovalWorkOrders, Icons.fact_check_outlined),
                  metric('قيد الإصلاح', metrics.inProgressWorkOrders, Icons.handyman_outlined),
                  metric('بانتظار قطع', metrics.waitingForParts, Icons.hourglass_bottom),
                  metric('جاهز للتسليم', metrics.readyForDelivery, Icons.task_alt),
                  metric('مخزون منخفض', metrics.lowStockParts, Icons.warning_amber_rounded),
                  Chip(
                    avatar: Icon(Icons.remove_shopping_cart_outlined,
                        size: 18, color: metrics.outOfStockParts > 0 ? color.error : null),
                    label: Text('نفد المخزون: ${metrics.outOfStockParts}'),
                  ),
                ],
              ),
            ),
          );
        },
      );

  void _refresh() => setState(_reload);

  bool _isActiveScope(OrganizationOperationalScope scope) {
    final active = _activeScope;
    return mounted &&
        active != null &&
        active.organizationId == scope.organizationId &&
        active.branchId == scope.branchId;
  }

  Future<void> _showCustomerDetails(WorkshopCustomer customer) async {
    final scope = _activeScope;
    if (scope == null) return;
    try {
      final values = await Future.wait<Object>([_devices, _orders]);
      if (!mounted || !_isActiveScope(scope)) return;
      final devices = (values[0] as List<CustomerDevice>)
          .where((device) => device.customerId == customer.id)
          .toList(growable: false);
      final orders = (values[1] as List<WorkOrder>)
          .where((order) => order.customerId == customer.id)
          .toList(growable: false);
      final devicesById = {
        for (final device in devices) device.id: device,
      };
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(customer.name),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('الهاتف: ${customer.phone ?? 'غير مسجل'}'),
                  Text('البريد: ${customer.email ?? 'غير مسجل'}'),
                  if ((customer.notes ?? '').trim().isNotEmpty)
                    Text('ملاحظات: ${customer.notes}'),
                  const SizedBox(height: 12),
                  Text('الأجهزة المسجلة (${devices.length})',
                      style: Theme.of(context).textTheme.titleSmall),
                  if (devices.isEmpty)
                    const Text('لا توجد أجهزة مرتبطة بهذا العميل.')
                  else
                    ...devices.map((device) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.devices_other),
                      title: Text('${device.brand} ${device.model}'),
                      subtitle: Text('${device.deviceType} • ${device.serialNumber ?? 'دون رقم تسلسلي'}'),
                      dense: true,
                    )),
                  const Divider(),
                  Text('أوامر الصيانة (${orders.length})',
                      style: Theme.of(context).textTheme.titleSmall),
                  if (orders.isEmpty)
                    const Text('لا توجد أوامر صيانة لهذا العميل.')
                  else
                    ...orders.map((order) {
                      final device = order.deviceId == null
                          ? null
                          : devicesById[order.deviceId];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.build_outlined),
                        title: Text(order.title),
                        subtitle: Text(
                          '${WorkOrderStatus.labelAr(order.status)}'
                          '${device == null ? '' : ' • ${device.brand} ${device.model}'}',
                        ),
                        trailing: IconButton(
                          tooltip: 'سجل القطع المصروفة',
                          icon: const Icon(Icons.inventory_2_outlined),
                          onPressed: () => _showWorkOrderParts(order),
                        ),
                        dense: true,
                      );
                    }),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) _showError('تعذر تحميل تفاصيل العميل.');
    }
  }

  Future<void> _showWorkOrderParts(WorkOrder order) async {
    final scope = _activeScope;
    if (scope == null) return;
    try {
      final values = await Future.wait<Object>([
        _inventory,
        CommerceRepository(
          Supabase.instance.client,
          scope: scope,
        ).listWorkOrderInventoryMovements(order.id),
      ]);
      if (!mounted || !_isActiveScope(scope)) return;
      final parts = {
        for (final part in values[0] as List<InventoryPart>) part.id: part.name,
      };
      final movements = values[1] as List<InventoryMovement>;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('القطع المصروفة — ${order.title}'),
          content: SizedBox(
            width: 520,
            child: movements.isEmpty
                ? const Text('لا توجد قطع مسجلة لهذا الأمر.')
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 420),
                    child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: movements.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final movement = movements[index];
                      final name = parts[movement.partId] ?? 'قطعة غير معروفة';
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.inventory_2_outlined),
                        title: Text(name),
                        subtitle: Text(
                          '${movement.movementType == 'out' ? 'صرف' : 'إضافة'}'
                          ' • الكمية: ${movement.quantity}'
                          '${(movement.note ?? '').trim().isEmpty ? '' : '\n${movement.note}'}',
                        ),
                        trailing: Text(
                          MaterialLocalizations.of(context).formatShortDate(
                            movement.createdAt.toLocal(),
                          ),
                        ),
                      );
                    },
                  ),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) _showError('تعذر تحميل سجل القطع المصروفة لهذا الأمر.');
    }
  }

  Future<void> _editCustomer(WorkshopCustomer customer) async {
    final name = TextEditingController(text: customer.name);
    final phone = TextEditingController(text: customer.phone ?? '');
    final email = TextEditingController(text: customer.email ?? '');
    final notes = TextEditingController(text: customer.notes ?? '');
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('تعديل بيانات العميل'),
          content: SingleChildScrollView(child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم العميل')),
              TextField(controller: phone, keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'رقم الهاتف')),
              TextField(controller: email, keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'البريد الإلكتروني')),
              TextField(controller: notes, maxLines: 2,
                decoration: const InputDecoration(labelText: 'ملاحظات')),
            ],
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(
              dialogContext, name.text.trim().isNotEmpty),
              child: const Text('حفظ التعديلات')),
          ],
        ),
      );
      if (saved == true) {
        await _repository.updateCustomer(
          customerId: customer.id, name: name.text,
          phone: phone.text, email: email.text, notes: notes.text);
        if (mounted) _refresh();
      }
    } catch (_) {
      if (mounted) _showError('تعذر تحديث بيانات العميل.');
    } finally {
      name.dispose(); phone.dispose(); email.dispose(); notes.dispose();
    }
  }

  Future<void> _editDevice(CustomerDevice device) async {
    final customers = await _repository.listCustomers();
    if (!mounted) return;
    if (customers.isEmpty) {
      _showError('لا يوجد عميل لربط الجهاز به.');
      return;
    }
    final type = TextEditingController(text: device.deviceType);
    final brand = TextEditingController(text: device.brand);
    final model = TextEditingController(text: device.model);
    final serial = TextEditingController(text: device.serialNumber ?? '');
    final notes = TextEditingController(text: device.notes ?? '');
    var customerId = customers.any((c) => c.id == device.customerId)
        ? device.customerId : customers.first.id;
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('تعديل بيانات الجهاز'),
            content: SingleChildScrollView(child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: customerId,
                  decoration: const InputDecoration(labelText: 'العميل'),
                  items: customers.map((c) => DropdownMenuItem(
                    value: c.id, child: Text(c.name))).toList(),
                  onChanged: (value) {
                    if (value != null) setDialogState(() => customerId = value);
                  },
                ),
                TextField(controller: type, decoration: const InputDecoration(labelText: 'نوع الجهاز')),
                TextField(controller: brand, decoration: const InputDecoration(labelText: 'الشركة')),
                TextField(controller: model, decoration: const InputDecoration(labelText: 'الطراز')),
                TextField(controller: serial, decoration: const InputDecoration(labelText: 'الرقم التسلسلي')),
                TextField(controller: notes, decoration: const InputDecoration(labelText: 'ملاحظات')),
              ],
            )),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء')),
              FilledButton(onPressed: () => Navigator.pop(
                dialogContext, type.text.trim().isNotEmpty &&
                brand.text.trim().isNotEmpty && model.text.trim().isNotEmpty),
                child: const Text('حفظ التعديلات')),
            ],
          ),
        ),
      );
      if (saved == true) {
        await _repository.updateDevice(
          deviceId: device.id, customerId: customerId,
          deviceType: type.text, brand: brand.text, model: model.text,
          serialNumber: serial.text, notes: notes.text);
        if (mounted) _refresh();
      }
    } catch (_) {
      if (mounted) _showError('تعذر تحديث بيانات الجهاز.');
    } finally {
      type.dispose(); brand.dispose(); model.dispose(); serial.dispose(); notes.dispose();
    }
  }

  Future<void> _deleteDevice(CustomerDevice device) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف الجهاز'),
        content: Text('هل تريد حذف ${device.brand} ${device.model} من سجل العميل؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.deleteDevice(device.id);
      if (mounted) _refresh();
    } catch (_) {
      if (mounted) _showError('تعذر حذف الجهاز.');
    }
  }

  Future<void> _addCustomer() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final email = TextEditingController();
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('إضافة عميل'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: name, autofocus: true,
                  decoration: const InputDecoration(labelText: 'اسم العميل')),
                TextField(controller: phone, keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'رقم الهاتف')),
                TextField(controller: email, keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'البريد الإلكتروني')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء')),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, name.text.trim().isNotEmpty),
              child: const Text('حفظ')),
          ],
        ),
      );
      if (saved == true) {
        await _repository.createCustomer(
          name: name.text, phone: phone.text, email: email.text);
        if (mounted) _refresh();
      }
    } catch (_) {
      _showError('تعذر حفظ العميل. تحقق من قاعدة البيانات.');
    } finally {
      name.dispose();
      phone.dispose();
      email.dispose();
    }
  }


  Future<void> _addDevice() async {
    final brand = TextEditingController();
    final model = TextEditingController();
    final type = TextEditingController(text: 'هاتف محمول');
    final serial = TextEditingController();
    final notes = TextEditingController();
    String? customerId;
    try {
      final customers = await _repository.listCustomers();
      if (!mounted) return;
      if (customers.isEmpty) {
        _showError('أضف عميلاً أولاً قبل تسجيل جهاز.');
        return;
      }
      customerId = customers.first.id;
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('تسجيل جهاز'),
            content: SingleChildScrollView(child: Column(
              mainAxisSize: MainAxisSize.min, children: [
                DropdownButtonFormField<String>(
                  initialValue: customerId,
                  decoration: const InputDecoration(labelText: 'العميل'),
                  items: customers.map((c) => DropdownMenuItem(
                    value: c.id, child: Text(c.name))).toList(),
                  onChanged: (v) => setDialogState(() => customerId = v)),
                TextField(controller: type, decoration: const InputDecoration(labelText: 'نوع الجهاز')),
                TextField(controller: brand, decoration: const InputDecoration(labelText: 'الشركة المصنعة')),
                TextField(controller: model, decoration: const InputDecoration(labelText: 'الطراز')),
                TextField(controller: serial, decoration: const InputDecoration(labelText: 'الرقم التسلسلي')),
                TextField(controller: notes, decoration: const InputDecoration(labelText: 'ملاحظات')),
              ])),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء')),
              FilledButton(onPressed: () => Navigator.pop(dialogContext,
                customerId != null && type.text.trim().isNotEmpty &&
                brand.text.trim().isNotEmpty && model.text.trim().isNotEmpty),
                child: const Text('حفظ')),
            ],
          ),
        ),
      );
      if (saved == true && customerId != null) {
        await _repository.createDevice(
          customerId: customerId!, deviceType: type.text, brand: brand.text,
          model: model.text, serialNumber: serial.text, notes: notes.text);
        _refresh();
      }
    } catch (_) {
      _showError('تعذر تسجيل الجهاز. تحقق من إعداد قاعدة البيانات.');
    } finally {
      brand.dispose(); model.dispose(); type.dispose(); serial.dispose(); notes.dispose();
    }
  }

  Future<void> _addWorkOrder() async {
    final title = TextEditingController();
    final description = TextEditingController();
    String? customerId;
    String? selectedDeviceId;
    try {
      final values = await Future.wait<Object>([
        _repository.listCustomers(),
        _repository.listDevices(),
      ]);
      if (!mounted) return;
      final customers = values[0] as List<WorkshopCustomer>;
      final devices = values[1] as List<CustomerDevice>;
      if (customers.isEmpty) {
        _showError('أضف عميلاً أولاً قبل إنشاء أمر صيانة.');
        return;
      }
      customerId = customers.first.id;
      final firstCustomerDevices =
          devices.where((device) => device.customerId == customerId).toList();
      selectedDeviceId =
          firstCustomerDevices.isEmpty ? null : firstCustomerDevices.first.id;
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) {
            final customerDevices = devices
                .where((device) => device.customerId == customerId)
                .toList(growable: false);
            return AlertDialog(
              title: const Text('أمر صيانة جديد'),
              content: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  DropdownButtonFormField<String>(
                    initialValue: customerId,
                    decoration: const InputDecoration(labelText: 'العميل'),
                    items: customers.map((c) => DropdownMenuItem(
                      value: c.id, child: Text(c.name))).toList(),
                    onChanged: (value) => setDialogState(() {
                      customerId = value;
                      final matchingDevices = devices
                          .where((device) => device.customerId == value);
                      selectedDeviceId = matchingDevices.isEmpty
                          ? null
                          : matchingDevices.first.id;
                    }),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    initialValue: selectedDeviceId,
                    decoration: const InputDecoration(
                      labelText: 'الجهاز المرتبط (اختياري)',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('دون ربط جهاز محدد'),
                      ),
                      ...customerDevices.map((device) => DropdownMenuItem<String?>(
                        value: device.id,
                        child: Text(
                          '${device.brand} ${device.model} • ${device.deviceType}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      )),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => selectedDeviceId = value),
                  ),
                  TextField(controller: title,
                    decoration: const InputDecoration(labelText: 'عنوان العطل أو الطلب')),
                  TextField(controller: description, maxLines: 3,
                    decoration: const InputDecoration(labelText: 'وصف إضافي')),
                ]),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('إلغاء')),
                FilledButton(
                  onPressed: () => Navigator.pop(
                    dialogContext, title.text.trim().isNotEmpty && customerId != null),
                  child: const Text('إنشاء')),
              ],
            );
          },
        ),
      );
      if (saved == true && customerId != null) {
        await _repository.createWorkOrder(
          customerId: customerId!,
          deviceId: selectedDeviceId,
          title: title.text,
          description: description.text,
        );
        _refresh();
      }
    } catch (_) {
      _showError('تعذر إنشاء أمر الصيانة. تحقق من إعداد قاعدة البيانات.');
    } finally {
      title.dispose();
      description.dispose();
    }
  }

  Future<void> _changeOrderStatus(WorkOrder order, String status) async {
    try {
      await _repository.updateWorkOrderStatus(
        workOrderId: order.id, status: status);
      _refresh();
    } catch (_) {
      _showError('تعذر تحديث حالة أمر الصيانة.');
    }
  }


  Future<void> _showOrderHistory(WorkOrder order) async {
    try {
      final values = await Future.wait<Object>([
        _repository.listWorkOrderStatusHistory(order.id),
        _repository.listWorkOrderInventoryMovements(order.id),
        _inventory,
      ]);
      if (!mounted) return;
      final events = values[0] as List<WorkOrderStatusEvent>;
      final movements = values[1] as List<InventoryMovement>;
      final partNames = {
        for (final part in values[2] as List<InventoryPart>) part.id: part.name,
      };
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (sheetContext) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * 0.72,
            child: events.isEmpty && movements.isEmpty
                ? const Center(child: Text('لا يوجد سجل تغييرات أو قطع مصروفة لهذا الأمر بعد.'))
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text('سجل حالات الصيانة',
                          style: Theme.of(sheetContext).textTheme.titleMedium),
                      if (events.isEmpty)
                        const ListTile(
                          dense: true,
                          title: Text('لا توجد تغييرات مسجلة.'),
                        )
                      else
                        ...events.map((event) {
                          final date = event.changedAt.toLocal();
                          final timestamp =
                              '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')} '
                              '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
                          return ListTile(
                            leading: const Icon(Icons.history),
                            title: Text(
                              'من ${WorkOrderStatus.labelAr(event.oldStatus)} إلى ${WorkOrderStatus.labelAr(event.newStatus)}',
                            ),
                            subtitle: Text(timestamp),
                          );
                        }),
                      const Divider(),
                      Text('قطع الغيار المصروفة (${movements.length})',
                          style: Theme.of(sheetContext).textTheme.titleMedium),
                      if (movements.isEmpty)
                        const ListTile(
                          dense: true,
                          title: Text('لم تُصرف قطع غيار لهذا الأمر.'),
                        )
                      else
                        ...movements.map((movement) {
                          final date = movement.createdAt.toLocal();
                          final timestamp =
                              '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')} '
                              '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
                          return ListTile(
                            leading: const Icon(Icons.build_circle_outlined),
                            title: Text(
                              '${movement.movementType == 'out' ? 'صرف' : 'إضافة'}: '
                              '${partNames[movement.partId] ?? 'قطعة غير معروفة'} '
                              '• الكمية: ${movement.quantity}',
                            ),
                            subtitle: Text([
                              timestamp,
                              if ((movement.note ?? '').trim().isNotEmpty)
                                movement.note!.trim(),
                            ].join(' • ')),
                          );
                        }),
                    ],
                  ),
          ),
        ),
      );
    } catch (_) {
      _showError('تعذر تحميل سجل أمر الصيانة. تحقق من الاتصال ثم أعد المحاولة.');
    }
  }

  Future<void> _showInventoryHistory(InventoryPart part) async {
    try {
      final movements = await _repository.listInventoryMovements(part.id);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (sheetContext) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * 0.65,
            child: movements.isEmpty
                ? const Center(child: Text('لا توجد حركات مسجلة لهذا الصنف.'))
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: movements.length,
                    separatorBuilder: (_, __) => const Divider(),
                    itemBuilder: (context, index) {
                      final movement = movements[index];
                      final date = movement.createdAt.toLocal();
                      final timestamp =
                          '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')} '
                          '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
                      final isIncoming = movement.movementType == 'in';
                      return ListTile(
                        leading: Icon(
                          isIncoming ? Icons.south_west : Icons.north_east,
                          color: isIncoming
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.error,
                        ),
                        title: Text('${isIncoming ? 'إدخال' : 'صرف'} • ${movement.quantity}'),
                        subtitle: Text([
                          timestamp,
                          if (movement.workOrderId != null)
                            'أمر الصيانة: ${movement.workOrderId}',
                          if ((movement.note ?? '').isNotEmpty) movement.note!,
                        ].join(' • ')),
                      );
                    },
                  ),
          ),
        ),
      );
    } catch (_) {
      _showError('تعذر تحميل سجل المخزون. تحقق من الاتصال ثم أعد المحاولة.');
    }
  }

  Future<void> _issuePartToOrder(WorkOrder order) async {
    if (WorkOrderStatus.isTerminal(order.status)) {
      _showError('لا يمكن صرف قطع لأمر صيانة مغلق.');
      return;
    }
    final quantity = TextEditingController(text: '1');
    final note = TextEditingController();
    try {
      final parts = await _repository.listInventory();
      if (!mounted) return;
      if (parts.isEmpty) {
        _showError('أضف أصنافاً إلى المخزون أولاً.');
        return;
      }
      var partId = parts.first.id;
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text('صرف قطعة لأمر: ${order.title}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: partId,
                    decoration: const InputDecoration(labelText: 'قطعة الغيار'),
                    items: parts.map((part) => DropdownMenuItem(
                      value: part.id,
                      child: Text('${part.name} • الرصيد ${part.quantity}'),
                    )).toList(growable: false),
                    onChanged: (value) {
                      if (value != null) setDialogState(() => partId = value);
                    },
                  ),
                  TextField(
                    controller: quantity,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'الكمية'),
                  ),
                  TextField(
                    controller: note,
                    maxLength: 500,
                    decoration: const InputDecoration(labelText: 'ملاحظة فنية (اختيارية)'),
                  ),
                  const Text(
                    'سيتم خصم الكمية وتسجيل الحركة وربطها بأمر الصيانة في عملية خادمية واحدة.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(
                  dialogContext,
                  int.tryParse(quantity.text) != null &&
                      int.parse(quantity.text) > 0,
                ),
                child: const Text('تأكيد الصرف'),
              ),
            ],
          ),
        ),
      );
      if (saved == true) {
        await _repository.issuePartToWorkOrder(
          workOrderId: order.id,
          partId: partId,
          quantity: int.parse(quantity.text),
          note: note.text,
        );
        if (mounted) {
          _refresh();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم صرف القطعة وربطها بأمر الصيانة.')),
          );
        }
      }
    } catch (error) {
      if (mounted) _showError('تعذر صرف القطعة: قد لا يكفي المخزون أو لم تُطبق قاعدة البيانات.');
    } finally {
      quantity.dispose();
      note.dispose();
    }
  }

  Future<void> _recordStockMovement(InventoryPart part) async {
    final quantity = TextEditingController(text: '1');
    final note = TextEditingController();
    var movementType = 'in';
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text('حركة مخزون: ${part.name}'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                initialValue: movementType,
                decoration: const InputDecoration(labelText: 'نوع الحركة'),
                items: const [
                  DropdownMenuItem(value: 'in', child: Text('إدخال للمخزون')),
                  DropdownMenuItem(value: 'out', child: Text('صرف من المخزون')),
                ],
                onChanged: (value) {
                  if (value != null) setDialogState(() => movementType = value);
                },
              ),
              TextField(controller: quantity, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'الكمية')),
              TextField(controller: note, maxLength: 500,
                decoration: const InputDecoration(labelText: 'ملاحظة')),
            ]),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء')),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext,
                  int.tryParse(quantity.text) != null &&
                  int.parse(quantity.text) > 0),
                child: const Text('تسجيل الحركة')),
            ],
          ),
        ),
      );
      if (saved == true) {
        await _repository.recordInventoryMovement(
          partId: part.id,
          movementType: movementType,
          quantity: int.parse(quantity.text),
          note: note.text,
        );
        if (mounted) _refresh();
      }
    } catch (_) {
      _showError('تعذر تسجيل الحركة. قد يكون الرصيد غير كافٍ أو لم يتم تطبيق مخطط قاعدة البيانات.');
    } finally {
      quantity.dispose();
      note.dispose();
    }
  }

  Future<void> _addPart() async {
    final name = TextEditingController();
    final sku = TextEditingController();
    final quantity = TextEditingController(text: '0');
    final reorder = TextEditingController(text: '0');
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('إضافة صنف مخزون'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم الصنف')),
              TextField(controller: sku, decoration: const InputDecoration(labelText: 'رمز الصنف')),
              TextField(controller: quantity, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'الرصيد الافتتاحي')),
              TextField(controller: reorder, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'حد إعادة الطلب')),
            ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext,
              name.text.trim().isNotEmpty &&
              int.tryParse(quantity.text) != null &&
              int.tryParse(reorder.text) != null &&
              int.parse(quantity.text) >= 0 && int.parse(reorder.text) >= 0),
              child: const Text('حفظ')),
          ],
        ),
      );
      if (saved == true) {
        await _repository.createInventoryPart(
          name: name.text,
          sku: sku.text,
          quantity: int.parse(quantity.text),
          reorderLevel: int.parse(reorder.text),
        );
        if (mounted) _refresh();
      }
    } catch (_) {
      _showError('تعذر إضافة الصنف. تحقق من إعداد قاعدة البيانات.');
    } finally {
      name.dispose();
      sku.dispose();
      quantity.dispose();
      reorder.dispose();
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)));
  }

  Future<void> _openSpecialties() async {
    final scope = _activeScope;
    if (scope == null) {
      _showError('اختر مؤسسة وفرعاً صالحين أولاً.');
      return;
    }
    final selectedIds = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute<List<String>>(
        builder: (_) => SpecialtyCatalogPage(
          initialSelectedIds: _selectedSpecialtyIds.toList(),
        ),
      ),
    );
    if (!mounted || selectedIds == null) return;
    try {
      final savedIds = await OrganizationRepository(
        Supabase.instance.client,
      ).saveMySpecialtyPreferences(
        organizationId: scope.organizationId,
        specialtyIds: selectedIds,
      );
      if (!mounted || _activeScope?.organizationId != scope.organizationId) {
        return;
      }
      setState(() {
        _selectedSpecialtyIds
          ..clear()
          ..addAll(savedIds);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم حفظ ${savedIds.length} تخصص في حسابك لهذه المؤسسة. الاشتراكات المدفوعة تُدار بشكل مستقل.')),
      );
    } catch (_) {
      _showError('تعذر حفظ التخصصات. تحقق من صلاحيات المؤسسة والاتصال ثم أعد المحاولة.');
    }
  }

  Future<void> _signOut() async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {
      if (mounted) {
        _showError('تعذر تسجيل الخروج. تحقق من الاتصال ثم حاول مجدداً.');
      }
    }
  }

  Widget _asyncList<T>({
    required Future<List<T>> future,
    required String emptyText,
    required bool Function(T item, String query) matches,
    required Widget Function(T item) itemBuilder,
    bool Function(T item)? additionalFilter,
  }) {
    return FutureBuilder<List<T>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_outlined, size: 36),
            const SizedBox(height: 8),
            const Text('تعذر تحميل البيانات. تحقق من قاعدة البيانات وRLS.'),
            TextButton(onPressed: _refresh, child: const Text('إعادة المحاولة')),
          ]));
        }
        final items = snapshot.data ?? [];
        if (items.isEmpty) return Center(child: Text(emptyText));
        final query = _searchQuery.trim().toLowerCase();
        final filtered = items.where((item) =>
            (query.isEmpty || matches(item, query)) &&
            (additionalFilter == null || additionalFilter(item))).toList();
        if (filtered.isEmpty) {
          return const Center(child: Text('لا توجد نتائج مطابقة للبحث.'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: filtered.length,
          itemBuilder: (context, index) => itemBuilder(filtered[index]),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final actions = <VoidCallback>[_addCustomer, _addDevice, _addWorkOrder, _addPart];
    final labels = ['عميل جديد', 'جهاز جديد', 'أمر صيانة', 'صنف جديد'];
    final icons = [Icons.person_add_alt_1, Icons.devices_other, Icons.add_task, Icons.inventory_2_outlined];
    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة الورشة'),
        actions: [
          IconButton(
            tooltip: 'المؤسسات والفروع',
            onPressed: _openOrganizationManagement,
            icon: const Icon(Icons.business_outlined),
          ),
          IconButton(
            tooltip: 'المشتريات والمحاسبة',
            onPressed: _activeScope == null
                ? null
                : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CommerceManagementPage(
                          scope: _activeScope,
                        ),
                      ),
                    ),
            icon: const Icon(Icons.account_balance_wallet_outlined),
          ),
          IconButton(
            tooltip: 'التخصصات الفنية (${_selectedSpecialtyIds.length} محدد)',
            onPressed: _openSpecialties,
            icon: const Icon(Icons.category_outlined),
          ),
          IconButton(
            tooltip: 'صلاحيات التخصصات',
            onPressed: _activeScope == null
                ? null
                : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SpecialtyAccessPage(
                          organizationId: _activeScope!.organizationId,
                          specialtyIds: _selectedSpecialtyIds.toList(),
                        ),
                      ),
                    ),
            icon: const Icon(Icons.security_outlined),
          ),
          IconButton(
            tooltip: 'اشتراكات التخصصات',
            onPressed: _activeScope == null
                ? null
                : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SpecialtySubscriptionsPage(
                          organizationId: _activeScope!.organizationId,
                        ),
                      ),
                    ),
            icon: const Icon(Icons.workspace_premium_outlined),
          ),
          IconButton(tooltip: 'تسجيل الخروج',
            onPressed: _signOut, icon: const Icon(Icons.logout)),
        ],
        bottom: TabBar(controller: _tabs, tabs: const [
          Tab(icon: Icon(Icons.people_outline), text: 'العملاء'),
          Tab(icon: Icon(Icons.devices_other), text: 'الأجهزة'),
          Tab(icon: Icon(Icons.build_circle_outlined), text: 'الصيانة'),
          Tab(icon: Icon(Icons.inventory_2_outlined), text: 'المخزون'),
        ]),
      ),
      floatingActionButton: AnimatedBuilder(
        animation: _tabs,
        builder: (context, _) => FloatingActionButton.extended(
          onPressed: _activeScope == null ? null : actions[_tabs.index],
          icon: Icon(icons[_tabs.index]),
          label: Text(labels[_tabs.index])),
      ),
      body: Column(children: [
        _operationalScopeSelector(),
        if (_activeScope != null)
          const Card(
            margin: EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('إجراءات الورشة ضمن الفرع المحدد'),
              subtitle: Text(
                'العملاء والأجهزة وأوامر الصيانة والمخزون وحركات القطع تعمل ضمن المؤسسة والفرع النشطين. '
                'تتحقق وظائف الخلفية من عضوية المستخدم وإسناد الفرع قبل تنفيذ العمليات.',
              ),
            ),
          ),
        _dashboardSummary(),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            onChanged: (value) => setState(() => _searchQuery = value),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'ابحث في القائمة الحالية...',
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'مسح البحث',
                      onPressed: () => setState(() => _searchQuery = ''),
                      icon: const Icon(Icons.clear),
                    ),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        AnimatedBuilder(
          animation: _tabs,
          builder: (context, _) => _tabs.index == 2
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: DropdownButtonFormField<String>(
                    initialValue: _orderStatusFilter,
                    decoration: const InputDecoration(
                      labelText: 'تصفية أوامر الصيانة حسب الحالة',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(value: 'all', child: Text('كل الحالات')),
                      ...[
                        WorkOrderStatus.received,
                        WorkOrderStatus.diagnosing,
                        WorkOrderStatus.awaitingApproval,
                        WorkOrderStatus.awaitingPart,
                        WorkOrderStatus.inProgress,
                        WorkOrderStatus.ready,
                        WorkOrderStatus.delivered,
                        WorkOrderStatus.cancelled,
                      ].map((status) => DropdownMenuItem(
                            value: status,
                            child: Text(WorkOrderStatus.labelAr(status)),
                          )),
                    ],
                    onChanged: (value) => setState(() =>
                        _orderStatusFilter = value ?? 'all'),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        Expanded(child: TabBarView(controller: _tabs, children: [
        _asyncList<WorkshopCustomer>(
          future: _customers, emptyText: 'لا يوجد عملاء بعد.',
          matches: (c, q) => [c.name, c.phone ?? '', c.email ?? '']
              .any((value) => value.toLowerCase().contains(q)),
          itemBuilder: (c) => Card(child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person_outline)),
            title: Text(c.name),
            subtitle: Text(c.phone ?? c.email ?? 'لا توجد بيانات اتصال'),
            onTap: () => _showCustomerDetails(c),
            trailing: PopupMenuButton<String>(
              tooltip: 'إجراءات العميل',
              onSelected: (action) {
                if (action == 'edit') _editCustomer(c);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('تعديل البيانات')),
              ],
            )))),

        _asyncList<CustomerDevice>(
          future: _devices, emptyText: 'لا توجد أجهزة مسجلة بعد.',
          matches: (d, q) => [d.deviceType, d.brand, d.model,
            d.serialNumber ?? ''].any((value) => value.toLowerCase().contains(q)),
          itemBuilder: (d) => Card(child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.devices_other)),
            title: Text('${d.brand} ${d.model}'),
            subtitle: Text('${d.deviceType} • ${d.serialNumber ?? 'دون رقم تسلسلي'}'),
            trailing: PopupMenuButton<String>(
              tooltip: 'إجراءات الجهاز',
              onSelected: (action) {
                if (action == 'edit') _editDevice(d);
                if (action == 'delete') _deleteDevice(d);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('تعديل الجهاز')),
                PopupMenuItem(value: 'delete', child: Text('حذف الجهاز')),
              ],
            )))),
        _asyncList<WorkOrder>(
          future: _orders, emptyText: 'لا توجد أوامر صيانة بعد.',
          matches: (o, q) => [o.title, o.description ?? '',
            WorkOrderStatus.labelAr(o.status)]
              .any((value) => value.toLowerCase().contains(q)),
          additionalFilter: (o) =>
              WorkOrderStatus.matchesFilter(o, _orderStatusFilter),
          itemBuilder: (o) => Card(child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.build_outlined)),
            title: Text(o.title),
            subtitle: Text('الحالة: ${WorkOrderStatus.labelAr(o.status)}'),
            onTap: () => _showOrderHistory(o),
            trailing: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 2,
              children: [
                if (!WorkOrderStatus.isTerminal(o.status))
                  IconButton(
                    tooltip: 'صرف قطعة غيار',
                    onPressed: () => _issuePartToOrder(o),
                    icon: const Icon(Icons.add_shopping_cart_outlined),
                  ),
                DropdownButton<String>(
                  value: o.status,
                  underline: const SizedBox.shrink(),
                  items: WorkOrderStatus.choicesFrom(o.status)
                      .map((status) => DropdownMenuItem(
                            value: status,
                            child: Text(WorkOrderStatus.labelAr(status)),
                          ))
                      .toList(),
                  onChanged: (value) {
                    if (value != null && value != o.status) {
                      _changeOrderStatus(o, value);
                    }
                  },
                ),
              ],
            )))),
        _asyncList<InventoryPart>(
          future: _inventory, emptyText: 'لا توجد أصناف مخزون بعد.',
          matches: (p, q) => [p.name, p.sku ?? '']
              .any((value) => value.toLowerCase().contains(q)),
          itemBuilder: (p) => Card(child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.inventory_2_outlined)),
            title: Text(p.name),
            onTap: () => _recordStockMovement(p),
            subtitle: Text(
              'الرصيد: ${p.quantity} • حد إعادة الطلب: ${p.reorderLevel}'
              '${p.isOutOfStock ? ' • نفد المخزون' : p.isLowStock ? ' • مخزون منخفض' : ''}',
            ),
            trailing: Wrap(
              spacing: 0,
              children: [
                IconButton(
                  tooltip: 'سجل حركات المخزون',
                  onPressed: () => _showInventoryHistory(p),
                  icon: const Icon(Icons.history),
                ),
                if (p.isLowStock)
                  Icon(
                    p.isOutOfStock
                        ? Icons.remove_shopping_cart_outlined
                        : Icons.warning_amber_rounded,
                    color: Theme.of(context).colorScheme.error,
                  ),
              ],
            )))),
      ])),
      ]),
    );
  }
}
