import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/specialties/specialty_catalog.dart';

void main() {
  group('SpecialtyCatalog', () {
    test('contains all 17 approved unique specialties', () {
      expect(SpecialtyCatalog.all, hasLength(17));
      final ids = SpecialtyCatalog.all.map((item) => item.id).toSet();
      expect(ids, hasLength(17));
      expect(SpecialtyCatalog.byId('hvac')?.nameAr, 'التكييف والتبريد');
      expect(SpecialtyCatalog.byId('cctv')?.nameEn, 'CCTV & surveillance');
    });

    test('allows multiple independent specialty selections', () {
      final selected = SpecialtyCatalog.resolveSelection([
        'smartphones',
        'hvac',
        'computer_accessories',
      ]);
      expect(selected.map((item) => item.id), [
        'smartphones',
        'hvac',
        'computer_accessories',
      ]);
    });

    test('rejects unknown IDs instead of silently accepting them', () {
      expect(
        () => SpecialtyCatalog.resolveSelection(['smartphones', 'admin']),
        throwsArgumentError,
      );
    });

    test('keeps medical specialty explicitly limited to non-critical devices', () {
      final medical = SpecialtyCatalog.byId('medical_noncritical')!;
      expect(medical.hasRestrictedScope, isTrue);
      expect(medical.restrictedScope, contains('غير مخصص للأجهزة الطبية الحرجة'));
    });

    test('returns an immutable selection snapshot', () {
      final selected = SpecialtyCatalog.resolveSelection(['hvac']);
      expect(
        () => selected.add(SpecialtyCatalog.all.first),
        throwsUnsupportedError,
      );
    });

    test('returns null for unknown catalog identifiers', () {
      expect(SpecialtyCatalog.byId('not-a-specialty'), isNull);
    });
  });
}
