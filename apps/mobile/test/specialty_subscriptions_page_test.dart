import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/organizations/organization_models.dart';
import 'package:technician_ai/features/specialties/specialty_subscriptions_page.dart';

void main() {
  group('SpecialtySubscriptionsPage', () {
    testWidgets('shows server subscription status and period', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SpecialtySubscriptionsPage(
            organizationId: '00000000-0000-4000-8000-000000000001',
            subscriptionsFuture: Future.value([
              SpecialtySubscription(
                id: 'sub-1',
                organizationId: '00000000-0000-4000-8000-000000000001',
                subscriberUserId: 'user-1',
                specialtyId: 'hvac',
                status: 'active',
                startsAt: DateTime.utc(2026, 1, 2),
                endsAt: DateTime.utc(2027, 1, 2),
              ),
            ]),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('التكييف والتبريد'), findsOneWidget);
      expect(find.text('نشط'), findsOneWidget);
      expect(find.textContaining('2026-01-02'), findsOneWidget);
      expect(find.textContaining('2027-01-02'), findsOneWidget);
      expect(find.textContaining('لا يغيّر اختيار التخصص حالة الاشتراك.'), findsOneWidget);
    });

    testWidgets('refreshes subscription data when organization changes',
        (tester) async {
      final first = SpecialtySubscription(
        id: 'sub-1',
        organizationId: '00000000-0000-4000-8000-000000000001',
        subscriberUserId: 'user-1',
        specialtyId: 'hvac',
        status: 'active',
        startsAt: DateTime.utc(2026, 1, 2),
        endsAt: DateTime.utc(2027, 1, 2),
      );
      final second = SpecialtySubscription(
        id: 'sub-2',
        organizationId: '00000000-0000-4000-8000-000000000002',
        subscriberUserId: 'user-1',
        specialtyId: 'computers',
        status: 'expired',
        startsAt: DateTime.utc(2025, 1, 2),
        endsAt: DateTime.utc(2026, 1, 2),
      );

      Widget buildPage(String organizationId,
              Future<List<SpecialtySubscription>> subscriptions) =>
          MaterialApp(
            home: SpecialtySubscriptionsPage(
              organizationId: organizationId,
              subscriptionsFuture: subscriptions,
            ),
          );

      await tester.pumpWidget(buildPage(
        '00000000-0000-4000-8000-000000000001',
        Future.value([first]),
      ));
      await tester.pumpAndSettle();
      expect(find.text('التكييف والتبريد'), findsOneWidget);
      expect(find.text('نشط'), findsOneWidget);

      await tester.pumpWidget(buildPage(
        '00000000-0000-4000-8000-000000000002',
        Future.value([second]),
      ));
      await tester.pumpAndSettle();

      expect(find.text('الكمبيوتر واللابتوب'), findsOneWidget);
      expect(find.text('منتهي'), findsOneWidget);
      expect(find.text('التكييف والتبريد'), findsNothing);
    });

    testWidgets(
        'hides previous organization subscriptions while the next load is pending',
        (tester) async {
      const firstOrganization =
          '00000000-0000-4000-8000-000000000001';
      const secondOrganization =
          '00000000-0000-4000-8000-000000000002';
      const firstSubscription = SpecialtySubscription(
        id: 'sub-first-org',
        organizationId: firstOrganization,
        subscriberUserId: 'user-1',
        specialtyId: 'hvac',
        status: 'active',
      );
      const secondSubscription = SpecialtySubscription(
        id: 'sub-second-org',
        organizationId: secondOrganization,
        subscriberUserId: 'user-1',
        specialtyId: 'computers',
        status: 'active',
      );
      final secondLoad = Completer<List<SpecialtySubscription>>();

      Widget buildPage(
        String organizationId,
        Future<List<SpecialtySubscription>> Function() loader,
      ) =>
          MaterialApp(
            home: SpecialtySubscriptionsPage(
              organizationId: organizationId,
              subscriptionsLoader: loader,
            ),
          );

      await tester.pumpWidget(buildPage(
        firstOrganization,
        () => Future.value([firstSubscription]),
      ));
      await tester.pumpAndSettle();
      expect(find.text('التكييف والتبريد'), findsOneWidget);

      await tester.pumpWidget(buildPage(
        secondOrganization,
        () => secondLoad.future,
      ));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('التكييف والتبريد'), findsNothing);
      expect(find.text('الكمبيوتر واللابتوب'), findsNothing);

      secondLoad.complete([secondSubscription]);
      await tester.pumpAndSettle();

      expect(find.text('الكمبيوتر واللابتوب'), findsOneWidget);
      expect(find.text('التكييف والتبريد'), findsNothing);
    });

    testWidgets('refreshes when the subscription data source changes',
        (tester) async {
      const organizationId =
          '00000000-0000-4000-8000-000000000001';
      const first = SpecialtySubscription(
        id: 'sub-first',
        organizationId: organizationId,
        subscriberUserId: 'user-1',
        specialtyId: 'hvac',
        status: 'active',
      );
      const second = SpecialtySubscription(
        id: 'sub-second',
        organizationId: organizationId,
        subscriberUserId: 'user-1',
        specialtyId: 'computers',
        status: 'trialing',
      );

      Widget buildPage(Future<List<SpecialtySubscription>> source) =>
          MaterialApp(
            home: SpecialtySubscriptionsPage(
              organizationId: organizationId,
              subscriptionsFuture: source,
            ),
          );

      await tester.pumpWidget(buildPage(Future.value([first])));
      await tester.pumpAndSettle();
      expect(find.text('التكييف والتبريد'), findsOneWidget);

      await tester.pumpWidget(buildPage(Future.value([second])));
      await tester.pumpAndSettle();

      expect(find.text('الكمبيوتر واللابتوب'), findsOneWidget);
      expect(find.text('فترة تجريبية'), findsOneWidget);
      expect(find.text('التكييف والتبريد'), findsNothing);
    });

    testWidgets('shows a recoverable error state when loading fails',
        (tester) async {
      final failedLoad = Completer<List<SpecialtySubscription>>();
      await tester.pumpWidget(
        MaterialApp(
          home: SpecialtySubscriptionsPage(
            organizationId: '00000000-0000-4000-8000-000000000001',
            subscriptionsFuture: failedLoad.future,
          ),
        ),
      );

      failedLoad.completeError(StateError('network unavailable'));
      await tester.pumpAndSettle();

      expect(find.text('تعذر تحميل الاشتراكات من الخادم.'), findsOneWidget);
      expect(find.text('إعادة المحاولة'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
    });

    testWidgets('retry requests a fresh subscription result after failure',
        (tester) async {
      var attempts = 0;
      const recovered = SpecialtySubscription(
        id: 'sub-recovered',
        organizationId: '00000000-0000-4000-8000-000000000001',
        subscriberUserId: 'user-1',
        specialtyId: 'hvac',
        status: 'active',
      );

      Future<List<SpecialtySubscription>> load() {
        attempts += 1;
        if (attempts == 1) {
          return Future<List<SpecialtySubscription>>.error(
            StateError('temporary network failure'),
          );
        }
        return Future.value([recovered]);
      }

      await tester.pumpWidget(
        MaterialApp(
          home: SpecialtySubscriptionsPage(
            organizationId: '00000000-0000-4000-8000-000000000001',
            subscriptionsLoader: load,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(attempts, 1);
      expect(find.text('تعذر تحميل الاشتراكات من الخادم.'), findsOneWidget);

      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.text('التكييف والتبريد'), findsOneWidget);
      expect(find.text('تعذر تحميل الاشتراكات من الخادم.'), findsNothing);
    });

    testWidgets('explains when the organization has no subscriptions',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SpecialtySubscriptionsPage(
            organizationId: '00000000-0000-4000-8000-000000000001',
            subscriptionsFuture: Future.value(<SpecialtySubscription>[]),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('لا توجد اشتراكات تخصصات مسجلة لهذه المؤسسة.'),
        findsOneWidget,
      );
    });
  });
}
