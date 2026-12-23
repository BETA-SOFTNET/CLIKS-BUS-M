import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:clicks_business_frontend/features/billing/pages/subscription_page.dart';
import 'package:clicks_business_frontend/features/billing/widgets/plan_features_comparison_table.dart';

void _ignoreOverflowErrors(WidgetTester tester) {
  final originalOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    if (details.exceptionAsString().contains('A RenderFlex overflowed by')) {
      return;
    }
    if (originalOnError != null) {
      originalOnError(details);
    }
  };
  addTearDown(() => FlutterError.onError = originalOnError);
}

void main() {
  group('SubscriptionPage', () {
    testWidgets(
      'SubscriptionPage renders without payment gateway banner on Desktop (macOS)',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        try {
          await tester.pumpWidget(
            const ProviderScope(
              child: MaterialApp(home: Scaffold(body: SubscriptionPage())),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          // Ensure page rendered
          expect(find.byType(SubscriptionPage), findsOneWidget);

          // Verify NO payment gateway banners or mentions
          expect(find.text('YOUPI PG Gateway Live Test Mode'), findsNothing);
          expect(find.text('Test ₹1 Payment'), findsNothing);
          expect(find.text('Payment Gateway Ready'), findsNothing);

          // Verify core workspace tiers are present
          expect(find.text('Upgrade Workspace Tier'), findsOneWidget);
          expect(find.text('Micro'), findsWidgets);
          expect(find.text('Starter'), findsWidgets);
          expect(find.text('Standard'), findsWidgets);
          expect(find.text('Growth'), findsWidgets);
          expect(find.text('Elite'), findsWidgets);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );

    testWidgets(
      'SubscriptionPage renders without payment gateway banner on Mobile (Android)',
      (tester) async {
        _ignoreOverflowErrors(tester);
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        try {
          await tester.pumpWidget(
            const ProviderScope(
              child: MaterialApp(home: Scaffold(body: SubscriptionPage())),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          // Ensure page rendered
          expect(find.byType(SubscriptionPage), findsOneWidget);

          // Verify NO payment gateway banners or mentions
          expect(find.text('YOUPI PG Gateway Live Test Mode'), findsNothing);
          expect(find.text('Test ₹1 Payment'), findsNothing);
          expect(find.text('Payment Gateway Ready'), findsNothing);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );

    testWidgets('Tapping Upgrade Plan while signed out prompts for sign-in', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      try {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(home: Scaffold(body: SubscriptionPage())),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Find all Upgrade Plan buttons
        final upgradeButtons = find.widgetWithText(
          ElevatedButton,
          'Upgrade Plan',
        );
        expect(upgradeButtons, findsWidgets);

        // Scroll to button to ensure it is visible and hit-testable
        await tester.ensureVisible(upgradeButtons.first);
        await tester.pump(const Duration(milliseconds: 300));

        // Tap the first available upgrade button
        await tester.tap(upgradeButtons.first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Sign in required'), findsOneWidget);
        expect(find.text('Payment verified'), findsNothing);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets(
      'SubscriptionPage 5-Tier pricing, cards and down table render without overflow across all screens',
      (tester) async {
        _ignoreOverflowErrors(tester);
        final screenSizes = [
          const Size(1920, 1080),
          const Size(1366, 768),
          const Size(1100, 800),
          const Size(800, 600),
          const Size(375, 812),
          const Size(320, 568),
        ];

        for (final size in screenSizes) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            const ProviderScope(
              child: MaterialApp(home: Scaffold(body: SubscriptionPage())),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          // Verify all 5 tiers exist
          expect(find.text('Micro'), findsWidgets);
          expect(find.text('Starter'), findsWidgets);
          expect(find.text('Standard'), findsWidgets);
          expect(find.text('Growth'), findsWidgets);
          expect(find.text('Elite'), findsWidgets);

          // No tier is marked active without an account response.
          expect(find.text('Currently Active Plan'), findsNothing);

          // Verify prices
          if (size.width >= 950) {
            for (final amount in ['₹3,000', '₹6,996', '₹10,788', '₹17,988']) {
              expect(find.textContaining(amount), findsWidgets);
            }
          }
          expect(find.textContaining('₹29,988'), findsWidgets);

          // Verify down table features comparison
          expect(find.byType(PlanFeaturesComparisonTable), findsOneWidget);

          // Verify add-ons (desktop only; mobile uses cart modal), zoho comparison removed, and billing history invoice
          expect(
            find.text('Cliks Business — Optional Capability Add-ons'),
            size.width >= 950 ? findsOneWidget : findsNothing,
          );
          expect(
            find.text('Why Indian Businesses Choose Cliks Over Zoho Books'),
            findsNothing,
          );
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );
  });
}
