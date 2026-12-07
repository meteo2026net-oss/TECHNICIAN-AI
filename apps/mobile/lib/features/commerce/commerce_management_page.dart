import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'commerce_models.dart';
import 'minor_currency_format.dart';
import 'commerce_input_validator.dart';
import 'commerce_repository.dart';
import 'invoice_settlement.dart';
import '../workshop/workshop_models.dart';
import '../workshop/workshop_repository.dart';
import '../organizations/organization_scope.dart';

/// Supplier, invoice collection, and expense workspace.
///
/// Financial values are shown in generic currency units because the workshop
/// currency is not yet configured per organization.
class CommerceManagementPage extends StatefulWidget {
  const CommerceManagementPage({super.key, this.scope});

  final OrganizationOperationalScope? scope;

  @override
  State<CommerceManagementPage> createState() => _CommerceManagementPageState();
}

class _CommerceManagementPageState extends State<CommerceManagementPage> {
  late final CommerceRepository _repository;
  late Future<List<PurchaseOrder>> _purchaseOrders;
  late Future<List<WorkshopSupplier>> _suppliers;
  late Future<List<WorkshopInvoice>> _invoices;
  late Future<List<WorkshopExpense>> _expenses;
  late Future<List<InventoryPart>> _inventory;
  late Future<WorkshopFinancialReport> _financialSummary;

  @override
  void initState() {
    super.initState();
    _repository = CommerceRepository(Supabase.instance.client, scope: widget.scope);
    _reload();
  }

