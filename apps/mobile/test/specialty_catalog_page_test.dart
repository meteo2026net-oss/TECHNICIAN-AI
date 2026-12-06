import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/specialties/specialty_catalog_page.dart';

void main() {
  testWidgets('renders specialty catalog and supports multiple selections',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: SpecialtyCatalogPage(),
      ),
    ));

    expect(find.text('التخصصات الفنية'), findsOneWidget);
    expect(find.textContaining('يمكن للفني اختيار أكثر من مجال'), findsOneWidget);

    await tester.tap(find.text('الهواتف المحمولة والأجهزة اللوحية'));
    await tester.pump();
    expect(find.text('1 محدد'), findsOneWidget);

    await tester.tap(find.text('الكمبيوتر واللابتوب'));
    await tester.pump();
    expect(find.text('2 محدد'), findsOneWidget);
    expect(find.textContaining('الهواتف المحمولة والأجهزة اللوحية'), findsWidgets);
    expect(find.textContaining('الكمبيوتر واللابتوب'), findsWidgets);
  });
  testWidgets('returns the confirmed multi-specialty selection to its caller',
      (tester) async {
    Future<List<String>?>? selection;

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () {
                selection = Navigator.of(context).push<List<String>>(
                  MaterialPageRoute<List<String>>(
                    builder: (_) => const SpecialtyCatalogPage(
                      initialSelectedIds: ['hvac'],
                    ),
                  ),
                );
              },
              child: const Text('فتح التخصصات'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('فتح التخصصات'));
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);

    await tester.tap(find.text('الهواتف المحمولة والأجهزة اللوحية'));
    await tester.pump();
    expect(find.text('2 محدد'), findsOneWidget);

    await tester.tap(find.text('اعتماد الاختيار'));
    await tester.pumpAndSettle();

    expect(await selection, ['smartphones', 'hvac']);
  });
}
