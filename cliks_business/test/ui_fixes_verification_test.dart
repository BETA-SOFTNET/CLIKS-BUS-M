import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clicks_business_frontend/features/dashboard/dashboard_page.dart';
import 'package:clicks_business_frontend/features/help/pages/help_page.dart';
import 'package:clicks_business_frontend/features/navigation/providers/bit_tool_provider.dart';
import 'package:clicks_business_frontend/features/navigation/widgets/top_nav_bar.dart';
import 'package:clicks_business_frontend/features/subscription/models/subscription_limits.dart';
import 'package:clicks_business_frontend/features/subscription/providers/subscription_provider.dart';
import 'package:clicks_business_frontend/features/subscription/widgets/subscription_access_ui.dart';

void main() {
  testWidgets(
    'SubscriptionFeatureGate inside unbounded SingleChildScrollView -> Column renders without RenderStack crash',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentSubscriptionLimitsProvider.overrideWithValue(
              const AsyncValue.data(SubscriptionLimits(null)),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    SubscriptionFeatureGate(
                      minimum: BusinessTier.growth,
                      builder: (_) => const SizedBox(
                        height: 200,
                        child: Text('Gated People Content'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Unlock This Feature'), findsOneWidget);
    },
  );

  testWidgets(
    'Mobile DashboardPage renders upgraded UI without Register Product button',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: DashboardPage(),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(find.text('Business Overview'), findsOneWidget);
      expect(find.text('Sales Revenue'), findsOneWidget);
      expect(find.text('Register Product'), findsNothing);
    },
  );

  testWidgets(
    'TopNavBar hides notification badge when all notifications are marked read (unreadCount == 0)',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            bitToolNotificationsProvider.overrideWith(
              (ref) => _StaticNotificationsNotifier(
                ref,
                NotificationsState(
                  notifications: [
                    NotificationModel(
                      id: 'n1',
                      title: 'Saved',
                      message: 'Your note was saved',
                      isRead: true,
                      createdAt: DateTime.now(),
                    ),
                  ],
                ),
              ),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              appBar: PreferredSize(
                preferredSize: Size.fromHeight(64),
                child: TopNavBar(),
              ),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
      expect(find.text('1'), findsNothing);
    },
  );

  testWidgets(
    'HelpPage renders on 390x844 mobile without overflow and clears bottom footer',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: HelpPage(),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Frequently Asked Questions'), findsOneWidget);
      expect(find.text('Direct Support Coordinates'), findsOneWidget);
    },
  );
}

class _StaticNotificationsNotifier extends BitToolNotificationsNotifier {
  _StaticNotificationsNotifier(super.ref, NotificationsState initial) {
    state = initial;
  }

  @override
  Future<void> loadNotifications() async {}
}
