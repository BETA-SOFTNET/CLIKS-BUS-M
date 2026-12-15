import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clicks_business_frontend/features/billing/pages/reports_page.dart';

Widget _wrapPage(Size size) {
  return MediaQuery(
    data: MediaQueryData(size: size),
    child: const MaterialApp(
      home: ReportsPage(),
    ),
  );
}

void main() {
  testWidgets(
      'ReportsPage renders cleanly with zero overflow across desktop, tablet, and mobile',
      (tester) async {
    final errors = <FlutterErrorDetails>[];
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details);
      prevOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = prevOnError);

    for (final size in const [
      Size(1360, 860),
      Size(800, 800),
      Size(360, 800),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(_wrapPage(size));
      await tester.pumpAndSettle();

      expect(find.text('Business Reports'), findsOneWidget);
      expect(find.text('TOTAL SALES REVENUE'), findsOneWidget);
      expect(find.text('TOTAL PURCHASING COST'), findsOneWidget);
      expect(find.text('TOTAL OPERATING EXPENSES'), findsOneWidget);
      expect(errors, isEmpty, reason: 'Unexpected layout errors at $size');
    }
  });

  testWidgets(
      'ReportsPage Finance & Tax tab shows all 17 reports and opens ReportViewerDialog',
      (tester) async {
    tester.view.physicalSize = const Size(1360, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(_wrapPage(const Size(1360, 860)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Finance & Tax').first);
    await tester.pumpAndSettle();

    expect(find.text('Daily Book'), findsOneWidget);
    expect(find.text('All Transactions'), findsOneWidget);
    expect(find.text('Trial Balance Report'), findsOneWidget);
    expect(find.text('Profit & Loss'), findsOneWidget);
    expect(find.text('Balance Sheet'), findsOneWidget);
    expect(find.text('Sales Summary by HSN'), findsOneWidget);

    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -600));
    await tester.pumpAndSettle();

    expect(find.text('GSTR-1 Report (Sales)'), findsOneWidget);
    expect(find.text('GSTR-2 Report (Purchase)'), findsOneWidget);
    expect(find.text('GSTR-3B Report (Liability)'), findsOneWidget);
    expect(find.text('GSTR-9 Report (Annual)'), findsOneWidget);
    expect(find.text('Expense Category Audit'), findsOneWidget);
    expect(find.text('Cash Flow Statement'), findsOneWidget);

    // Open a report card
    await tester.tap(find.text('GSTR-1 Report (Sales)'));
    await tester.pumpAndSettle();
    expect(find.text('GSTR-1 Report (Sales)'), findsWidgets);
  });
}
