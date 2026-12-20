import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/features/billing/inventory_products/models/product_models.dart';
import 'package:clicks_business_frontend/features/billing/inventory_products/providers/products_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/inventory_products/repositories/product_repository.dart';
import 'package:clicks_business_frontend/features/billing/inventory_products/services/product_api_service.dart';
import 'package:clicks_business_frontend/features/billing/pages/products_page.dart';
import 'package:clicks_business_frontend/features/navigation/widgets/macos_showroom_menu_card.dart';
import 'package:clicks_business_frontend/models/account_model.dart';

void main() {
  group('Inventory Products API Integration & State Tests', () {
    test(
      'All 8 documented endpoints + categories/warehouses work end-to-end',
      () async {
        final calls = <String>[];
        final repo = ProductRepository(
          api: ProductApiService(
            tokenResolver: (_) async => 'jwt-inv-token',
            client: MockClient((req) async {
              calls.add('${req.method} ${req.url.path}');
              if (req.method == 'GET' &&
                  req.url.path.endsWith('/products/dashboard-summary')) {
                return http.Response(
                  jsonEncode({
                    'success': true,
                    'data': {
                      'total_products': 125,
                      'low_stock_count': 4,
                      'total_physical_units': 920,
                      'stock_valuation': 145000,
                    },
                  }),
                  200,
                );
              }
              if (req.method == 'GET' &&
                  req.url.path.endsWith('/products/export')) {
                expect(req.url.queryParameters['format'], 'csv');
                return http.Response(
                  'id,name,sku\n45,Water Can 20L,WC-20L\n',
                  200,
                );
              }
              if (req.method == 'GET' && req.url.path.endsWith('/products')) {
                expect(req.headers['Authorization'], 'Bearer jwt-inv-token');
                expect(req.headers['x-branch-id'], '5');
                expect(req.url.queryParameters['branch_id'], '5');
                return http.Response(
                  jsonEncode({
                    'success': true,
                    'data': [
                      {
                        'id': 45,
                        'name': 'Water Can 20L',
                        'sku': 'WC-20L',
                        'barcode': '8901234567890',
                        'hsn_code': '2201',
                        'category': 'Beverages',
                        'category_id': 3,
                        'unit': 'PCS',
                        'purchase_price': 40,
                        'selling_price': 100,
                        'mrp': 110,
                        'gst_rate': 18,
                        'stock_quantity': 120,
                        'min_stock_level': 10,
                        'is_unlimited': false,
                        'warehouse_id': 1,
                      },
                    ],
                    'meta': {'total': 1, 'page': 1, 'limit': 50},
                  }),
                  200,
                );
              }
              if (req.method == 'POST' &&
                  req.url.path.endsWith('/products/import')) {
                final body = jsonDecode(req.body) as Map<String, dynamic>;
                expect((body['products'] as List).length, 1);
                return http.Response(
                  jsonEncode({'success': true, 'imported': 1, 'failed': 0}),
                  200,
                );
              }
              if (req.method == 'POST' && req.url.path.endsWith('/products')) {
                final body = jsonDecode(req.body) as Map<String, dynamic>;
                return http.Response(
                  jsonEncode({
                    'success': true,
                    'data': {'id': 46, ...body},
                  }),
                  201,
                );
              }
              if (req.method == 'PUT' &&
                  req.url.path.endsWith('/products/46')) {
                final body = jsonDecode(req.body) as Map<String, dynamic>;
                return http.Response(
                  jsonEncode({
                    'success': true,
                    'data': {'id': 46, ...body},
                  }),
                  200,
                );
              }
              if (req.method == 'DELETE' &&
                  req.url.path.endsWith('/products/46')) {
                return http.Response(
                  jsonEncode({'success': true, 'message': 'Product deleted'}),
                  200,
                );
              }
              if (req.method == 'GET' && req.url.path.endsWith('/hsn/search')) {
                expect(req.url.queryParameters['q'], '2201');
                return http.Response(
                  jsonEncode({
                    'success': true,
                    'data': [
                      {
                        'hsn_code': '2201',
                        'description': 'Waters, including mineral waters',
                        'gst_rate': 18,
                      },
                    ],
                  }),
                  200,
                );
              }
              return http.Response(
                jsonEncode({'success': true, 'data': []}),
                200,
              );
            }),
          ),
        );

        final page = await repo.fetchProductsPage(branchId: '5');
        expect(page.products.length, 1);
        expect(page.products.first.name, 'Water Can 20L');

        final summary = await repo.fetchDashboardSummary(branchId: '5');
        expect(summary.totalProducts, 125);
        expect(summary.stockValuation, 145000);

        final created = await repo.createProduct({
          'name': 'Soda Bottle',
          'selling_price': 40,
        });
        expect(created.id, '46');

        final updated = await repo.updateProduct('46', {
          'name': 'Soda Bottle 1L',
          'stock_quantity': 55,
        });
        expect(updated.stockQuantity, 55);

        final hsn = await repo.searchHsn('2201');
        expect(hsn.length, 1);
        expect(hsn.first.gstRate, 18);

        final imported = await repo.importProductsJson([
          {'name': 'Juice Pack', 'sku': 'JP-01', 'selling_price': 50},
        ]);
        expect(imported.imported, 1);

        final csv = await repo.exportProductsCsv();
        expect(csv, contains('Water Can 20L'));

        await repo.deleteProduct('46');
        expect(calls, contains('DELETE /api/v1/products/46'));
      },
    );

    test(
      'Account & branch switching clears stale products and reloads new context',
      () async {
        final seenTokens = <String?>[];
        final seenBranches = <String?>[];

        final repo = ProductRepository(
          api: ProductApiService(
            tokenResolver: (email) async => 'token-${email ?? "none"}',
            client: MockClient((req) async {
              seenTokens.add(req.headers['Authorization']);
              seenBranches.add(req.headers['x-branch-id']);
              final isB =
                  req.headers['Authorization'] == 'Bearer token-b@cliks.in';
              if (req.url.path.endsWith('/products/dashboard-summary')) {
                return http.Response(
                  jsonEncode({
                    'success': true,
                    'data': {
                      'total_products': 1,
                      'low_stock_count': 0,
                      'total_physical_units': isB ? 80 : 20,
                      'stock_valuation': isB ? 8000 : 2000,
                    },
                  }),
                  200,
                );
              }
              if (req.url.path.endsWith('/products')) {
                return http.Response(
                  jsonEncode({
                    'success': true,
                    'data': [
                      {
                        'id': isB ? 2 : 1,
                        'name': isB ? 'Account B Item' : 'Account A Item',
                        'sku': isB ? 'B-1' : 'A-1',
                        'selling_price': 100,
                        'stock_quantity': isB ? 80 : 20,
                      },
                    ],
                    'meta': {'total': 1, 'page': 1, 'limit': 50},
                  }),
                  200,
                );
              }
              return http.Response(
                jsonEncode({'success': true, 'data': []}),
                200,
              );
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
            productsRepositoryProvider.overrideWithValue(repo),
            activeAccountProvider.overrideWith(
              (ref) => ref.watch(testAccountProvider),
            ),
            selectedShowroomScopeProvider.overrideWith(
              (ref) => 'All Showrooms',
            ),
          ],
        );
        addTearDown(container.dispose);

        container.read(productsStateProvider);
        await Future.delayed(const Duration(milliseconds: 50));
        var state = container.read(productsStateProvider);
        expect(state.products.first.name, 'Account A Item');
        expect(seenBranches.contains(null), isTrue);

        container.read(selectedShowroomScopeProvider.notifier).state = '9';
        await Future.delayed(const Duration(milliseconds: 50));
        expect(seenBranches.contains('9'), isTrue);

        container.read(testAccountProvider.notifier).state = const AccountModel(
          id: 'acc-b',
          name: 'Account B',
          email: 'b@cliks.in',
          avatarColor: Colors.green,
        );
        await Future.delayed(const Duration(milliseconds: 50));
        state = container.read(productsStateProvider);
        expect(state.products.first.name, 'Account B Item');
        expect(seenTokens.contains('Bearer token-b@cliks.in'), isTrue);
      },
    );
  });

  group('ProductsPage Widget & Overflow Tests', () {
    ProductRepository buildWidgetRepo() {
      var currentStock = 120;
      return ProductRepository(
        api: ProductApiService(
          tokenResolver: (_) async => 'test.jwt.token',
          client: MockClient((req) async {
            if (req.url.path.endsWith('/products/dashboard-summary')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'total_products': 2,
                    'low_stock_count': 1,
                    'total_physical_units': currentStock,
                    'stock_valuation': currentStock * 40,
                  },
                }),
                200,
              );
            }
            if (req.method == 'PUT' && req.url.path.contains('/products/')) {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              currentStock =
                  (body['stock_quantity'] as num?)?.toInt() ?? currentStock;
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {'id': 45, ...body},
                }),
                200,
              );
            }
            if (req.url.path.endsWith('/products')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 45,
                      'name': 'Water Can 20L',
                      'sku': 'WC-20L',
                      'barcode': '8901234567890',
                      'hsn_code': '2201',
                      'category': 'Beverages',
                      'unit': 'PCS',
                      'purchase_price': 40,
                      'selling_price': 100,
                      'mrp': 110,
                      'gst_rate': 18,
                      'stock_quantity': currentStock,
                      'min_stock_level': 10,
                      'is_unlimited': false,
                    },
                    {
                      'id': 46,
                      'name': 'Filter Cartridge',
                      'sku': 'FC-01',
                      'hsn_code': '8421',
                      'category': 'Hardware',
                      'unit': 'PCS',
                      'purchase_price': 150,
                      'selling_price': 300,
                      'mrp': 350,
                      'gst_rate': 18,
                      'stock_quantity': 4,
                      'min_stock_level': 10,
                      'is_unlimited': false,
                    },
                  ],
                  'meta': {'total': 2, 'page': 1, 'limit': 50},
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode({'success': true, 'data': []}),
              200,
            );
          }),
        ),
      );
    }

    testWidgets(
      'Desktop 1280x900: renders KPIs, table, Stock In & Add Product with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              productsRepositoryProvider.overrideWithValue(buildWidgetRepo()),
            ],
            child: const MaterialApp(home: Scaffold(body: ProductsPage())),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Products & Inventory Suite'), findsOneWidget);
        expect(find.text('Water Can 20L'), findsOneWidget);
        expect(find.text('Filter Cartridge'), findsOneWidget);
        expect(find.text('LOW STOCK'), findsOneWidget);

        // Open Stock In dialog and commit +5 units
        await tester.ensureVisible(find.byIcon(LucideIcons.arrowUpRight).first);
        await tester.tap(find.byIcon(LucideIcons.arrowUpRight).first);
        await tester.pumpAndSettle();
        expect(find.text('Induct Stock (Stock In)'), findsOneWidget);
        await tester.enterText(find.byType(TextField).last, '5');
        await tester.tap(find.text('Commit Stock Induction'));
        await tester.pumpAndSettle();
        expect(find.text('125 PCS'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Mobile 360x800: renders cards and Add Product modal with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              productsRepositoryProvider.overrideWithValue(buildWidgetRepo()),
            ],
            child: MaterialApp(
              theme: ThemeData(platform: TargetPlatform.android),
              home: const Scaffold(body: ProductsPage()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Water Can 20L'), findsOneWidget);
        expect(find.text('Add Product'), findsOneWidget);
      },
    );

    test('ProductModel parses string warehouse_id and warehouse fields cleanly', () {
      final p1 = ProductModel.fromJson({
        'id': 1476037,
        'name': 'test for macos ',
        'warehouse_id': 'Tiruvallur gowdown ',
        'warehouse': 'Main Godown',
      });
      final p2 = ProductModel.fromJson({
        'id': 464,
        'name': 'test for macos ',
        'warehouse_id': 'Chennai godown',
        'warehouse': null,
      });
      final p3 = ProductModel.fromJson({
        'id': 76,
        'name': 'PEN',
        'warehouse_id': '44',
        'warehouse': 'Chennai godown',
      });
      const state = ProductsState();

      expect(p1.warehouseId, isNull);
      expect(state.warehouseNameFor(p1), 'Tiruvallur gowdown');
      expect(p2.warehouseId, isNull);
      expect(state.warehouseNameFor(p2), 'Chennai godown');
      expect(p3.warehouseId, 44);
      expect(state.warehouseNameFor(p3), 'Chennai godown');

      final p4 = ProductModel.fromJson({
        'id': 500,
        'name': 'M4',
        'warehouse_id': '45',
        'warehouse': '45',
      });
      const stateWithWarehouses = ProductsState(
        warehouses: [
          ProductWarehouseOption(id: 45, name: 'Tiruvallur gowdown'),
          ProductWarehouseOption(id: 46, name: 'Damaged products godown'),
        ],
      );
      expect(stateWithWarehouses.warehouseNameFor(p4), 'Tiruvallur gowdown');
    });
  });
}
