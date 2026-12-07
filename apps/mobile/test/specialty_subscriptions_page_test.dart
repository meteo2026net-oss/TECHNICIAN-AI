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
