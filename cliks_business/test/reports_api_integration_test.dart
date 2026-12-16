import 'dart:async';
import 'dart:convert';

import 'package:clicks_business_frontend/features/billing/reports/models/reports_models.dart';
import 'package:clicks_business_frontend/features/billing/reports/providers/reports_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/reports/services/reports_api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('ReportsApiService - all 17 endpoints & headers', () {
    test('all 17 documented endpoints send required headers and parse responses',
        () async {
      final recorded = <({String method, String path, Map<String, String> headers})>[];

      final client = MockClient((request) async {
        recorded.add((
          method: request.method,
          path: request.url.path,
          headers: request.headers,
        ));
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
        if (path.endsWith('/reports/profit-loss')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'revenue': 1129432,
                'cogs': 650000,
                'gross_profit': 479432,
                'expenses': 52562,
                'net_profit': 426870,
              },
            }),
            200,
          );
        }
        if (path.endsWith('/accounting/balance-sheet')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'assets': {'cash_in_hand': 50000, 'receivables': 120000},
                'liabilities': {'payables': 45000},
                'equity': 125000,
              },
            }),
            200,
          );
        }
        if (path.endsWith('/reports/sales-by-customer')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'customer_name': 'Rama Traders', 'total_sales': 12000}
              ],
            }),
            200,
          );
        }
        if (path.endsWith('/reports/sales-by-product')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'product_name': 'Water Can 20L',
                  'qty_sold': 120,
                  'total_sales': 12000
                }
              ],
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final api = ReportsApiService(
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        client: client,
        tokenResolver: (_) async => 'jwt-reports-token',
      );

      final summary = await api.getDashboardSummary(
        accountEmail: 'owner@biz.com',
        branchId: 'branch-1',
      );
      expect(summary.totalSales, 1129432);
      expect(summary.totalPurchases, 491116);
      expect(summary.totalExpenses, 52562);

      await api.getSalesReport('2026-12-01', '2026-12-15', branchId: 'branch-1');
      final party = await api.getPartyWiseSales('2026-12-01', '2026-12-15',
          branchId: 'branch-1');
      expect(party.single['customer_name'], 'Rama Traders');

      final items = await api.getItemWiseSales('2026-12-01', '2026-12-15',
          branchId: 'branch-1');
      expect(items.single['product_name'], 'Water Can 20L');

      await api.getInvoices(branchId: 'branch-1');
      await api.getPurchases(branchId: 'branch-1');
      await api.getPendingPurchases(branchId: 'branch-1');
      await api.getSupplierPurchaseReport(branchId: 'branch-1');
      await api.getStockMovement(branchId: 'branch-1');
      await api.getStockSummary(branchId: 'branch-1');
      await api.getProducts(branchId: 'branch-1');
      await api.getWarehouses(branchId: 'branch-1');

      final pl = await api.getProfitLoss('2026-12-01', '2026-12-15',
          branchId: 'branch-1');
      expect(pl['net_profit'], 426870);

      final bs = await api.getBalanceSheet(branchId: 'branch-1');
      expect((bs['assets'] as Map)['cash_in_hand'], 50000);

      await api.getGSTInvoices(branchId: 'branch-1');
      await api.getGSTReconciliations(branchId: 'branch-1');
      await api.getPaymentReports(branchId: 'branch-1');

      expect(recorded, hasLength(17));
      for (final req in recorded) {
        expect(req.headers['Authorization'], 'Bearer jwt-reports-token');
        expect(req.headers['Content-Type'], 'application/json');
        expect(req.headers['Accept'], 'application/json');
        expect(req.headers['x-branch-id'], 'branch-1');
      }
    });
  });

  group('formatReportInr & numeric safety', () {
    test('formats Indian currency without scientific notation and handles null/NaN/Infinity',
        () {
      expect(formatReportInr(1129432), '₹11,29,432');
      expect(formatReportInr(null), '—');
      expect(formatReportInr(double.nan), '—');
      expect(formatReportInr(double.infinity), '—');
      expect(formatReportInr(1e20, compact: false).contains('e+'), isFalse);
    });
  });

  group('ReportsStateNotifier isolation & Bill-wise Profit COGS check', () {
    test('discards stale in-flight summary responses after resetForContext',
        () async {
      final acctACompleter = Completer<http.Response>();
      var callCount = 0;

      final client = MockClient((_) async {
        callCount++;
        if (callCount == 1) return acctACompleter.future;
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'total_sales': 5000, 'total_purchases': 2000, 'total_expenses': 300},
          }),
          200,
        );
      });

      final api = ReportsApiService(
        client: client,
        tokenResolver: (_) async => 'tok',
      );
      final notifier = ReportsStateNotifier(
        api: api,
        accountKey: 'acctA@biz.com',
        branchScope: 'branch-A',
      );

      final futureA = notifier.loadDashboardSummary();
      notifier.resetForContext(
        accountKey: 'acctB@biz.com',
        branchScope: 'branch-B',
      );
      expect(notifier.state.summary.totalSales, isNull);

      await notifier.loadDashboardSummary();
      expect(notifier.state.summary.totalSales, 5000);

      acctACompleter.complete(
        http.Response(
          jsonEncode({
            'success': true,
            'data': {'total_sales': 999999, 'total_purchases': 0, 'total_expenses': 0},
          }),
          200,
        ),
      );
      await futureA;
      expect(notifier.state.summary.totalSales, 5000);
    });

    test('Bill-wise Profit marks profit unavailable when COGS is missing from invoices',
        () async {
      final api = ReportsApiService(
        client: MockClient((_) async => http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'invoice_number': 'INV-1',
                    'customer_name': 'Rama Traders',
                    'invoice_date': '2026-12-10',
                    'grand_total': 12000,
                  }
                ],
              }),
              200,
            )),
        tokenResolver: (_) async => 'tok',
      );
      final notifier = ReportsStateNotifier(
        api: api,
        accountKey: 'a@b.com',
        branchScope: 'All Showrooms',
      );

      final ds = await notifier.fetchReportDataset(
        title: 'Bill-wise Profit',
        subtitle: 'Margin',
        category: 'Sales & Revenue',
        icon: Icons.trending_up,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 15),
      );

      expect(ds.columns.last, 'INVOICE TOTAL');
      expect(ds.summaryMetrics['Bill-wise Profit'],
          'Unavailable (no per-invoice COGS)');
    });
  });
}
