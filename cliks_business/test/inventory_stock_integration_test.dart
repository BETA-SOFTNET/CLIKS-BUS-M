import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/features/billing/inventory_stock/providers/stocks_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/inventory_stock/repositories/stock_repository.dart';
import 'package:clicks_business_frontend/features/billing/inventory_stock/services/stock_api_service.dart';
import 'package:clicks_business_frontend/features/billing/pages/stock_page.dart';
import 'package:clicks_business_frontend/features/navigation/widgets/macos_showroom_menu_card.dart';
import 'package:clicks_business_frontend/models/account_model.dart';

void main() {
  group('Inventory Stock API Integration & State Tests', () {
    test('GET /stock, POST /stock/:id/adjust, POST /warehouses/transfer, GET /stock/history work end-to-end', () async {
      final calls = <String>[];
      final repo = StockRepository(
        api: StockApiService(
          tokenResolver: (_) async => 'jwt-stock-token',
          client: MockClient((req) async {
            calls.add('${req.method} ${req.url.path}');
            if (req.method == 'GET' && req.url.path.endsWith('/stock')) {
              expect(req.headers['Authorization'], 'Bearer jwt-stock-token');
              expect(req.headers['x-branch-id'], '3');
              expect(req.url.queryParameters['branch_id'], '3');
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 10,
                      'product_id': 45,
                      'product_name': 'Water Can 20L',
                      'sku': 'WC-20L',
                      'warehouse_id': 1,
                      'warehouse_name': 'GENERAL',
                      'quantity': 120,
                      'min_stock_level': 10,
                      'updated_at': '2026-12-13T10:00:00.000Z',
                    },
                  ],
                }),
                200,
              );
            }
            if (req.method == 'POST' && req.url.path.endsWith('/stock/10/adjust')) {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              expect(body['adjustment_type'], 'increase');
              expect(body['quantity'], 25);
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'product_id': 45,
                    'previous_quantity': 120,
                    'new_quantity': 145,
                  },
                }),
                200,
              );
            }
            if (req.method == 'POST' && req.url.path.endsWith('/warehouses/transfer')) {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              expect(body['from_warehouse_id'], 1);
              expect(body['to_warehouse_id'], 2);
              expect(body['quantity'], 20);
              return http.Response(
                jsonEncode({
                  'success': true,
                  'message': 'Stock transferred successfully',
                }),
                200,
              );
            }
            if (req.method == 'GET' && req.url.path.endsWith('/stock/history')) {
              expect(req.url.queryParameters['product_id'], '45');
              expect(req.url.queryParameters['warehouse_id'], '1');
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 301,
                      'product_id': 45,
                      'type': 'increase',
                      'quantity': 25,
                      'reason': 'New stock received',
                      'created_at': '2026-12-13T10:05:00.000Z',
                    },
                  ],
                }),
                200,
              );
            }
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }),
        ),
      );

      final stocks = await repo.fetchStocks(branchId: '3');
      expect(stocks.length, 1);
      expect(stocks.first.productName, 'Water Can 20L');
      expect(stocks.first.quantity, 120);

      final adj = await repo.adjustStock(
        stockId: '10',
        productId: '45',
        warehouseId: '1',
        adjustmentType: 'increase',
        quantity: 25,
        reason: 'New stock received',
      );
      expect(adj['new_quantity'], 145);

      await repo.transferStock(
        productId: '45',
        fromWarehouseId: '1',
        toWarehouseId: '2',
        quantity: 20,
        notes: 'Moving to Beta showroom',
      );

      final history = await repo.fetchStockHistory(productId: '45', warehouseId: '1');
      expect(history.length, 1);
      expect(history.first.type, 'increase');
      expect(calls, contains('POST /api/v1/warehouses/transfer'));
    });

    test('Account & branch switching clears stale stocks and reloads new context', () async {
      final seenTokens = <String?>[];
      final seenBranches = <String?>[];

      final repo = StockRepository(
        api: StockApiService(
          tokenResolver: (email) async => 'token-${email ?? "none"}',
          client: MockClient((req) async {
            seenTokens.add(req.headers['Authorization']);
            seenBranches.add(req.headers['x-branch-id']);
            final isB = req.headers['Authorization'] == 'Bearer token-b@cliks.in';
            if (req.url.path.endsWith('/stock')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'stock': [
                      {
                        'id': isB ? 20 : 10,
                        'product_id': isB ? 200 : 100,
                        'product_name': isB ? 'Account B Stock' : 'Account A Stock',
                        'warehouse_id': 1,
                        'warehouse_name': 'GENERAL',
                        'quantity': isB ? 90 : 15,
                        'min_stock_level': 5,
                      },
                    ],
                  },
                }),
                200,
              );
            }
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }),
        ),
      );

      final testAccountProvider = StateProvider<AccountModel>(
        (ref) => const AccountModel(
          id: 'acc-a',
          name: 'Account A',
          email: 'a@cliks.in',
          avatarColor: Colors.blue,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          stocksRepositoryProvider.overrideWithValue(repo),
          activeAccountProvider.overrideWith((ref) => ref.watch(testAccountProvider)),
          selectedShowroomScopeProvider.overrideWith((ref) => 'All Showrooms'),
        ],
      );
      addTearDown(container.dispose);

      container.read(stocksStateProvider);
      await Future.delayed(const Duration(milliseconds: 50));
      var state = container.read(stocksStateProvider);
      expect(state.stocks.first.productName, 'Account A Stock');
      expect(seenBranches.contains(null), isTrue);

      container.read(selectedShowroomScopeProvider.notifier).state = '14';
      await Future.delayed(const Duration(milliseconds: 50));
      expect(seenBranches.contains('14'), isTrue);

      container.read(testAccountProvider.notifier).state = const AccountModel(
        id: 'acc-b',
        name: 'Account B',
        email: 'b@cliks.in',
        avatarColor: Colors.green,
      );
      await Future.delayed(const Duration(milliseconds: 50));
      state = container.read(stocksStateProvider);
      expect(state.stocks.first.productName, 'Account B Stock');
      expect(seenTokens.contains('Bearer token-b@cliks.in'), isTrue);
    });
  });

  group('StockPage Widget & Overflow Tests', () {
    StockRepository buildWidgetRepo() {
      final today = DateTime.now();
      final isoToday = '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
      return StockRepository(
        api: StockApiService(
          tokenResolver: (_) async => 'test.jwt.token',
          client: MockClient((req) async {
            if (req.url.path.endsWith('/stock')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 10,
                      'product_id': 45,
                      'product_name': 'Water Can 20L',
                      'sku': 'WC-20L',
                      'warehouse_id': 1,
                      'warehouse_name': 'GENERAL',
                      'quantity': 120,
                      'min_stock_level': 10,
                    },
                    {
                      'id': 11,
                      'product_id': 46,
                      'product_name': 'Filter Cartridge',
                      'sku': 'FC-01',
                      'warehouse_id': 2,
                      'warehouse_name': 'BETA SHOWROOM',
                      'quantity': 4,
                      'min_stock_level': 10,
                    },
                  ],
                }),
                200,
              );
            }
            if (req.url.path.endsWith('/warehouses')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {'id': 1, 'name': 'GENERAL', 'is_active': 1},
                    {'id': 2, 'name': 'BETA SHOWROOM', 'is_active': 1},
                  ],
                }),
                200,
              );
            }
            if (req.url.path.endsWith('/products')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {'id': 45, 'name': 'Water Can 20L', 'unit': 'PCS', 'purchase_price': 40},
                    {'id': 46, 'name': 'Filter Cartridge', 'unit': 'PCS', 'purchase_price': 150},
                  ],
                  'meta': {'total': 2, 'page': 1, 'limit': 200},
                }),
                200,
              );
            }
            if (req.url.path.endsWith('/billing/invoices')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 'inv-1',
                      'invoice_date': isoToday,
                      'customer_id': 'c1',
                      'customer_name': 'Apex Mart',
                      'status': 'PAID',
                      'items': [
                        {'product_id': 45, 'quantity': 5, 'total': 500},
                      ],
                    },
                  ],
                }),
                200,
              );
            }
            if (req.url.path.endsWith('/stock/history')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 501,
                      'product_id': 45,
                      'product_name': 'Water Can 20L',
                      'type': 'transfer',
                      'from_warehouse_name': 'GENERAL',
                      'to_warehouse_name': 'BETA SHOWROOM',
                      'quantity': 10,
                      'status': 'COMPLETED',
                      'reason': 'Rebalance',
                    },
                  ],
                }),
                200,
              );
            }
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }),
        ),
      );
    }

    testWidgets('Desktop 1280x900: renders all 4 tabs and modals with zero overflow', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stocksRepositoryProvider.overrideWithValue(buildWidgetRepo()),
          ],
          child: const MaterialApp(
            home: Scaffold(body: StockPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Stock & Inventory Valuation'), findsOneWidget);
      expect(find.text('Water Can 20L'), findsOneWidget);
      expect(find.text('₹5,400'), findsOneWidget); // 120*40 + 4*150 = 5400

      // Switch through all 4 tabs
      await tester.tap(find.text('Warehouse Transfers'));
      await tester.pumpAndSettle();
      expect(find.text('Warehouse Branch Transfers'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Batches & Expiries'));
      await tester.pumpAndSettle();
      expect(find.text('No tracked batches found.'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Product Detail & Daily Selling History'));
      await tester.pumpAndSettle();
      expect(find.text('View Customers (1)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Mobile 360x800: renders stock cards across tabs with zero overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stocksRepositoryProvider.overrideWithValue(buildWidgetRepo()),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(body: StockPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Water Can 20L'), findsOneWidget);
    });

    testWidgets('Clicking a product opens StockDetailView + Inward & Audit modals with zero overflow', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final calls = <String>[];
      final repo = StockRepository(
        api: StockApiService(
          tokenResolver: (_) async => 'test.jwt.token',
          client: MockClient((req) async {
            calls.add('${req.method} ${req.url.path}');
            if (req.method == 'GET' && req.url.path.endsWith('/stock')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 459,
                      'product_id': 459,
                      'product_name': 'moong dal',
                      'sku': 'SKU-4129',
                      'hsn_code': '84713010',
                      'category_name': 'General',
                      'warehouse_id': 1,
                      'warehouse_name': 'Main Godown',
                      'rack_location': 'Rack A-1',
                      'quantity': 999969,
                      'average_cost': 42,
                      'selling_price': 60,
                      'primary_vendor': 'Standard Procurement Ltd',
                    },
                  ],
                }),
                200,
              );
            }
            if (req.method == 'GET' && req.url.path.endsWith('/stock/459')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'id': 459,
                    'product_id': 459,
                    'product_name': 'moong dal',
                    'sku': 'SKU-4129',
                    'hsn_code': '84713010',
                    'category_name': 'General',
                    'warehouse_id': 1,
                    'warehouse_name': 'Main Godown',
                    'rack_location': 'Rack A-1',
                    'quantity': 999969,
                    'average_cost': 42,
                    'selling_price': 60,
                    'primary_vendor': 'Standard Procurement Ltd',
                  },
                }),
                200,
              );
            }
            if (req.method == 'GET' && req.url.path.endsWith('/stock/459/history')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 1,
                      'product_id': 459,
                      'type': 'Purchase Inward',
                      'reference_number': 'INIT-SKU-4129',
                      'when_purchased': 'Opening Balance',
                      'handled_by': 'Store In-charge',
                      'counterparty': 'Initial Opening Balance',
                      'quantity': 999969,
                      'balance_after': 999969,
                      'warehouse_name': 'Main Godown',
                      'created_at': '2026-12-13T21:44:00.000Z',
                    },
                  ],
                }),
                200,
              );
            }
            if (req.method == 'POST' && req.url.path.endsWith('/stock/inward')) {
              return http.Response(
                jsonEncode({'success': true, 'data': {'id': 2}}),
                200,
              );
            }
            if (req.method == 'POST' && req.url.path.endsWith('/stock/459/adjust')) {
              return http.Response(
                jsonEncode({'success': true, 'data': {'new_quantity': 999974}}),
                200,
              );
            }
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stocksRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MaterialApp(home: Scaffold(body: StockPage())),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('moong dal'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Back to Stock Registry'), findsOneWidget);
      expect(find.text('PRODUCT IDENTITY & BARCODE'), findsOneWidget);
      expect(find.text('CURRENT STOCK & VALUATION'), findsOneWidget);
      expect(find.text('GODOWN STORAGE & SOURCING'), findsOneWidget);
      expect(find.text('Stock Transaction Log & Procurement History'), findsOneWidget);
      expect(calls, contains('GET /api/v1/stock/459'));
      expect(calls, contains('GET /api/v1/stock/459/history'));

      await tester.tap(find.text('Log Purchase / Inward'));
      await tester.pumpAndSettle();
      expect(find.text('Record Purchase / Stock Inward'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Audit Adjustment'));
      await tester.pumpAndSettle();
      expect(find.text('Stock Count Adjustment'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Back to Stock Registry'));
      await tester.pumpAndSettle();
      expect(find.text('Stock & Inventory Valuation'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
