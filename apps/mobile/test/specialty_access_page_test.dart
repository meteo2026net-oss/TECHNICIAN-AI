import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/specialties/specialty_access_page.dart';

void main() {
  group('SpecialtyAccessPage', () {
    testWidgets('uses server results to distinguish active and locked specialties',
        (tester) async {
      final checked = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: SpecialtyAccessPage(
            organizationId: '00000000-0000-4000-8000-000000000001',
            specialtyIds: const ['hvac', 'computers'],
            accessCheck: ({
              required String organizationId,
              required String specialtyId,
            }) async {
              expect(
                organizationId,
                '00000000-0000-4000-8000-000000000001',
              );
              checked.add(specialtyId);
              return specialtyId == 'hvac';
            },
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(checked, containsAll(['hvac', 'computers']));
      expect(find.text('التكييف والتبريد'), findsOneWidget);
      expect(find.text('الكمبيوتر واللابتوب'), findsOneWidget);
      expect(find.text('متاح'), findsOneWidget);
      expect(find.text('غير مشترك'), findsOneWidget);
      expect(find.textContaining('نتيجة التحقق المباشر'), findsOneWidget);
    });

    testWidgets('fails closed when the server cannot verify access',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SpecialtyAccessPage(
            organizationId: '00000000-0000-4000-8000-000000000001',
            specialtyIds: const ['hvac'],
            accessCheck: ({
              required String organizationId,
              required String specialtyId,
            }) async {
              throw StateError('backend unavailable');
            },
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.textContaining('لم يتم افتراض وجود اشتراك'),
        findsOneWidget,
      );
      expect(find.text('إعادة المحاولة'), findsOneWidget);
    });

    testWidgets('retries a failed server check and displays the new result',
        (tester) async {
      var attempts = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: SpecialtyAccessPage(
            organizationId: '00000000-0000-4000-8000-000000000001',
            specialtyIds: const ['hvac'],
            accessCheck: ({
              required String organizationId,
              required String specialtyId,
            }) async {
              attempts++;
              if (attempts == 1) throw StateError('temporary network failure');
              return true;
            },
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.textContaining('لم يتم افتراض وجود اشتراك'), findsOneWidget);

      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.text('متاح'), findsOneWidget);
    });

    testWidgets('reloads server authorization when organization scope changes',
        (tester) async {
      final checkedOrganizations = <String>[];
      Widget buildPage(String organizationId) => MaterialApp(
            home: SpecialtyAccessPage(
              organizationId: organizationId,
              specialtyIds: const ['hvac'],
              accessCheck: ({
                required String organizationId,
                required String specialtyId,
              }) async {
                checkedOrganizations.add(organizationId);
                return organizationId.endsWith('0002');
              },
            ),
          );

      await tester.pumpWidget(
        buildPage('00000000-0000-4000-8000-000000000001'),
      );
      await tester.pumpAndSettle();
      expect(find.text('غير مشترك'), findsOneWidget);

      await tester.pumpWidget(
        buildPage('00000000-0000-4000-8000-000000000002'),
      );
      await tester.pumpAndSettle();

      expect(checkedOrganizations, [
        '00000000-0000-4000-8000-000000000001',
        '00000000-0000-4000-8000-000000000002',
      ]);
      expect(find.text('متاح'), findsOneWidget);
    });

    testWidgets('hides previous organization access while new check is pending',
        (tester) async {
      final nextOrganization = Completer<bool>();
      Widget buildPage(String organizationId) => MaterialApp(
            home: SpecialtyAccessPage(
              organizationId: organizationId,
              specialtyIds: const ['hvac'],
              accessCheck: ({
                required String organizationId,
                required String specialtyId,
              }) {
                if (organizationId.endsWith('0002')) {
                  return nextOrganization.future;
                }
                return Future<bool>.value(false);
              },
            ),
          );

      await tester.pumpWidget(
        buildPage('00000000-0000-4000-8000-000000000001'),
      );
      await tester.pumpAndSettle();
      expect(find.text('غير مشترك'), findsOneWidget);

      await tester.pumpWidget(
        buildPage('00000000-0000-4000-8000-000000000002'),
      );
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('غير مشترك'), findsNothing);
      expect(find.text('متاح'), findsNothing);

      nextOrganization.complete(true);
      await tester.pumpAndSettle();
      expect(find.text('متاح'), findsOneWidget);
    });

    testWidgets('reloads server authorization when selected specialties change',
        (tester) async {
      final checked = <String>[];
      Widget buildPage(List<String> ids) => MaterialApp(
            home: SpecialtyAccessPage(
              organizationId: '00000000-0000-4000-8000-000000000001',
              specialtyIds: ids,
              accessCheck: ({
                required String organizationId,
                required String specialtyId,
              }) async {
                checked.add(specialtyId);
                return specialtyId == 'computers';
              },
            ),
          );

      await tester.pumpWidget(buildPage(const ['hvac']));
      await tester.pumpAndSettle();
      expect(find.text('غير مشترك'), findsOneWidget);

      await tester.pumpWidget(buildPage(const ['computers']));
      await tester.pumpAndSettle();

      expect(checked, ['hvac', 'computers']);
      expect(find.text('الكمبيوتر واللابتوب'), findsOneWidget);
      expect(find.text('متاح'), findsOneWidget);
    });

    testWidgets('shows an empty state when no specialty is selected',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SpecialtyAccessPage(
            organizationId: '00000000-0000-4000-8000-000000000001',
            specialtyIds: const [],
            accessCheck: ({
              required String organizationId,
              required String specialtyId,
            }) async =>
                fail('No access lookup should run for an empty selection'),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('لم تختر أي تخصص لهذه المؤسسة بعد.'),
        findsOneWidget,
      );
    });
  });
}
