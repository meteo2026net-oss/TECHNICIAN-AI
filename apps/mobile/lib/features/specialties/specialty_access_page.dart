import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../organizations/organization_repository.dart';
import 'specialty_catalog.dart';

typedef SpecialtyAccessCheck = Future<bool> Function({
  required String organizationId,
  required String specialtyId,
});

class SpecialtyAccessStatus {
  const SpecialtyAccessStatus({
    required this.specialtyId,
    required this.hasAccess,
  });

  final String specialtyId;
  final bool hasAccess;
}

/// Shows subscription authorization returned by the server for each selected
/// specialty. Preferences and dates in the client never grant access.
class SpecialtyAccessPage extends StatefulWidget {
  const SpecialtyAccessPage({
    super.key,
    required this.organizationId,
    required this.specialtyIds,
    this.accessCheck,
  });

  final String organizationId;
  final List<String> specialtyIds;
  final SpecialtyAccessCheck? accessCheck;

  @override
  State<SpecialtyAccessPage> createState() => _SpecialtyAccessPageState();
}

class _SpecialtyAccessPageState extends State<SpecialtyAccessPage> {
  late Future<List<SpecialtyAccessStatus>> _statuses;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final specialties = SpecialtyCatalog.resolveSelection(widget.specialtyIds);
    final SpecialtyAccessCheck check = widget.accessCheck ??
        (({
          required String organizationId,
          required String specialtyId,
        }) {
          return OrganizationRepository(Supabase.instance.client)
              .hasSpecialtyEntitlement(
            organizationId: organizationId,
            specialtyId: specialtyId,
          );
        });

    final future = Future.wait(specialties.map((specialty) async {
      final allowed = await check(
        organizationId: widget.organizationId,
        specialtyId: specialty.id,
      );
      return SpecialtyAccessStatus(
        specialtyId: specialty.id,
        hasAccess: allowed,
      );
    }));
    _statuses = future;
  }

  @override
  void didUpdateWidget(covariant SpecialtyAccessPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.organizationId != widget.organizationId ||
        !listEquals(oldWidget.specialtyIds, widget.specialtyIds) ||
        oldWidget.accessCheck != widget.accessCheck) {
      _load();
    }
  }

  Widget _statusCard(BuildContext context, SpecialtyAccessStatus status) {
    final specialty = SpecialtyCatalog.byId(status.specialtyId)!;
    final scheme = Theme.of(context).colorScheme;
    final color = status.hasAccess ? scheme.primary : scheme.outline;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(
            status.hasAccess ? Icons.verified_outlined : Icons.lock_outline,
            color: color,
          ),
        ),
        title: Text(specialty.nameAr),
        subtitle: Text(
          status.hasAccess
              ? 'أكد الخادم وجود استحقاق نشط لهذا التخصص.'
              : 'لا يوجد استحقاق نشط حالياً. اختيار التخصص وحده لا يفتح الميزات المدفوعة.',
        ),
        trailing: Chip(
          label: Text(status.hasAccess ? 'متاح' : 'غير مشترك'),
          side: BorderSide(color: color.withValues(alpha: 0.45)),
          labelStyle: TextStyle(color: color),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('صلاحيات التخصصات'),
        actions: [
          IconButton(
            tooltip: 'إعادة التحقق',
            onPressed: () => setState(_load),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          const Card(
            margin: EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: ListTile(
              leading: Icon(Icons.security_outlined),
              title: Text('التحقق من الخادم'),
              subtitle: Text(
                'تعرض هذه الصفحة نتيجة التحقق المباشر من قاعدة البيانات. يجب على كل عملية محمية إعادة التحقق على الخادم؛ لا يعتمد التفويض على بيانات الواجهة.',
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<SpecialtyAccessStatus>>(
              future: _statuses,
              builder: (context, snapshot) {
                // When the organization or selection changes, FutureBuilder
                // retains the previous snapshot while the replacement future
                // is pending. Hide old authorization results immediately.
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
                            'تعذر التحقق من صلاحيات التخصصات. لم يتم افتراض وجود اشتراك.',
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
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                final statuses = snapshot.data ?? const [];
                if (statuses.isEmpty) {
                  return const Center(
                    child: Text('لم تختر أي تخصص لهذه المؤسسة بعد.'),
                  );
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                  children: statuses
                      .map((status) => _statusCard(context, status))
                      .toList(growable: false),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
