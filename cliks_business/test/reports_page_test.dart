import 'dart:convert';

import 'package:clicks_business_frontend/features/billing/pages/reports_page.dart';
import 'package:clicks_business_frontend/features/billing/reports/providers/reports_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/reports/services/reports_api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

ReportsApiService _buildMockReportsApi() {
  return ReportsApiService(
    tokenResolver: (_) async => 'test-jwt',
    client: MockClient((request) async {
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
      if (path.endsWith('/reports/sales')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'invoice_number': 'MS--000006',
                'customer_name': 'Walk-in Customer',
                'date': '2026-12-14',
                'total_amount': 1850,
              }
            ],
          }),
          200,
        );
      }
      if (path.endsWith('/purchases')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'po_number': 'PO-2026-014',
                'supplier_name': 'Apex Distributors',
                'purchase_date': '2026-12-13',
                'total_amount': 84500,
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

void main() {
  testWidgets(
      'ReportsPage renders live API summary, opens dynamic reports, and switches views/charts without overflow',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1360, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          reportsApiServiceProvider.overrideWithValue(_buildMockReportsApi()),
        ],
        child: const MaterialApp(
          home: ReportsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Business Reports'), findsOneWidget);
    expect(find.text('TOTAL SALES REVENUE'), findsOneWidget);
    expect(find.text('₹11,29,432'), findsOneWidget);
    expect(find.text('TOTAL PURCHASING COST'), findsOneWidget);
    expect(find.text('₹4,91,116'), findsOneWidget);
    expect(find.text('TOTAL OPERATING EXPENSES'), findsOneWidget);
    expect(find.text('₹52,562'), findsOneWidget);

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
    expect(find.text('PO-2026-014'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
  });
}
