import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../organizations/organization_models.dart';
import '../organizations/organization_repository.dart';
import 'specialty_catalog.dart';

/// Read-only view of server-managed specialty subscriptions for one organization.
/// It never creates, renews, or changes a paid entitlement.
class SpecialtySubscriptionsPage extends StatefulWidget {
  const SpecialtySubscriptionsPage({
    super.key,
    required this.organizationId,
    this.subscriptionsFuture,
    this.subscriptionsLoader,
  });

  final String organizationId;

  /// Test seam; production callers should leave this null.
  final Future<List<SpecialtySubscription>>? subscriptionsFuture;

  /// Optional reloadable source, primarily for deterministic retry tests.
  final Future<List<SpecialtySubscription>> Function()? subscriptionsLoader;

  @override
  State<SpecialtySubscriptionsPage> createState() =>
      _SpecialtySubscriptionsPageState();
}

class _SpecialtySubscriptionsPageState
    extends State<SpecialtySubscriptionsPage> {
  late Future<List<SpecialtySubscription>> _subscriptions;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _subscriptions = widget.subscriptionsLoader?.call() ??
        widget.subscriptionsFuture ??
        OrganizationRepository(Supabase.instance.client)
            .listMySpecialtySubscriptions(widget.organizationId);
  }

  @override
  void didUpdateWidget(covariant SpecialtySubscriptionsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.organizationId != widget.organizationId ||
        oldWidget.subscriptionsFuture != widget.subscriptionsFuture ||
        oldWidget.subscriptionsLoader != widget.subscriptionsLoader) {
      _load();
    }
  }

  String _date(DateTime? value) {
    if (value == null) return 'غير محدد';
    final local = value.toLocal();
    final year = local.year.toString().padLeft(4, '0');
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  Color _statusColor(BuildContext context, String status) {
    final scheme = Theme.of(context).colorScheme;
    return switch (status) {
      'active' || 'trialing' => scheme.primary,
      'grace_period' || 'past_due' => scheme.tertiary,
      'expired' || 'cancelled' => scheme.error,
      _ => scheme.outline,
    };
  }

  Widget _subscriptionCard(
    BuildContext context,
    SpecialtySubscription subscription,
  ) {
    final specialty = SpecialtyCatalog.byId(subscription.specialtyId);
    final name = specialty?.nameAr ?? subscription.specialtyId;
    final color = _statusColor(context, subscription.status);
    final period = 'البداية: ${_date(subscription.startsAt)}'
        '\nالنهاية: ${_date(subscription.endsAt)}';
    final grace = subscription.graceEndsAt == null
        ? null
        : 'نهاية مهلة السماح: ${_date(subscription.graceEndsAt)}';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(Icons.workspace_premium_outlined, color: color),
        ),
        title: Text(name),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text([period, if (grace != null) grace].join('\n')),
        ),
        isThreeLine: grace != null,
        trailing: Chip(
          label: Text(subscription.statusLabelAr),
          side: BorderSide(color: color.withValues(alpha: 0.45)),
          labelStyle: TextStyle(color: color),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('اشتراكات التخصصات')),
      body: Column(
        children: [
          const Card(
            margin: EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: ListTile(
              leading: Icon(Icons.verified_user_outlined),
              title: Text('حالة الاشتراكات المسجلة'),
              subtitle: Text(
                'هذه البيانات للعرض فقط. يعتمد السماح باستخدام الميزات على تحقق الخادم عند تنفيذ كل عملية، ولا يغيّر اختيار التخصص حالة الاشتراك.',
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<SpecialtySubscription>>(
              future: _subscriptions,
              builder: (context, snapshot) {
                // FutureBuilder retains the previous future's data while a
                // replacement future is waiting. Hide it to avoid briefly
                // showing another organization's subscription records.
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.cloud_off_outlined, size: 42),
                          const SizedBox(height: 12),
                          const Text(
                            'تعذر تحميل الاشتراكات من الخادم.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => setState(_load),
                            icon: const Icon(Icons.refresh),
                            label: const Text('إعادة المحاولة'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final subscriptions = snapshot.data!;
                if (subscriptions.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.workspace_premium_outlined, size: 44),
                          SizedBox(height: 12),
                          Text(
                            'لا توجد اشتراكات تخصصات مسجلة لهذه المؤسسة.',
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: 6),
                          Text(
                            'تفعيل الاشتراكات يحتاج إلى ربط نظام الفوترة المعتمد؛ هذه الشاشة لا تنشئ اشتراكاً.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: subscriptions.length,
                  itemBuilder: (context, index) =>
                      _subscriptionCard(context, subscriptions[index]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
