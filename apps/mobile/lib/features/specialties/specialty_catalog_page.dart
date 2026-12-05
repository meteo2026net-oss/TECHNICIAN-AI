import 'package:flutter/material.dart';

import 'specialty_catalog.dart';

/// Browsable multi-specialty selector. It does not create subscriptions or
/// grant access; paid entitlements must be loaded and persisted server-side.
class SpecialtyCatalogPage extends StatefulWidget {
  const SpecialtyCatalogPage({super.key});

  @override
  State<SpecialtyCatalogPage> createState() => _SpecialtyCatalogPageState();
}

class _SpecialtyCatalogPageState extends State<SpecialtyCatalogPage> {
  final Set<String> _selected = <String>{};

  @override
  Widget build(BuildContext context) {
    final selected = SpecialtyCatalog.resolveSelection(_selected);
    return Scaffold(
      appBar: AppBar(
        title: const Text('التخصصات الفنية'),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 16),
              child: Text('${_selected.length} محدد'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Material(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'يمكن للفني اختيار أكثر من مجال. هذه الشاشة لاستعراض '
                      'التخصصات وتحديد الاهتمامات فقط؛ تفعيل الاشتراك '
                      'والصلاحيات يتم لاحقاً عبر الخادم.',
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 420,
                mainAxisExtent: 154,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemCount: SpecialtyCatalog.all.length,
              itemBuilder: (context, index) {
                final specialty = SpecialtyCatalog.all[index];
                final isSelected = _selected.contains(specialty.id);
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => setState(() {
                      if (isSelected) {
                        _selected.remove(specialty.id);
                      } else {
                        _selected.add(specialty.id);
                      }
                    }),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  specialty.nameAr,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                              Checkbox(
                                value: isSelected,
                                onChanged: (value) => setState(() {
                                  if (value == true) {
                                    _selected.add(specialty.id);
                                  } else {
                                    _selected.remove(specialty.id);
                                  }
                                }),
                              ),
                            ],
                          ),
                          Text(
                            specialty.descriptionAr,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          if (specialty.hasRestrictedScope) ...[
                            const Spacer(),
                            Text(
                              specialty.restrictedScope!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (selected.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  'المحدد: ${selected.map((item) => item.nameAr).join('، ')}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
