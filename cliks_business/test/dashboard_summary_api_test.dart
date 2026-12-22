import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:clicks_business_frontend/features/billing/reports/models/reports_models.dart';
import 'package:clicks_business_frontend/features/billing/reports/services/reports_api_service.dart';

void main() {
  test('ReportsDashboardSummary parses full dashboard-summary response with breakdown & monthly_sales', () {
    final json = <String, dynamic>{
      'total_sales': 5000,
      'total_purchases': 0,
      'total_expenses': 0,
      'net_profit': 5000,
      'operational_expenses': 0,
      'active_period': 'custom',
      'period_label': '2026-11-30 to 2026-12-21',
      'fy_label': 'FY 2026-27',
      'breakdown': {
        'today': {'sales': 0, 'purchases': 0, 'expenses': 0, 'net_profit': 0, 'label': 'Today'},
        'this_week': {'sales': 0, 'purchases': 0, 'expenses': 0, 'net_profit': 0, 'label': 'This Week'},
        'this_month': {'sales': 5000, 'purchases': 0, 'expenses': 0, 'net_profit': 5000, 'label': 'This Month'},
        'financial_year': {'sales': 5000, 'purchases': 0, 'expenses': 0, 'net_profit': 5000, 'label': 'FY 2026-27'},
        'all_time': {'sales': 5000, 'purchases': 0, 'expenses': 0, 'net_profit': 5000, 'label': 'All-Time'},
        'custom': {'sales': 5000, 'purchases': 0, 'expenses': 0, 'net_profit': 5000, 'label': '2026-11-30 to 2026-12-21'},
      },
      'monthly_sales': [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5000],
    };

    final summary = ReportsDashboardSummary.fromJson(json);
    expect(summary.hasData, isTrue);
    expect(summary.totalSales, 5000);
    expect(summary.totalPurchases, 0);
    expect(summary.totalExpenses, 0);
    expect(summary.netProfit, 5000);
    expect(summary.activePeriod, 'custom');
    expect(summary.breakdown['today']?.sales, 0);
    expect(summary.breakdown['this_month']?.sales, 5000);
    expect(summary.breakdown['financial_year']?.sales, 5000);
    expect(summary.breakdown['all_time']?.sales, 5000);
    expect(summary.breakdown['custom']?.sales, 5000);
    expect(summary.monthlySales.length, 12);
    expect(summary.monthlySales.last, 5000);
  });

  test('ReportsApiService.getDashboardSummary sends period, from_date, and to_date query params', () async {
    Uri? capturedUri;
    final mockClient = MockClient((req) async {
      capturedUri = req.url;
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'total_sales': 5000,
            'total_purchases': 0,
            'total_expenses': 0,
            'net_profit': 5000,
            'active_period': 'custom',
            'breakdown': {
              'today': {'sales': 0, 'purchases': 0, 'expenses': 0, 'net_profit': 0, 'label': 'Today'},
              'this_month': {'sales': 5000, 'purchases': 0, 'expenses': 0, 'net_profit': 5000, 'label': 'This Month'},
              'financial_year': {'sales': 5000, 'purchases': 0, 'expenses': 0, 'net_profit': 5000, 'label': 'FY 2026-27'},
              'all_time': {'sales': 5000, 'purchases': 0, 'expenses': 0, 'net_profit': 5000, 'label': 'All-Time'},
              'custom': {'sales': 5000, 'purchases': 0, 'expenses': 0, 'net_profit': 5000, 'label': '2026-11-30 to 2026-12-21'},
            },
          },
        }),
        200,
      );
    });

    final service = ReportsApiService(
      client: mockClient,
      tokenResolver: (_) async => 'eyJhbGciOiJIUzI1NiJ9.eyJlbWFpbCI6InRlc3RAYm54bWFpbC5jb20ifQ.sig',
    );

    final summary = await service.getDashboardSummary(
      period: 'custom',
      fromDate: '2026-11-30',
      toDate: '2026-12-21',
    );

    expect(capturedUri?.path, endsWith('/reports/dashboard-summary'));
    expect(capturedUri?.queryParameters['period'], 'custom');
    expect(capturedUri?.queryParameters['from_date'], '2026-11-30');
    expect(capturedUri?.queryParameters['to_date'], '2026-12-21');
    expect(summary.totalSales, 5000);
    expect(summary.breakdown['financial_year']?.sales, 5000);
  });

  test('ReportsApiService.getTopProducts calls /products/reports/top-products and returns items', () async {
    Uri? capturedUri;
    final mockClient = MockClient((req) async {
      capturedUri = req.url;
      return http.Response(
        jsonEncode({
          'success': true,
          'data': [
            {
              'name': 'erwfer',
              'product_id': 3,
              'sku': 'N/A',
              'category': 'Electronics',
              'stock_quantity': 998,
              'unit': 'pcs',
              'sold': 0,
              'total_sales': 0,
              'invoice_count': 2,
              'avg_price': 0,
            },
            {
              'name': 'erwfe',
              'product_id': 4,
              'sku': 'N/A',
              'category': 'Electronics',
              'stock_quantity': 903,
              'unit': 'PCS',
              'sold': 0,
              'total_sales': 0,
              'invoice_count': 1,
              'avg_price': 0,
            },
          ],
          'message': 'Top products fetched successfully',
        }),
        200,
      );
    });

    final service = ReportsApiService(
      client: mockClient,
      tokenResolver: (_) async => 'eyJhbGciOiJIUzI1NiJ9.eyJlbWFpbCI6InRlc3RAYm54bWFpbC5jb20ifQ.sig',
    );

    final items = await service.getTopProducts(period: 'financial_year');
    expect(capturedUri?.path, endsWith('/products/reports/top-products'));
    expect(capturedUri?.queryParameters['period'], 'financial_year');
    expect(items.length, 2);
    expect(items.first['name'], 'erwfer');
    expect(items.first['product_id'], 3);
  });
}
