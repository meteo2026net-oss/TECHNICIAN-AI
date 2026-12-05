import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'workshop_models.dart';
import 'workshop_repository.dart';

class WorkshopHomePage extends StatefulWidget {
  const WorkshopHomePage({super.key});

  @override
  State<WorkshopHomePage> createState() => _WorkshopHomePageState();
}

class _WorkshopHomePageState extends State<WorkshopHomePage> {
  late final WorkshopRepository _repository;
  late Future<List<WorkshopCustomer>> _customers;

  @override
  void initState() {
    super.initState();
    _repository = WorkshopRepository(Supabase.instance.client);
    _customers = _repository.listCustomers();
  }

  void _reload() {
    setState(() => _customers = _repository.listCustomers());
  }

  Future<void> _addCustomer() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final email = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إضافة عميل'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'اسم العميل'),
                  validator: (value) =>
                      value == null || value.trim().isEmpty
                          ? 'اسم العميل مطلوب'
                          : null,
                ),
                TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'رقم الهاتف'),
                ),
                TextField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'البريد الإلكتروني'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (saved == true) {
      try {
        await _repository.createCustomer(
          name: name.text,
          phone: phone.text.isEmpty ? null : phone.text,
          email: email.text.isEmpty ? null : email.text,
        );
        _reload();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('تعذر حفظ العميل. تحقق من إعداد قاعدة البيانات.'),
            ),
          );
        }
      }
    }
    name.dispose();
    phone.dispose();
    email.dispose();
  }

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة الورشة'),
        actions: [
          IconButton(
            tooltip: 'تسجيل الخروج',
            onPressed: _signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCustomer,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('عميل جديد'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('العملاء', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          FutureBuilder<List<WorkshopCustomer>>(
            future: _customers,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        const Icon(Icons.cloud_off_outlined),
                        const SizedBox(height: 8),
                        const Text(
                          'تعذر تحميل العملاء. تأكد من تطبيق مخطط قاعدة البيانات وسياسات RLS.',
                          textAlign: TextAlign.center,
                        ),
                        TextButton(
                          onPressed: _reload,
                          child: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                );
              }
              final customers = snapshot.data ?? [];
              if (customers.isEmpty) {
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'لا يوجد عملاء بعد. أضف أول عميل للبدء.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              return Column(
                children: customers
                    .map(
                      (customer) => Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.person_outline),
                          ),
                          title: Text(customer.name),
                          subtitle: Text(
                            customer.phone ?? customer.email ?? 'لا توجد بيانات اتصال',
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 88),
        ],
      ),
    );
  }
}