  void _reload() {
    _purchaseOrders = _repository.listPurchaseOrders();
    _suppliers = _repository.listSuppliers();
    _invoices = _repository.listInvoices();
    _expenses = _repository.listExpenses();
    _inventory = _repository.listInventoryParts();
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month);
    final nextMonth = DateTime(now.year, now.month + 1);
    _financialSummary = _repository.getFinancialSummary(
      fromInclusive: monthStart,
      toExclusive: nextMonth,
    );
  }

  void _refresh() => setState(_reload);

  String _invoiceStatus(String status) => switch (status) {
        'draft' => 'مسودة',
        'issued' => 'مستحقة',
        'partially_paid' => 'مدفوعة جزئياً',
        'paid' => 'مدفوعة',
        'overdue' => 'متأخرة',
        'void' => 'ملغاة',
        _ => status,
      };

  String _money(int minor) => MinorCurrencyFormat.format(minor);
  Widget _financialSummaryCard() => FutureBuilder<WorkshopFinancialReport>(
        future: _financialSummary,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: LinearProgressIndicator(),
              ),
            );
          }
          if (snapshot.hasError) {
            return Card(
              child: ListTile(
                leading: const Icon(Icons.analytics_outlined),
                title: const Text('ملخص الحسابات غير متاح'),
                subtitle: const Text(
                  'تعذر تحميل التقرير. تحقق من الاتصال ونشر إجراء التقرير الخادمي في Supabase ثم أعد المحاولة.',
                ),
                trailing: IconButton(
                  tooltip: 'إعادة تحميل الملخص المالي',
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh),
                ),
              ),
            );
          }
          final summary = snapshot.data!;
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'الملخص المالي — الشهر الحالي',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  _financialValue('إجمالي الفواتير الصادرة', summary.invoicedMinor),
                  _financialValue('المبالغ المحصلة خلال الشهر', summary.receivedMinor),
                  _financialValue('رصيد الفواتير المستحق', summary.outstandingMinor),
                  _financialValue('المصروفات خلال الشهر', summary.expensesMinor),
                  const Divider(),
                  _financialValue('صافي التدفق النقدي', summary.netCashMinor,
                      emphasize: true),
                  const SizedBox(height: 6),
                  Text(
                    'الفترة: ${summary.from.toLocal().toString().split(' ').first} إلى ${summary.to.toLocal().subtract(const Duration(days: 1)).toString().split(' ').first}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _financialValue(String label, int amount, {bool emphasize = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: emphasize
                    ? const TextStyle(fontWeight: FontWeight.bold)
                    : null,
              ),
            ),
            Text(
              _money(amount),
              style: emphasize
                  ? const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)
                  : null,
            ),
          ],
        ),
      );



  Future<void> _recordStockMovement(
    InventoryPart part, {
    required String movementType,
  }) async {
    final quantity = TextEditingController();
    final note = TextEditingController();
    final isStockIn = movementType == 'in';
    try {
      final values = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(isStockIn ? 'إضافة كمية للمخزون' : 'صرف كمية من المخزون'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('الصنف: ${part.name} • الرصيد الحالي: ${part.quantity}'),
                TextField(
                  controller: quantity,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'الكمية *'),
                ),
                TextField(
                  controller: note,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'ملاحظة أو سبب الحركة'),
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
              onPressed: () => Navigator.pop(dialogContext, {
                'quantity': quantity.text,
                'note': note.text,
              }),
              child: const Text('تأكيد الحركة'),
            ),
          ],
        ),
      );
      if (values == null) return;
      final amount = int.tryParse(values['quantity']?.trim() ?? '');
      if (amount == null || amount <= 0) {
        throw const FormatException('أدخل كمية صحيحة أكبر من صفر.');
      }
      if (!isStockIn && amount > part.quantity) {
        throw const FormatException('الكمية المصروفة أكبر من الرصيد المتوفر.');
      }
      await _repository.recordInventoryMovement(
        partId: part.id,
        movementType: movementType,
        quantity: amount,
        note: values['note'],
      );
      if (mounted) {
        _refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isStockIn
                ? 'تمت إضافة الكمية إلى المخزون.'
                : 'تم تسجيل صرف الكمية من المخزون.'),
          ),
        );
      }
    } catch (error) {
      _showError(error);
    } finally {
      quantity.dispose();
      note.dispose();
    }
  }

  Future<void> _addSupplier() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final email = TextEditingController();
    final tax = TextEditingController();
    final notes = TextEditingController();
    try {
      final values = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('إضافة مورد'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: name, autofocus: true,
                    decoration: const InputDecoration(labelText: 'اسم المورد *')),
                  TextField(controller: phone,
                    decoration: const InputDecoration(labelText: 'الهاتف')),
                  TextField(controller: email, keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'البريد الإلكتروني')),
                  TextField(controller: tax,
                    decoration: const InputDecoration(labelText: 'الرقم الضريبي')),
                  TextField(controller: notes, maxLines: 2,
                    decoration: const InputDecoration(labelText: 'ملاحظات')),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, {
              'name': name.text, 'phone': phone.text, 'email': email.text,
              'tax': tax.text, 'notes': notes.text,
            }), child: const Text('حفظ')),
          ],
        ),
      );
      if (values == null) return;
      await _repository.createSupplier(
        name: values['name'] ?? '',
        phone: values['phone'],
        email: values['email'],
        taxNumber: values['tax'],
        notes: values['notes'],
      );
      if (mounted) {
        _refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت إضافة المورد.')));
      }
    } catch (error) {
      _showError(error);
    } finally {
      name.dispose(); phone.dispose(); email.dispose(); tax.dispose(); notes.dispose();
    }
  }

  Future<void> _addPurchaseOrder() async {
    try {
      final suppliers = await _repository.listSuppliers();
      final inventory = await _repository.listInventoryParts();
      if (!mounted) return;
      if (suppliers.isEmpty || inventory.isEmpty) {
        _showError(StateError(
          suppliers.isEmpty
              ? 'أضف مورداً أولاً قبل إنشاء طلب شراء.'
              : 'أضف صنفاً إلى المخزون أولاً قبل إنشاء طلب شراء.',
        ));
        return;
      }
      String? supplierId = suppliers.first.id;
      final reference = TextEditingController();
      final notes = TextEditingController();
      final lineEntries = <Map<String, dynamic>>[];
      void addLine() => lineEntries.add({
        'partId': inventory.first.id,
        'quantity': TextEditingController(text: '1'),
        'unitCost': TextEditingController(text: '0.00'),
      });
      addLine();
      try {
        final values = await showDialog<Map<String, dynamic>>(
          context: context,
          builder: (dialogContext) => StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
              title: const Text('إنشاء طلب شراء'),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: supplierId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'المورد *'),
                        items: suppliers.map((supplier) => DropdownMenuItem(
                          value: supplier.id, child: Text(supplier.name),
                        )).toList(growable: false),
                        onChanged: (value) => setDialogState(() => supplierId = value),
                      ),
                      const SizedBox(height: 12),
                      ...lineEntries.asMap().entries.map((entry) {
                        final index = entry.key;
                        final line = entry.value;
                        return Card(
                          key: ValueKey(line),
                          margin: const EdgeInsets.only(top: 8),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(child: Text('بند ${index + 1}')),
                                    if (lineEntries.length > 1)
                                      IconButton(
                                        tooltip: 'حذف البند',
                                        onPressed: () => setDialogState(() {
                                          final removed = lineEntries.removeAt(index);
                                          (removed['quantity'] as TextEditingController).dispose();
                                          (removed['unitCost'] as TextEditingController).dispose();
                                        }),
                                        icon: const Icon(Icons.delete_outline),
                                      ),
                                  ],
                                ),
                                DropdownButtonFormField<String>(
                                  initialValue: line['partId'] as String?,
                                  isExpanded: true,
                                  decoration: const InputDecoration(labelText: 'الصنف *'),
                                  items: inventory.map((part) => DropdownMenuItem(
                                    value: part.id,
                                    child: Text('${part.name} • المتوفر: ${part.quantity}'),
                                  )).toList(growable: false),
                                  onChanged: (value) => setDialogState(
                                    () => line['partId'] = value,
                                  ),
                                ),
                                TextField(
                                  controller: line['quantity'] as TextEditingController,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(labelText: 'الكمية المطلوبة *'),
                                ),
                                TextField(
                                  controller: line['unitCost'] as TextEditingController,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(labelText: 'تكلفة الوحدة *'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: () => setDialogState(addLine),
                          icon: const Icon(Icons.add),
                          label: const Text('إضافة بند آخر'),
                        ),
                      ),
                      TextField(
                        controller: reference,
                        decoration: const InputDecoration(labelText: 'مرجع الطلب'),
                      ),
                      TextField(
                        controller: notes,
                        maxLines: 2,
                        decoration: const InputDecoration(labelText: 'ملاحظات'),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'سيُنشأ الطلب كمسودة. لا يؤثر في رصيد المخزون حتى تسجيل الاستلام.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, {
                    'supplierId': supplierId ?? '',
                    'reference': reference.text,
                    'notes': notes.text,
                    'lines': lineEntries.map((line) => {
                      'partId': line['partId'] as String? ?? '',
                      'quantity': (line['quantity'] as TextEditingController).text,
                      'unitCost': (line['unitCost'] as TextEditingController).text,
                    }).toList(growable: false),
                  }),
                  child: const Text('إنشاء المسودة'),
                ),
              ],
            ),
          ),
        );
        if (values == null) return;
        final requestedLines = <PurchaseOrderLine>[];
        final selectedPartIds = <String>{};
        for (final rawLine in values['lines'] as List<Map<String, String>>) {
          final selectedPartId = rawLine['partId']!;
          if (!selectedPartIds.add(selectedPartId)) {
            throw const FormatException('اختر صنفاً مختلفاً لكل بند؛ لا تكرر الصنف في الطلب نفسه.');
          }
          final selectedPart = inventory.firstWhere((part) => part.id == selectedPartId);
          final requestedQuantity = int.tryParse(rawLine['quantity']!.trim());
          if (requestedQuantity == null || requestedQuantity <= 0) {
            throw const FormatException('أدخل كمية صحيحة أكبر من صفر لكل بند.');
          }
          requestedLines.add(PurchaseOrderLine(
            partId: selectedPart.id,
            description: selectedPart.name,
            quantity: requestedQuantity,
            unitCostMinor: _parseMinor(rawLine['unitCost']!),
          ));
        }
        await _repository.createPurchaseOrder(
          supplierId: values['supplierId'] as String,
          reference: values['reference'] as String,
          notes: values['notes'] as String,
          lines: requestedLines,
        );
        if (mounted) {
          _refresh();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('تم إنشاء طلب الشراء (${requestedLines.length} بند).')),
          );
        }
      } finally {
        reference.dispose();
        notes.dispose();
        for (final line in lineEntries) {
          (line['quantity'] as TextEditingController).dispose();
          (line['unitCost'] as TextEditingController).dispose();
        }
      }
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _addInvoice() async {
    final subtotal = TextEditingController();
    final tax = TextEditingController(text: '0.00');
    final dueDate = TextEditingController();
    try {
      final workshopRepository = WorkshopRepository(
        Supabase.instance.client,
      );
      final results = await Future.wait([
        workshopRepository.listCustomers(),
        workshopRepository.listWorkOrders(),
      ]);
      final customers = results[0] as List<WorkshopCustomer>;
      final workOrders = results[1] as List<WorkOrder>;
      if (!mounted) return;
      if (customers.isEmpty) {
        _showError(StateError('أضف عميلاً أولاً قبل إصدار فاتورة.'));
        return;
      }
      String? customerId = customers.first.id;
      String? workOrderId;
      final values = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('إصدار فاتورة عميل'),
            content: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: customerId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'العميل *'),
                    items: customers.map((customer) => DropdownMenuItem(
                      value: customer.id,
                      child: Text(customer.name),
                    )).toList(growable: false),
                    onChanged: (value) => setDialogState(() {
                      customerId = value;
                      if (!workOrders.any((order) =>
                          order.id == workOrderId &&
                          order.customerId == value)) {
                        workOrderId = null;
                      }
                    }),
                  ),
                  DropdownButtonFormField<String?>(
                    initialValue: workOrderId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'أمر الصيانة (اختياري)',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('بدون ربط بأمر صيانة'),
                      ),
                      ...workOrders.where((order) =>
                        order.customerId == customerId
                      ).map((order) => DropdownMenuItem<String?>(
                        value: order.id,
                        child: Text(
                          '${order.title} — ${WorkOrderStatus.labelAr(order.status)}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      )),
                    ],
                    onChanged: (value) =>
                      setDialogState(() => workOrderId = value),
                  ),
                  TextField(
                    controller: subtotal,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'المجموع قبل الضريبة *'),
                  ),
                  TextField(
                    controller: tax,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'الضريبة'),
                  ),
                  TextField(
                    controller: dueDate,
                    decoration: const InputDecoration(
                      labelText: 'تاريخ الاستحقاق (اختياري: YYYY-MM-DD)',
                      hintText: '2026-12-31',
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'ستصدر الفاتورة بحالة مستحقة للدفع. تُسجل الدفعات لاحقاً وتُحتسب أرصدتها على الخادم.',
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
                onPressed: () => Navigator.pop(dialogContext, {
                  'customerId': customerId ?? '',
                  'workOrderId': workOrderId ?? '',
                  'subtotal': subtotal.text,
                  'tax': tax.text,
                  'dueAt': dueDate.text.trim(),
                }),
                child: const Text('إصدار الفاتورة'),
              ),
            ],
          ),
        ),
      );
      if (values == null) return;
      final subtotalMinor = _parseMinor(values['subtotal']!);
      final taxMinor = _parseMinor(values['tax']!);
      if (subtotalMinor <= 0) {
        throw const FormatException('يجب أن يكون مجموع الفاتورة أكبر من صفر.');
      }
      await _repository.createInvoice(
        customerId: values['customerId']!,
        workOrderId: values['workOrderId']!.isEmpty
            ? null
            : values['workOrderId'],
        subtotalMinor: subtotalMinor,
        taxMinor: taxMinor,
        dueAt: values['dueAt']!.isEmpty
            ? null
            : CommerceInputValidator.parseDateOnly(values['dueAt']!),
      );
      if (mounted) {
        _refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إصدار الفاتورة بنجاح.')),
        );
      }
    } catch (error) {
      _showError(error);
    } finally {
      subtotal.dispose();
      tax.dispose();
      dueDate.dispose();
    }
  }

  Future<void> _addExpense() async {
    final category = TextEditingController();
    final description = TextEditingController();
    final amount = TextEditingController();
    final reference = TextEditingController();
    try {
      final values = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('تسجيل مصروف'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: category,
                  decoration: const InputDecoration(labelText: 'التصنيف *')),
                TextField(controller: description, maxLines: 2,
                  decoration: const InputDecoration(labelText: 'الوصف *')),
                TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'المبلغ *', helperText: 'مثال: 125.50')),
                TextField(controller: reference,
                  decoration: const InputDecoration(labelText: 'المرجع')),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, {
              'category': category.text, 'description': description.text,
              'amount': amount.text, 'reference': reference.text,
            }), child: const Text('حفظ')),
          ],
        ),
      );
      if (values == null) return;
      final minor = _parseMinor(values['amount'] ?? '');
      await _repository.createExpense(
        category: values['category'] ?? '',
        description: values['description'] ?? '',
        amountMinor: minor,
        reference: values['reference'],
      );
      if (mounted) {
        _refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تسجيل المصروف.')));
      }
    } catch (error) {
      _showError(error);
    } finally {
      category.dispose(); description.dispose(); amount.dispose(); reference.dispose();
    }
  }

  int _parseMinor(String value) =>
      CommerceInputValidator.parseAmountMinor(value);

  Future<void> _voidInvoice(WorkshopInvoice invoice) async {
    if (invoice.status != 'issued' && invoice.status != 'overdue') return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إلغاء الفاتورة'),
        content: const Text(
          'يمكن إلغاء الفاتورة غير المدفوعة فقط. لا يمكن التراجع عن هذا الإجراء. هل تريد المتابعة؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تأكيد الإلغاء'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.voidInvoice(invoice.id);
      if (mounted) {
        _refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إلغاء الفاتورة.')),
        );
      }
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _recordPayment(WorkshopInvoice invoice) async {
    final amount = TextEditingController();
    final method = TextEditingController(text: 'cash');
    final reference = TextEditingController();
    try {
      final values = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('تسجيل دفعة على الفاتورة'),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('إجمالي الفاتورة: ${_money(invoice.totalMinor)}'),
              TextField(controller: amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'مبلغ الدفعة *')),
              TextField(controller: method,
                maxLength: 40,
                decoration: const InputDecoration(labelText: 'طريقة الدفع *')),
              TextField(controller: reference,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'مرجع العملية')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, {
              'amount': amount.text, 'method': method.text, 'reference': reference.text,
            }), child: const Text('تسجيل الدفعة')),
          ],
        ),
      );
      if (values == null) return;
      await _repository.recordInvoicePayment(
        invoiceId: invoice.id,
        amountMinor: _parseMinor(values['amount'] ?? ''),
        method: values['method'] ?? '',
        reference: values['reference'],
      );
      if (mounted) {
        _refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تسجيل الدفعة وتحديث حالة الفاتورة.')));
      }
    } catch (error) {
      _showError(error);
    } finally {
      amount.dispose(); method.dispose(); reference.dispose();
    }
  }

  Future<void> _submitPurchaseOrder(PurchaseOrder order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إرسال طلب الشراء'),
        content: const Text(
          'سيتم تحويل الطلب من مسودة إلى مرسل للمورد، وبعدها يمكن تسجيل الاستلام. هل تريد المتابعة؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('إرسال الطلب'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.submitPurchaseOrder(order.id);
      if (mounted) {
        _refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إرسال طلب الشراء.')),
        );
      }
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _cancelPurchaseOrder(PurchaseOrder order) async {
    if (order.status != PurchaseOrderStatus.draft &&
        order.status != PurchaseOrderStatus.submitted) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إلغاء طلب الشراء'),
        content: const Text(
          'لن يمكن استلام هذا الطلب بعد إلغائه. لا يسمح النظام بإلغاء طلب سبق تسجيل استلام له. هل تريد المتابعة؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تأكيد الإلغاء'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.cancelPurchaseOrder(order.id);
      if (mounted) {
        _refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إلغاء طلب الشراء.')),
        );
      }
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _receiveLine(PurchaseOrderLine line) async {
    final lineId = line.id;
    if (lineId == null || line.remainingQuantity <= 0) return;
    final quantity = TextEditingController(text: line.remainingQuantity.toString());
    try {
      final value = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('استلام كمية من المورد'),
          content: TextField(
            controller: quantity,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'الكمية المستلمة',
              helperText: 'المتبقي: ${line.remainingQuantity}',
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, quantity.text),
              child: const Text('تأكيد الاستلام')),
          ],
        ),
      );
      if (value == null) return;
      final received = int.tryParse(value.trim());
      if (received == null || received <= 0 || received > line.remainingQuantity) {
        throw const FormatException('أدخل كمية صحيحة لا تتجاوز الكمية المتبقية.');
      }
      await _repository.recordPurchaseOrderReceipt(
        purchaseOrderLineId: lineId,
        quantity: received,
      );
      if (mounted) {
        _refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تسجيل الاستلام وتحديث المخزون عبر العملية الذرية.')),
        );
      }
    } catch (error) {
      _showError(error);
    } finally {
      quantity.dispose();
    }
  }

  String _purchaseStatus(String status) => switch (status) {
    PurchaseOrderStatus.draft => 'مسودة',
    PurchaseOrderStatus.submitted => 'مرسل للمورد',
    PurchaseOrderStatus.partiallyReceived => 'مستلم جزئياً',
    PurchaseOrderStatus.received => 'مكتمل الاستلام',
    PurchaseOrderStatus.cancelled => 'ملغي',
    _ => status,
  };

  void _showError(Object error) {
    if (!mounted) return;
    final message = switch (error) {
      FormatException(:final message) => message,
      ArgumentError(:final message) =>
        message?.toString() ?? 'تحقق من البيانات المدخلة.',
      StateError(:final message) => message,
      _ => 'تعذر إتمام العملية. تحقق من الاتصال والصلاحيات ثم أعد المحاولة.',
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Widget _section<T>({
    required String title,
    required IconData icon,
    required Future<List<T>> future,
    required String emptyText,
    required Widget Function(T item) builder,
    Widget? action,
  }) => Card(
    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon), const SizedBox(width: 8),
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
          if (action != null) action,
        ]),
        const SizedBox(height: 8),
        FutureBuilder<List<T>>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  const Text('تعذر تحميل هذا القسم. تحقق من الاتصال والصلاحيات.'),
                  TextButton.icon(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('إعادة المحاولة'),
                  ),
                ],
              );
            }
            if (!snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()));
            }
            if (snapshot.data!.isEmpty) return Text(emptyText);
            return Column(children: snapshot.data!.map(builder).toList(growable: false));
          },
        ),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('المشتريات والمحاسبة'),
      actions: [
        IconButton(tooltip: 'تحديث', onPressed: _refresh,
          icon: const Icon(Icons.refresh)),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: () async => _refresh(),
      child: ListView(
        children: [
          if (widget.scope != null)
            const Card(
              margin: EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: ListTile(
                leading: Icon(Icons.security_outlined),
                title: Text('بيانات هذا الفرع فقط'),
                subtitle: Text(
                  'تُفلتر القراءات حسب المؤسسة والفرع النشطين. '
                  'عمليات المخزون والمشتريات والفواتير والمدفوعات والمصروفات '
                  'تُنفذ عبر وظائف خادمية تتحقق من صلاحيات الفرع وتسجل الحركات ذرياً.',
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: _financialSummaryCard(),
          ),
          _section<InventoryPart>(
            title: 'المخزون وحركات الأصناف',
            icon: Icons.inventory_2_outlined,
            future: _inventory,
            emptyText: 'لا توجد أصناف مخزنية بعد.',
            builder: (part) => ExpansionTile(
              tilePadding: EdgeInsets.zero,
              leading: Icon(
                part.quantity <= part.reorderLevel
                    ? Icons.warning_amber_outlined
                    : Icons.inventory_outlined,
                color: part.quantity <= part.reorderLevel
                    ? Theme.of(context).colorScheme.error
                    : null,
              ),
              title: Text(part.name),
              subtitle: Text(
                'الرصيد: ${part.quantity} • حد إعادة الطلب: ${part.reorderLevel}'
                '${part.sku?.trim().isNotEmpty == true ? ' • ${part.sku}' : ''}',
              ),
              trailing: Wrap(
                spacing: 0,
                children: [
                  IconButton(
                    tooltip: 'إضافة مخزون',
                    onPressed: () => _recordStockMovement(part, movementType: 'in'),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                  IconButton(
                    tooltip: 'صرف مخزون',
                    onPressed: part.quantity > 0
                        ? () => _recordStockMovement(part, movementType: 'out')
                        : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                ],
              ),
              children: [
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _repository.listInventoryMovements(part.id),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(12),
                        child: LinearProgressIndicator(),
                      );
                    }
                    if (snapshot.hasError) {
                      return ListTile(
                        dense: true,
                        leading: const Icon(Icons.error_outline),
                        title: const Text('تعذر تحميل سجل حركة الصنف'),
                        subtitle: const Text('تحقق من الاتصال والصلاحيات ثم أعد المحاولة.'),
                        trailing: IconButton(
                          tooltip: 'إعادة تحميل سجل الحركة',
                          onPressed: _refresh,
                          icon: const Icon(Icons.refresh),
                        ),
                      );
                    }
                    final movements =
                        snapshot.data ?? const <Map<String, dynamic>>[];
                    if (movements.isEmpty) {
                      return const ListTile(
                        dense: true,
                        leading: Icon(Icons.history),
                        title: Text('لا توجد حركات مسجلة لهذا الصنف.'),
                      );
                    }
                    return Column(
                      children: movements.map((movement) {
                        final isIn = movement['movement_type'] == 'in';
                        final createdAt = DateTime.tryParse(
                          movement['created_at'] as String? ?? '',
                        );
                        return ListTile(
                          dense: true,
                          leading: Icon(
                            isIn ? Icons.south_west : Icons.north_east,
                            size: 18,
                          ),
                          title: Text(
                            '${isIn ? 'إضافة' : 'صرف'} • ${movement['quantity']}',
                          ),
                          subtitle: Text(
                            '${createdAt?.toLocal() ?? 'التاريخ غير متاح'}'
                            '${(movement['note'] as String?)?.trim().isNotEmpty == true ? ' • ${movement['note']}' : ''}',
                          ),
                        );
                      }).toList(growable: false),
                    );
                  },
                ),
              ],
            ),
          ),
          _section<WorkshopSupplier>(
            title: 'الموردون', icon: Icons.local_shipping_outlined,
            future: _suppliers, emptyText: 'لا يوجد موردون مسجلون.',
            action: IconButton(tooltip: 'إضافة مورد', onPressed: _addSupplier,
              icon: const Icon(Icons.add)),
            builder: (supplier) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.business_outlined),
              title: Text(supplier.name),
              subtitle: Text(supplier.phone ?? supplier.email ?? 'لا توجد بيانات اتصال'),
              dense: true,
            ),
          ),
          _section<PurchaseOrder>(
            title: 'طلبات الشراء والاستلام', icon: Icons.inventory_2_outlined,
            future: _purchaseOrders, emptyText: 'لا توجد طلبات شراء.',
            action: IconButton(
              tooltip: 'إنشاء طلب شراء',
              onPressed: _addPurchaseOrder,
              icon: const Icon(Icons.add_shopping_cart_outlined),
            ),
            builder: (order) => ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(order.reference?.trim().isNotEmpty == true
                  ? order.reference! : 'طلب ${order.id.substring(0, order.id.length > 8 ? 8 : order.id.length)}'),
              subtitle: Text('${_purchaseStatus(order.status)} • الوحدات المستلمة: ${order.totalReceivedUnits}/${order.totalOrderedUnits} • قيمة المستلم: ${_money(order.receivedValueMinor)} • قيمة المتبقي: ${_money(order.remainingValueMinor)} • الإجمالي: ${_money(order.totalMinor)}'),
              trailing: order.status == PurchaseOrderStatus.draft ||
                      order.status == PurchaseOrderStatus.submitted
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (order.status == PurchaseOrderStatus.draft)
                          IconButton(
                            tooltip: 'إرسال للمورد',
                            onPressed: () => _submitPurchaseOrder(order),
                            icon: const Icon(Icons.send_outlined),
                          ),
                        IconButton(
                          tooltip: 'إلغاء طلب الشراء',
                          onPressed: () => _cancelPurchaseOrder(order),
                          icon: const Icon(Icons.cancel_outlined),
                        ),
                      ],
                    )
                  : null,
              children: [
                ...order.lines.map((line) => ListTile(
                  dense: true,
                  title: Text(line.description),
                  subtitle: Text('المطلوب: ${line.quantity} • المستلم: ${line.receivedQuantity} • المتبقي: ${line.remainingQuantity}'),
                  trailing: (order.status == PurchaseOrderStatus.submitted ||
                      order.status == PurchaseOrderStatus.partiallyReceived) &&
                      line.remainingQuantity > 0
                      ? IconButton(
                          tooltip: 'تسجيل الاستلام',
                          onPressed: line.id == null ? null : () => _receiveLine(line),
                          icon: const Icon(Icons.add_task_outlined),
                        )
                      : null,
                )),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _repository.listPurchaseOrderReceipts(order.id),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(12),
                        child: LinearProgressIndicator(),
                      );
                    }
                    if (snapshot.hasError) {
                      return ListTile(
                        dense: true,
                        leading: const Icon(Icons.error_outline),
                        title: const Text('تعذر تحميل سجل الاستلام'),
                        subtitle: const Text('تحقق من الاتصال والصلاحيات ثم أعد المحاولة.'),
                        trailing: IconButton(
                          tooltip: 'إعادة تحميل سجل الاستلام',
                          onPressed: _refresh,
                          icon: const Icon(Icons.refresh),
                        ),
                      );
                    }
                    final receipts = snapshot.data ?? const <Map<String, dynamic>>[];
                    if (receipts.isEmpty) {
                      return const ListTile(
                        dense: true,
                        leading: Icon(Icons.history),
                        title: Text('لا يوجد سجل استلام بعد.'),
                      );
                    }
                    return Column(
                      children: [
                        const Divider(),
                        const ListTile(
                          dense: true,
                          leading: Icon(Icons.history),
                          title: Text('سجل الاستلام'),
                        ),
                        ...receipts.map((receipt) {
                          final receivedAt = DateTime.tryParse(
                            receipt['received_at'] as String? ?? '',
                          );
                          return ListTile(
                            dense: true,
                            leading: const Icon(Icons.inventory_2_outlined, size: 18),
                            title: Text('الكمية المستلمة: ${receipt['quantity']}'),
                            subtitle: Text(
                              receivedAt == null
                                  ? 'تاريخ الاستلام غير متاح'
                                  : receivedAt.toLocal().toString(),
                            ),
                          );
                        }),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          _section<WorkshopInvoice>(
            title: 'فواتير العملاء', icon: Icons.receipt_long_outlined,
            future: _invoices, emptyText: 'لا توجد فواتير مسجلة.',
            action: IconButton(
              tooltip: 'إصدار فاتورة',
              onPressed: _addInvoice,
              icon: const Icon(Icons.add),
            ),
            builder: (invoice) => ExpansionTile(
              tilePadding: EdgeInsets.zero,
              leading: const Icon(Icons.receipt_outlined),
              title: Text('فاتورة ${invoice.id.substring(0, invoice.id.length > 8 ? 8 : invoice.id.length)}'),
              subtitle: Text(
                'الإجمالي: ${_money(invoice.totalMinor)} • الحالة: ${_invoiceStatus(invoice.status)}'
                '${invoice.dueAt != null ? ' • الاستحقاق: ${invoice.dueAt!.toLocal().toString().split(' ').first}' : ''}',
              ),
              trailing: invoice.status == 'draft' || invoice.status == 'void'
                  ? null
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (invoice.status == 'issued' || invoice.status == 'overdue')
                          IconButton(
                            tooltip: 'إلغاء فاتورة غير مدفوعة',
                            onPressed: () => _voidInvoice(invoice),
                            icon: const Icon(Icons.cancel_outlined),
                          ),
                        IconButton(
                          tooltip: 'تسجيل دفعة',
                          onPressed: invoice.status == 'issued' ||
                                  invoice.status == 'overdue' ||
                                  invoice.status == 'partially_paid'
                              ? () => _recordPayment(invoice)
                              : null,
                          icon: const Icon(Icons.payments_outlined),
                        ),
                      ],
                    ),
              children: [
                FutureBuilder<List<InvoicePayment>>(
                  future: _repository.listInvoicePayments(invoice.id),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(12),
                        child: LinearProgressIndicator(),
                      );
                    }
                    if (snapshot.hasError) {
                      return ListTile(
                        dense: true,
                        leading: const Icon(Icons.error_outline),
                        title: const Text('تعذر تحميل سجل الدفعات'),
                        subtitle: const Text('تحقق من الاتصال والصلاحيات ثم أعد المحاولة.'),
                        trailing: IconButton(
                          tooltip: 'إعادة تحميل سجل الدفعات',
                          onPressed: _refresh,
                          icon: const Icon(Icons.refresh),
                        ),
                      );
                    }
                    final payments = snapshot.data ?? const <InvoicePayment>[];
                    final settlement = InvoiceSettlement.preview(
                      invoice: invoice,
                      payments: payments,
                    );
                    final paidMinor = settlement.paidMinor;
                    final remainingMinor = settlement.outstandingMinor;
                    return Column(
                      children: [
                        ListTile(
                          dense: true,
                          title: const Text('المدفوع'),
                          trailing: Text(_money(paidMinor)),
                        ),
                        ListTile(
                          dense: true,
                          title: const Text('المتبقي'),
                          trailing: Text(_money(remainingMinor)),
                        ),
                        if (payments.isEmpty)
                          const ListTile(
                            dense: true,
                            title: Text('لا توجد دفعات مسجلة بعد.'),
                          ),
                        ...payments.map((payment) => ListTile(
                          dense: true,
                          leading: const Icon(Icons.payments_outlined, size: 18),
                          title: Text('${_money(payment.amountMinor)} • ${payment.method}'),
                          subtitle: Text(
                            '${payment.paidAt.toLocal()}'
                            '${payment.reference?.trim().isNotEmpty == true ? ' • ${payment.reference}' : ''}',
                          ),
                        )),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          _section<WorkshopExpense>(
            title: 'المصروفات', icon: Icons.money_off_csred_outlined,
            future: _expenses, emptyText: 'لا توجد مصروفات مسجلة.',
            action: IconButton(tooltip: 'إضافة مصروف', onPressed: _addExpense,
              icon: const Icon(Icons.add)),
            builder: (expense) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.receipt_outlined),
              title: Text(expense.description),
              subtitle: Text('${expense.category} • ${expense.spentAt.toLocal()}'),
              trailing: Text(_money(expense.amountMinor)),
              dense: true,
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Text(
              'القيم معروضة بوحدة نقدية عامة. إعداد العملة وتقارير المحاسبة المعتمدة يتطلبان إعدادات المؤسسة وحسابات خادمية موثوقة.',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    ),
  );
}
