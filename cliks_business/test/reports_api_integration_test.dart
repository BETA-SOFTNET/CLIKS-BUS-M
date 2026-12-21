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

    test('Discount Report, Sales Forecasting, Item-wise Discount, and Sales Returns Analysis use live APIs',
        () async {
      final api = ReportsApiService(
        client: MockClient((req) async {
          final path = req.url.path;
          if (path.endsWith('/reports/sales')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'order_number': 'POS-000003',
                    'customer': 'Walk-in Customer',
                    'date': '2026-12-21T11:58:11.767Z',
                    'grand_total': 0,
                    'discount_amount': 0,
                  },
                  {
                    'order_number': 'INV-000001',
                    'customer': 'rgbt',
                    'date': '2026-12-19T09:37:42.543Z',
                    'grand_total': 5000,
                    'discount_amount': 0,
                  },
                ],
              }),
              200,
            );
          }
          if (path.endsWith('/reports/sales-by-product')) {
            return http.Response(
              jsonEncode({'success': false, 'message': 'Internal Server Error'}),
              500,
            );
          }
          if (path.endsWith('/returns')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 4,
                    'return_number': 'CLM-000002',
                    'return_type': 'warranty',
                    'return_date': '2026-12-21T09:04:06.404Z',
                    'refund_amount': '34',
                    'reason_code': 'Warranty Period: 2 Years',
                  },
                  {
                    'id': 2,
                    'return_number': 'CN-000002',
                    'return_type': 'sales',
                    'return_date': '2026-12-21T05:12:25.839Z',
                    'refund_amount': '5000',
                    'reason_code': null,
                    'claim_type': null,
                  },
                ],
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
        tokenResolver: (_) async => 'tok',
      );
      final notifier = ReportsStateNotifier(
        api: api,
        accountKey: 'a@b.com',
        branchScope: 'All Showrooms',
      );

      final discountDs = await notifier.fetchReportDataset(
        title: 'Discount Report',
        subtitle: 'Discounts',
        category: 'Sales & Revenue',
        icon: Icons.currency_rupee,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(discountDs.rows.length, 2);
      expect(discountDs.rows[0].col1, 'POS-000003');
      expect(discountDs.rows[1].col1, 'INV-000001');
      expect(discountDs.rows[1].col2, '₹5,000');

      final forecastDs = await notifier.fetchReportDataset(
        title: 'Sales Forecasting',
        subtitle: 'Forecast',
        category: 'Sales & Revenue',
        icon: Icons.show_chart,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(forecastDs.rows.length, 1);
      expect(forecastDs.rows.first.col1, '2026');
      expect(forecastDs.rows.first.amount, 5000);

      await expectLater(
        notifier.fetchReportDataset(
          title: 'Item-wise Discount',
          subtitle: 'Item Discount',
          category: 'Sales & Revenue',
          icon: Icons.pie_chart,
          fromDate: DateTime(2026, 12, 1),
          toDate: DateTime(2026, 12, 21),
        ),
        throwsA(isA<ReportsApiException>()),
      );

      final returnsDs = await notifier.fetchReportDataset(
        title: 'Sales Returns Analysis',
        subtitle: 'Returns',
        category: 'Sales & Revenue',
        icon: Icons.arrow_downward,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(returnsDs.rows.length, 2);
      expect(returnsDs.rows[0].col1, 'CLM-000002');
      expect(returnsDs.rows[0].amount, 34);
      expect(returnsDs.rows[1].col1, 'CN-000002');
      expect(returnsDs.rows[1].col2, 'sales');
      expect(returnsDs.rows[1].amount, 5000);
    });

    test('Vendor-wise Procurement, Sales/Purchases by Category, and Stock Summary use live APIs',
        () async {
      final calledPaths = <String>[];
      final api = ReportsApiService(
        client: MockClient((req) async {
          calledPaths.add(req.url.path);
          final path = req.url.path;
          if (path.endsWith('/purchases/reports/supplier')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [],
                'message': 'Supplier report loaded successfully',
              }),
              200,
            );
          }
          if (path.endsWith('/products')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {'id': 7, 'name': 'erwfe', 'sku': 'SKU-8918', 'category': 'Electronics', 'quantity': '45'},
                  {'id': 4, 'name': 'erwfe', 'sku': null, 'category': 'Electronics', 'quantity': '903'},
                ],
              }),
              200,
            );
          }
          if (path.endsWith('/reports/sales')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {'order_number': 'INV-000001', 'grand_total': 5000},
                ],
              }),
              200,
            );
          }
          if (path.endsWith('/purchases')) {
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }
          if (path.endsWith('/stock')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {'id': 5, 'name': 'erwfe', 'sku': 'SKU-8920', 'quantity': '44', 'unit_price': '34', 'value': 1496},
                  {'id': 3, 'name': 'erwfer', 'sku': null, 'quantity': '998', 'unit_price': '34', 'value': 33932},
                ],
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
        tokenResolver: (_) async => 'tok',
      );
      final notifier = ReportsStateNotifier(
        api: api,
        accountKey: 'a@b.com',
        branchScope: 'All Showrooms',
      );

      final vendorDs = await notifier.fetchReportDataset(
        title: 'Vendor-wise Procurement',
        subtitle: 'Vendor',
        category: 'Purchases',
        icon: Icons.store,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(vendorDs.rows, isEmpty);
      expect(calledPaths, contains('/api/v1/purchases/reports/supplier'));

      final categoryDs = await notifier.fetchReportDataset(
        title: 'Sales/Purchases by Category',
        subtitle: 'Category',
        category: 'Purchases',
        icon: Icons.category,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(categoryDs.rows.length, 2);
      expect(categoryDs.rows.map((r) => r.col1), containsAll(['Electronics', 'General']));
      final generalRow = categoryDs.rows.firstWhere((r) => r.col1 == 'General');
      expect(generalRow.amount, 5000);

      final stockDs = await notifier.fetchReportDataset(
        title: 'Stock Summary',
        subtitle: 'Stock',
        category: 'Stock & Inventory',
        icon: Icons.inventory,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(stockDs.rows.length, 2);
      expect(calledPaths, contains('/api/v1/stock'));
    });

    test('Stock Movement and Warehouse Capacity parse live API payloads',
        () async {
      final api = ReportsApiService(
        client: MockClient((req) async {
          final path = req.url.path;
          if (path.endsWith('/reports/stock-movement')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 3,
                    'stock_id': 5,
                    'type': 'out',
                    'quantity': '1',
                    'date': '2026-12-21T11:58:11.767Z',
                    'product_name': 'erwfe',
                    'sku': 'SKU-8920',
                  },
                ],
              }),
              200,
            );
          }
          if (path.endsWith('/warehouses')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 3,
                    'name': 'GENERAL',
                    'location': 'Main Storage Facility',
                    'capacity_utilization': '45%',
                    'total_capacity': 10000,
                    'total_quantity': '4544',
                  },
                  {
                    'id': 4,
                    'name': 'TRl',
                    'location': null,
                    'capacity_utilization': '0%',
                    'total_capacity': 10000,
                    'total_quantity': '00',
                  },
                ],
              }),
              200,
            );
          }
          if (path.endsWith('/products')) {
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }
          return http.Response('{}', 404);
        }),
        tokenResolver: (_) async => 'tok',
      );
      final notifier = ReportsStateNotifier(
        api: api,
        accountKey: 'a@b.com',
        branchScope: 'All Showrooms',
      );

      final moveDs = await notifier.fetchReportDataset(
        title: 'Stock Movement',
        subtitle: 'History',
        category: 'Stock & Inventory',
        icon: Icons.swap_horiz,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(moveDs.rows.length, 1);
      expect(moveDs.rows.first.col1, 'erwfe');
      expect(moveDs.rows.first.col2, 'DEPLETION');
      expect(moveDs.rows.first.amount, -1);

      final whDs = await notifier.fetchReportDataset(
        title: 'Warehouse Capacity',
        subtitle: 'Capacity',
        category: 'Stock & Inventory',
        icon: Icons.warehouse,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(whDs.rows.length, 2);
      expect(whDs.rows[0].col1, 'GENERAL');
      expect(whDs.rows[0].col3Text, '45% Utilized (4544 units)');
      expect(whDs.rows[0].amount, 4544);
      expect(whDs.rows[1].col1, 'TRl');
      expect(whDs.rows[1].col2, 'Main Site');
    });

    test('Customer Statements, Supplier Statements, and Aging Report use live APIs',
        () async {
      final calledPaths = <String>[];
      final api = ReportsApiService(
        client: MockClient((req) async {
          calledPaths.add(req.url.path);
          final path = req.url.path;
          if (path.endsWith('/customers')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 1,
                    'name': 'rgbt',
                    'outstanding': 45,
                    'updated_at': '2026-12-20T00:00:00.000Z',
                  },
                ],
              }),
              200,
            );
          }
          if (path.endsWith('/suppliers')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {'id': 1, 'name': 'Vendor A'}
                ],
              }),
              200,
            );
          }
          if (path.endsWith('/billing/invoices')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'invoice_number': 'INV-000001',
                    'customer_name': 'rgbt',
                    'invoice_date': '2026-12-19T09:37:42.543Z',
                    'grand_total': 5000,
                  }
                ],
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
                    'order_number': 'POS-000003',
                    'customer': 'Walk-in Customer',
                    'date': '2026-12-21T11:58:11.767Z',
                    'grand_total': 0,
                  }
                ],
              }),
              200,
            );
          }
          if (path.endsWith('/purchases')) {
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }
          return http.Response('{}', 404);
        }),
        tokenResolver: (_) async => 'tok',
      );
      final notifier = ReportsStateNotifier(
        api: api,
        accountKey: 'a@b.com',
        branchScope: 'All Showrooms',
      );

      final custDs = await notifier.fetchReportDataset(
        title: 'Customer Statements',
        subtitle: 'Statements',
        category: 'CRM & Parties',
        icon: Icons.people,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(custDs.rows.length, 2);
      expect(calledPaths, containsAll(['/api/v1/customers', '/api/v1/billing/invoices', '/api/v1/reports/sales']));

      final supDs = await notifier.fetchReportDataset(
        title: 'Supplier Statements',
        subtitle: 'Suppliers',
        category: 'CRM & Parties',
        icon: Icons.store,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(supDs.rows, isEmpty);
      expect(calledPaths, containsAll(['/api/v1/suppliers', '/api/v1/purchases']));

      final agingDs = await notifier.fetchReportDataset(
        title: 'Aging Report',
        subtitle: 'Aging',
        category: 'CRM & Parties',
        icon: Icons.calendar_today,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(agingDs.rows.length, 1);
      expect(agingDs.rows.first.col1, 'rgbt');
      expect(agingDs.rows.first.amount, 45);
    });

    test('Top Supplier Scorecard, Party Ledgers, Daily Book, All Transactions, and Trial Balance use live APIs',
        () async {
      final calledPaths = <String>[];
      final api = ReportsApiService(
        client: MockClient((req) async {
          calledPaths.add(req.url.path);
          final path = req.url.path;
          if (path.endsWith('/customers')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {'id': 1, 'name': 'rgbt', 'phone': '6374943436', 'outstanding': 45},
                ],
              }),
              200,
            );
          }
          if (path.endsWith('/suppliers')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {'id': 1, 'name': 'Vendor A', 'outstanding': 0},
                ],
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
                    'order_number': 'INV-000001',
                    'customer': 'rgbt',
                    'date': '2026-12-19T09:37:42.543Z',
                    'grand_total': 5000,
                  }
                ],
              }),
              200,
            );
          }
          if (path.endsWith('/expenses')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'title': 'client payment',
                    'category': 'Utilities & Bills',
                    'date': '2026-12-21T05:30:00.000Z',
                    'amount': 70000,
                  },
                  {
                    'title': 'tvtvybg',
                    'category': 'Office Rent',
                    'date': '2026-12-21T05:30:00.000Z',
                    'amount': 67,
                  },
                ],
              }),
              200,
            );
          }
          if (path.endsWith('/purchases')) {
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }
          if (path.endsWith('/stock')) {
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }
          return http.Response('{}', 404);
        }),
        tokenResolver: (_) async => 'tok',
      );
      final notifier = ReportsStateNotifier(
        api: api,
        accountKey: 'a@b.com',
        branchScope: 'All Showrooms',
      );

      final scorecardDs = await notifier.fetchReportDataset(
        title: 'Top Supplier Scorecard',
        subtitle: 'Scorecard',
        category: 'CRM & Parties',
        icon: Icons.bar_chart,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(scorecardDs.rows, isEmpty);
      expect(calledPaths, contains('/api/v1/suppliers'));

      final ledgersDs = await notifier.fetchReportDataset(
        title: 'Party Ledgers (All)',
        subtitle: 'Ledgers',
        category: 'CRM & Parties',
        icon: Icons.receipt,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(ledgersDs.rows.length, 1);
      expect(ledgersDs.rows.first.col1, 'rgbt');
      expect(ledgersDs.rows.first.amount, 45);

      final dailyDs = await notifier.fetchReportDataset(
        title: 'Daily Book',
        subtitle: 'Daily',
        category: 'Finance & Tax',
        icon: Icons.book,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(dailyDs.rows.length, 3);
      expect(calledPaths, contains('/api/v1/expenses'));

      final allTxDs = await notifier.fetchReportDataset(
        title: 'All Transactions',
        subtitle: 'All',
        category: 'Finance & Tax',
        icon: Icons.list,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(allTxDs.rows.length, 3);

      final tbDs = await notifier.fetchReportDataset(
        title: 'Trial Balance Report',
        subtitle: 'TB',
        category: 'Finance & Tax',
        icon: Icons.balance,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(tbDs.rows.length, 6);
      final salesIncomeRow = tbDs.rows.firstWhere((r) => r.col1 == 'Sales Income');
      expect(salesIncomeRow.amount, 5000);
      final purchExpRow = tbDs.rows.firstWhere((r) => r.col1 == 'Purchases & Expense Acct');
      expect(purchExpRow.amount, 70067);
    });

    test('TCS, TDS, GSTR-1/2/3B/9, Expense Category Audit, and Cash Flow use live APIs',
        () async {
      final api = ReportsApiService(
        client: MockClient((req) async {
          final path = req.url.path;
          if (path.endsWith('/billing/invoices')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'invoice_number': 'INV-000001',
                    'customer_name': 'rgbt',
                    'place_of_supply': 'Tamil Nadu',
                    'invoice_date': '2026-12-19T09:37:42.543Z',
                    'grand_total': 5000,
                    'total_tax': 0,
                  }
                ],
              }),
              200,
            );
          }
          if (path.endsWith('/gst/reconciliation')) {
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }
          if (path.endsWith('/reports/sales')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {'order_number': 'INV-000001', 'grand_total': 5000}
                ],
              }),
              200,
            );
          }
          if (path.endsWith('/expenses')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {'category': 'Utilities & Bills', 'title': 'client payment', 'amount': 70000},
                  {'category': 'Office Rent', 'title': 'tvtvybg', 'amount': 67},
                ],
              }),
              200,
            );
          }
          if (path.endsWith('/purchases')) {
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }
          return http.Response('{}', 404);
        }),
        tokenResolver: (_) async => 'tok',
      );
      final notifier = ReportsStateNotifier(
        api: api,
        accountKey: 'a@b.com',
        branchScope: 'All Showrooms',
      );

      final form27 = await notifier.fetchReportDataset(
        title: 'Form No 27EQ Report',
        subtitle: 'TCS',
        category: 'Finance & Tax',
        icon: Icons.star,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(form27.rows.length, 4);
      final q3Row = form27.rows.firstWhere((r) => r.col1.startsWith('Q3'));
      expect(q3Row.amount, 5.0);

      final tcsAudit = await notifier.fetchReportDataset(
        title: 'TCS Receivable Audit',
        subtitle: 'TCS',
        category: 'Finance & Tax',
        icon: Icons.business,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(tcsAudit.rows.single.col1, 'rgbt');
      expect(tcsAudit.rows.single.amount, 5.0);

      final tdsMatrix = await notifier.fetchReportDataset(
        title: 'TDS Receivable Matrix',
        subtitle: 'TDS',
        category: 'Finance & Tax',
        icon: Icons.arrow_downward,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(tdsMatrix.rows.single.amount, 50.0);

      final tdsPayable = await notifier.fetchReportDataset(
        title: 'TDS Payable Ledger',
        subtitle: 'TDS',
        category: 'Finance & Tax',
        icon: Icons.arrow_upward,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(tdsPayable.rows, isEmpty);

      final gstr1 = await notifier.fetchReportDataset(
        title: 'GSTR-1 Report (Sales)',
        subtitle: 'GSTR-1',
        category: 'Finance & Tax',
        icon: Icons.shield,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(gstr1.rows.single.col1, 'INV-000001');
      expect(gstr1.rows.single.col2, 'Tamil Nadu');

      final gstr2 = await notifier.fetchReportDataset(
        title: 'GSTR-2 Report (Purchase)',
        subtitle: 'GSTR-2',
        category: 'Finance & Tax',
        icon: Icons.sync,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(gstr2.rows, isEmpty);

      final gstr3b = await notifier.fetchReportDataset(
        title: 'GSTR-3B Report (Liability)',
        subtitle: 'GSTR-3B',
        category: 'Finance & Tax',
        icon: Icons.description,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(gstr3b.rows.first.amount, 5000);

      final gstr9 = await notifier.fetchReportDataset(
        title: 'GSTR-9 Report (Annual)',
        subtitle: 'GSTR-9',
        category: 'Finance & Tax',
        icon: Icons.workspace_premium,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(gstr9.rows.first.amount, 5000);

      final expAudit = await notifier.fetchReportDataset(
        title: 'Expense Category Audit',
        subtitle: 'Expenses',
        category: 'Finance & Tax',
        icon: Icons.currency_rupee,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(expAudit.rows.length, 2);
      expect(expAudit.totalAmount, 70067);

      final cashFlow = await notifier.fetchReportDataset(
        title: 'Cash Flow Statement',
        subtitle: 'Cash Flow',
        category: 'Finance & Tax',
        icon: Icons.trending_up,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 21),
      );
      expect(cashFlow.rows[0].amount, 5000);
      expect(cashFlow.rows[1].amount, 70067);
      expect(cashFlow.rows[2].amount, -65067);
    });
  });
}
