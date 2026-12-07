import 'package:flutter/material.dart';

import 'specialty_catalog.dart';

/// Browsable multi-specialty selector.
///
/// The selected IDs are returned to the caller. The workshop persists
/// them as account preferences through authenticated backend RPCs; paid access
/// remains independent and is always checked by the server.
class SpecialtyCatalogPage extends StatefulWidget {
  const SpecialtyCatalogPage({
    super.key,
    this.initialSelectedIds = const <String>[],
  });

  final List<String> initialSelectedIds;

  @override
  State<SpecialtyCatalogPage> createState() => _SpecialtyCatalogPageState();
}

class _SpecialtyCatalogPageState extends State<SpecialtyCatalogPage> {
  late final Set<String> _selected;

  @override
  void initState() {
    super.initState();
    _selected = SpecialtyCatalog.resolveSelection(
      widget.initialSelectedIds,
    ).map((item) => item.id).toSet();
  }

  void _toggle(String id, bool selected) {
    setState(() {
      if (selected) {
        _selected.add(id);
      } else {
        _selected.remove(id);
      }
    });
  }

  void _confirmSelection() {
    final selected = SpecialtyCatalog.resolveSelection(_selected)
        .map((item) => item.id)
        .toList(growable: false);
    Navigator.of(context).pop(selected);
  }

  @override
  Widget build(BuildContext context) {
    final selected = SpecialtyCatalog.resolveSelection(_selected);
    return Scaffold(
      appBar: AppBar(
        title: const Text('التخصصات الفنية'),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: Text('${_selected.length} محدد'),
            ),
          ),
          TextButton(
            onPressed: _confirmSelection,
            child: const Text('اعتماد الاختيار'),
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
                      'يمكن للفني اختيار أكثر من مجال. تُحفظ الاختيارات كإعدادات للحساب داخل المؤسسة النشطة، '
                      'ولا تمنح اشتراكاً مدفوعاً أو صلاحية تلقائياً؛ يتحقق الخادم من الاستحقاق بشكل مستقل.',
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
                    onTap: () => _toggle(specialty.id, !isSelected),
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
                                onChanged: (value) =>
                                    _toggle(specialty.id, value == true),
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
