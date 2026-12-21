import 'dart:convert';

import 'package:clicks_business_frontend/features/billing/pages/reports_page.dart';
import 'package:clicks_business_frontend/features/billing/reports/providers/reports_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/reports/services/reports_api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

ReportsApiService _buildMockApi({bool forceError = false}) {
  return ReportsApiService(
    tokenResolver: (_) async => 'test-jwt',
    client: MockClient((request) async {
      if (forceError) {
        return http.Response(
          jsonEncode({'success': false, 'message': 'Summary service down'}),
          500,
        );
      }
      final path = request.url.path;
      if (path.endsWith('/reports/dashboard-summary')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'total_sales': 1129432,
              'total_purchases': 491116,
              'total_expenses': 52562,
            },
          }),
          200,
        );
      }
      if (path.endsWith('/gst/invoices') || path.endsWith('/billing/invoices')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'invoice_number': 'GST-001',
                'customer_name': 'Rama Traders',
                'invoice_date': '2026-12-10',
                'total_tax': 1800,
              }
            ],
          }),
          200,
        );
      }
      return http.Response(jsonEncode({'success': true, 'data': []}), 200);
    }),
  );
}

Widget _wrapPage(Size size, ReportsApiService api) {
  return ProviderScope(
    overrides: [
      reportsApiServiceProvider.overrideWithValue(api),
    ],
    child: MediaQuery(
      data: MediaQueryData(size: size),
      child: const MaterialApp(
        home: ReportsPage(),
      ),
    ),
  );
}

void main() {
  testWidgets(
      'ReportsPage renders cleanly with zero overflow across all 9 desktop, tablet, and mobile viewports',
      (tester) async {
    final errors = <FlutterErrorDetails>[];
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details);
      prevOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = prevOnError);

    final api = _buildMockApi();

    for (final size in const [
      Size(1920, 1080),
      Size(1440, 900),
      Size(1366, 768),
      Size(1280, 720),
      Size(1024, 768),
      Size(768, 1024),
      Size(430, 932),
      Size(390, 844),
      Size(360, 800),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(_wrapPage(size, api));
      await tester.pumpAndSettle();

      expect(find.text('Business Reports'), findsOneWidget);
      expect(find.text('TOTAL SALES REVENUE'), findsOneWidget);
      expect(find.text('TOTAL PURCHASING COST'), findsOneWidget);
      expect(find.text('TOTAL OPERATING EXPENSES'), findsOneWidget);
      expect(
        errors.where((e) => e.toString().contains('overflowed')),
        isEmpty,
        reason: 'Unexpected overflow at $size',
      );
    }
  });

  testWidgets('ReportsPage shows API error banner with Retry', (tester) async {
    tester.view.physicalSize = const Size(1360, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      _wrapPage(const Size(1360, 860), _buildMockApi(forceError: true)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Summary service down'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets(
      'ReportsPage Finance & Tax tab shows reports and opens ReportViewerDialog with GST data',
      (tester) async {
    tester.view.physicalSize = const Size(1360, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(_wrapPage(const Size(1360, 860), _buildMockApi()));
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

    // Open a report card
    await tester.tap(find.text('GSTR-1 Report (Sales)'));
    await tester.pumpAndSettle();
    expect(find.text('GST-001'), findsOneWidget);
  });
}
