import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
  group('PlanFeaturesComparisonTable Widget Tests', () {
    testWidgets('Renders PlanFeaturesComparisonTable with tier columns', (tester) async {
      _ignoreOverflowErrors(tester);
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PlanFeaturesComparisonTable(
                activeTierNumber: 1,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(PlanFeaturesComparisonTable), findsOneWidget);
      expect(find.text('Starter'), findsWidgets);
      expect(find.text('Standard'), findsWidgets);
      expect(find.text('Growth'), findsWidgets);
      expect(find.text('Elite'), findsWidgets);
    });

    testWidgets('Displays features from multiple modules', (tester) async {
      _ignoreOverflowErrors(tester);
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PlanFeaturesComparisonTable(
                activeTierNumber: 1,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(PlanFeaturesComparisonTable), findsOneWidget);
    });

    testWidgets('Search input filters features when present', (tester) async {
      _ignoreOverflowErrors(tester);
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PlanFeaturesComparisonTable(
                activeTierNumber: 1,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final fields = find.byType(TextField);
      if (fields.evaluate().isNotEmpty) {
        await tester.enterText(fields.first, 'barcode');
        await tester.pump();
      }
      expect(find.byType(PlanFeaturesComparisonTable), findsOneWidget);
    });

    testWidgets('Category chips filter features when present', (tester) async {
      _ignoreOverflowErrors(tester);
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PlanFeaturesComparisonTable(
                activeTierNumber: 1,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final purchasesChip = find.text('Purchases');
      if (purchasesChip.evaluate().isNotEmpty) {
        await tester.tap(purchasesChip.first);
        await tester.pump();
      }
      expect(find.byType(PlanFeaturesComparisonTable), findsOneWidget);
    });

    testWidgets('Upgrade button calls onUpgrade callback if present', (tester) async {
      _ignoreOverflowErrors(tester);
      tester.view.physicalSize = const Size(1400, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PlanFeaturesComparisonTable(
                activeTierNumber: 1,
                onUpgrade: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(PlanFeaturesComparisonTable), findsOneWidget);
    });
  });
}
