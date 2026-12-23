import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clicks_business_frontend/core/navigation/navigation_provider.dart';
import 'package:clicks_business_frontend/features/dashboard/dashboard_page.dart';
import 'package:clicks_business_frontend/features/dashboard/widgets/customize_dashboard_layout_dialog.dart';
import 'package:clicks_business_frontend/features/subscription/providers/subscription_provider.dart';
import 'package:clicks_business_frontend/widgets/bento/bento_card.dart';

void main() {
  group('Quick Action Center - Mobile & Desktop UI', () {
    testWidgets(
      'Mobile (360x780): 4-column tile grid, no 1-CLICK ACCESS, expand/collapse, and tap navigation',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        late ProviderContainer container;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentSubscriptionLimitsProvider.overrideWithValue(
                const AsyncValue.loading(),
              ),
            ],
            child: Consumer(
              builder: (context, ref, _) {
                container = ProviderScope.containerOf(context);
                return MaterialApp(
                  theme: ThemeData(platform: TargetPlatform.android),
                  home: const Scaffold(body: DashboardPage()),
                );
              },
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 600));

        await tester.scrollUntilVisible(
          find.text('Quick Action Center'),
          200,
          scrollable: find.byType(Scrollable),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        expect(find.text('Quick Action Center'), findsOneWidget);
        expect(find.text('1-CLICK ACCESS'), findsNothing);
        expect(find.text('Manage'), findsOneWidget);

        // First 8 items visible by default in 4x2 grid
        expect(find.text('New Invoice'), findsOneWidget);
        expect(find.text('Sales Orders'), findsOneWidget);
        expect(find.text('Add Customer'), findsOneWidget);

        // 9th+ items collapsed until expanded
        expect(find.text('New Purchase PO'), findsNothing);
        final showAllFinder = find.textContaining('Show all ');
        expect(showAllFinder, findsOneWidget);

        // Expand
        await tester.ensureVisible(showAllFinder);
        await tester.tap(showAllFinder);
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('New Purchase PO'), findsOneWidget);
        expect(find.text('Show less'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Collapse back
        await tester.ensureVisible(find.text('Show less'));
        await tester.tap(find.text('Show less'));
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('New Purchase PO'), findsNothing);
        expect(find.textContaining('Show all '), findsOneWidget);

        // Scroll back up to tap shortcut and verify navigation
        await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.text('Sales Orders'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          container.read(navigationProvider).currentRoute,
          AppRoute.sales,
        );
      },
    );

    testWidgets(
      'Narrow Mobile (320x640): 3-column tile grid with zero overflow and no 1-CLICK ACCESS',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentSubscriptionLimitsProvider.overrideWithValue(
                const AsyncValue.loading(),
              ),
            ],
            child: MaterialApp(
              theme: ThemeData(platform: TargetPlatform.android),
              home: const Scaffold(body: DashboardPage()),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 600));

        await tester.scrollUntilVisible(
          find.text('Quick Action Center'),
          200,
          scrollable: find.byType(Scrollable),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        expect(find.text('Quick Action Center'), findsOneWidget);
        expect(find.text('1-CLICK ACCESS'), findsNothing);
        expect(find.text('Manage'), findsOneWidget);
        expect(find.text('New Invoice'), findsOneWidget);
        // 7th item ('Suppliers') is collapsed in 3x2 grid
        expect(find.text('Suppliers'), findsNothing);
        expect(find.textContaining('Show all '), findsOneWidget);
      },
    );

    testWidgets(
      'Desktop (1200x800): Preserves BentoActionCard layout and removes 1-CLICK ACCESS',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: ThemeData(platform: TargetPlatform.macOS),
              home: const Scaffold(body: DashboardPage()),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 600));

        expect(tester.takeException(), isNull);
        expect(find.text('Quick Action Center'), findsOneWidget);
        expect(find.text('1-CLICK ACCESS'), findsNothing);
        expect(find.text('+ Manage Shortcuts'), findsOneWidget);
        expect(find.byType(BentoActionCard), findsWidgets);
      },
    );
  });

  group('Customize Dashboard Layout - All Platforms', () {
    testWidgets(
      'Mobile (360x780): Customise button opens CustomizeDashboardLayoutDialog, toggles & hides all modules',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentSubscriptionLimitsProvider.overrideWithValue(
                const AsyncValue.loading(),
              ),
            ],
            child: MaterialApp(
              theme: ThemeData(platform: TargetPlatform.android),
              home: const Scaffold(body: DashboardPage()),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 600));

        // Tap Customise button in Business Overview
        await tester.tap(find.text('Customise'));
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
        expect(find.byType(CustomizeDashboardLayoutDialog), findsOneWidget);
        expect(find.text('Customize Dashboard Layout'), findsOneWidget);
        expect(find.text('5 of 5 modules active'), findsOneWidget);

        // Hide all 5 modules
        for (int i = 0; i < 5; i++) {
          final visibleButtons = find.text('Visible');
          await tester.ensureVisible(visibleButtons.first);
          await tester.tap(visibleButtons.first);
          await tester.pump(const Duration(milliseconds: 100));
        }

        expect(find.text('0 of 5 modules active'), findsOneWidget);

        // Save Layout
        await tester.tap(find.text('Save Layout'));
        await tester.pump(const Duration(milliseconds: 600));

        expect(find.text('No Modules Visible'), findsOneWidget);
        expect(find.text('Customize Dashboard'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Re-open via empty state CTA & Reset Defaults
        await tester.tap(find.text('Customize Dashboard'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Reset Defaults'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('5 of 5 modules active'), findsOneWidget);
        await tester.tap(find.text('Save Layout'));
        await tester.pump(const Duration(seconds: 1));

        expect(find.text('No Modules Visible'), findsNothing);
        expect(find.text('Sales Revenue'), findsOneWidget);
        await tester.pump(const Duration(seconds: 1));
      },
    );

    testWidgets(
      'Narrow Mobile (320x640): CustomizeDashboardLayoutDialog renders with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: Scaffold(body: CustomizeDashboardLayoutDialog()),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        expect(find.text('Customize Dashboard Layout'), findsOneWidget);
        expect(find.text('Save Layout'), findsOneWidget);
      },
    );
  });
}
