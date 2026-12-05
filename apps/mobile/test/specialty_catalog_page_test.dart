import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/specialties/specialty_catalog_page.dart';

void main() {
  testWidgets('renders specialty catalog and supports multiple selections',
      (tester) async {
    await tester.view.setPhysicalSize(const Size(1200, 1600));
    await tester.view.setDevicePixelRatio(1);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: SpecialtyCatalogPage(),
      ),
    ));

    expect(find.text('التخصصات الفنية'), findsOneWidget);
    expect(find.text('يمكن للفني اختيار أكثر من مجال.'), findsOneWidget);

    await tester.tap(find.text('الهواتف المحمولة والأجهزة اللوحية'));
    await tester.pump();
    expect(find.text('1 محدد'), findsOneWidget);

    await tester.tap(find.text('الكمبيوتر واللابتوب'));
    await tester.pump();
    expect(find.text('2 محدد'), findsOneWidget);
    expect(find.textContaining('الهواتف المحمولة والأجهزة اللوحية'), findsWidgets);
    expect(find.textContaining('الكمبيوتر واللابتوب'), findsWidgets);
  });
}
