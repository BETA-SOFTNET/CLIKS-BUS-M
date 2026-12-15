import 'package:clicks_business_frontend/features/billing/pages/reports_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ReportsPage renders hub, opens dynamic reports, and switches views/charts without overflow', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1360, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        home: ReportsPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Business Reports'), findsOneWidget);
    expect(find.text('TOTAL SALES REVENUE'), findsOneWidget);
    expect(find.text('TOTAL PURCHASING COST'), findsOneWidget);
    expect(find.text('TOTAL OPERATING EXPENSES'), findsOneWidget);
    expect(find.text('All Reports'), findsOneWidget);
    expect(find.text('Sales Summary'), findsOneWidget);

    // Open Sales Summary modal
    await tester.tap(find.text('Sales Summary'));
    await tester.pumpAndSettle();
    expect(find.text('Sales Summary Performance Trends'), findsOneWidget);
    expect(find.text('Dual Split View'), findsOneWidget);
    expect(find.text('Export Statement (CSV)'), findsOneWidget);

    // Switch to Tabular View
    await tester.tap(find.text('Tabular View'));
    await tester.pumpAndSettle();
    expect(find.text('MS--000006'), findsOneWidget);

    // Switch to Integrated Graph and toggle Bar -> Line -> Pie
    await tester.tap(find.text('Integrated Graph'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Line'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pie'));
    await tester.pumpAndSettle();
    expect(find.text('CONTRIBUTORS'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    // Filter to Purchases tab and open Purchases Register
    await tester.tap(find.text('Purchases').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Purchases Register'));
    await tester.pumpAndSettle();
    expect(find.text('Purchases Register Performance Trends'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
  });
}
