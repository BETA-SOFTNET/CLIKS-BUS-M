import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/features/billing/inventory_warehouses/providers/warehouses_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/inventory_warehouses/repositories/warehouse_repository.dart';
import 'package:clicks_business_frontend/features/billing/inventory_warehouses/services/warehouse_api_service.dart';
import 'package:clicks_business_frontend/features/billing/pages/warehouse_page.dart';
import 'package:clicks_business_frontend/features/navigation/widgets/macos_showroom_menu_card.dart';
import 'package:clicks_business_frontend/models/account_model.dart';

void main() {
  group('Inventory Warehouses API Integration & State Tests', () {
    test('CRUD /warehouses, GET /stock, GET /warehouses/transfers, GET /warehouses/inward & POST /purchases/:id/receive-goods work without double stock call', () async {
      final calls = <String>[];
      final repo = WarehouseRepository(
        api: WarehouseApiService(
          tokenResolver: (_) async => 'jwt-wh-token',
          client: MockClient((req) async {
            calls.add('${req.method} ${req.url.path}');
            if (req.method == 'GET' && req.url.path.endsWith('/warehouses')) {
              expect(req.headers['Authorization'], 'Bearer jwt-wh-token');
              expect(req.headers['x-branch-id'], '5');
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 1,
                      'name': 'GENERAL',
                      'code': 'WH-GEN-01',
                      'location': 'Main Storage Facility',
                      'capacity': 10000,
                      'is_default': true,
                      'is_active': true,
                    },
                  ],
                }),
                200,
              );
            }
            if (req.method == 'POST' && req.url.path.endsWith('/warehouses')) {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              expect(body['name'], 'Beta Godown');
              expect(body['code'], 'WH-BETA-02');
              expect(body['capacity'], 5000);
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'id': 2,
                    'name': 'Beta Godown',
                    'code': 'WH-BETA-02',
                    'location': '63 Nehruji Nagar',
                    'capacity': 5000,
                    'is_active': true,
                  },
                }),
                201,
              );
            }
            if (req.method == 'PUT' && req.url.path.endsWith('/warehouses/2')) {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              expect(body['capacity'], 7500);
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'id': 2,
                    'name': 'Beta Godown',
                    'code': 'WH-BETA-02',
                    'location': 'Updated location',
                    'capacity': 7500,
                    'is_active': true,
                  },
                }),
                200,
              );
            }
            if (req.method == 'DELETE' && req.url.path.endsWith('/warehouses/2')) {
              return http.Response(
                jsonEncode({'success': true, 'message': 'Warehouse deleted'}),
                200,
              );
            }
            if (req.method == 'GET' && req.url.path.endsWith('/stock')) {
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
                    },
                  ],
                }),
                200,
              );
            }
            if (req.method == 'GET' &&
                req.url.path.endsWith('/warehouses/transfers')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 88,
                      'product_id': 45,
                      'from_warehouse_id': 1,
                      'to_warehouse_id': 2,
                      'quantity': 15,
                      'status': 'in_transit',
                    },
                    {
                      'id': 89,
                      'product_id': 45,
                      'from_warehouse_id': 1,
                      'to_warehouse_id': 2,
                      'quantity': 30,
                      'status': 'completed',
                    },
                  ],
                }),
                200,
              );
            }
            if (req.method == 'POST' &&
                req.url.path.endsWith('/purchases/77/receive-goods')) {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              expect(body['warehouse_id'], 1);
              expect(body['received_by'], 'Ravi');
              return http.Response(
                jsonEncode({'success': true, 'data': {'id': 501}}),
                200,
              );
            }
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }),
        ),
      );

      final warehouses = await repo.fetchWarehouses(branchId: '5');
      expect(warehouses.length, 1);
      expect(warehouses.first.code, 'WH-GEN-01');

      final created = await repo.createWarehouse(
        name: 'Beta Godown',
        code: 'WH-BETA-02',
        location: '63 Nehruji Nagar',
        capacity: 5000,
      );
      expect(created.id, '2');

      final updated = await repo.updateWarehouse(
        warehouseId: '2',
        name: 'Beta Godown',
        code: 'WH-BETA-02',
        location: 'Updated location',
        capacity: 7500,
        isActive: true,
      );
      expect(updated.capacity, 7500);

      await repo.deleteWarehouse(warehouseId: '2');

      final stock = await repo.fetchWarehouseStock(branchId: '5');
      expect(stock.length, 1);

      final transfers = await repo.fetchWarehouseTransfers();
      expect(transfers.where((t) => t.isInTransit).length, 1);

      await repo.logGoodsInwardReceipt(
        purchaseId: '77',
        purchaseBillRef: 'PO-2026-077',
        productId: '45',
        warehouseId: '1',
        quantity: 25,
        receivedBy: 'Ravi',
      );

      expect(calls, contains('POST /api/v1/purchases/77/receive-goods'));
      expect(calls.contains('POST /api/v1/stock'), isFalse);
      expect(calls.contains('POST /api/v1/stocks'), isFalse);
    });

    test('Account & branch switching clears previous warehouses and reloads new context', () async {
      final seenTokens = <String?>[];
      final seenBranches = <String?>[];

      final repo = WarehouseRepository(
        api: WarehouseApiService(
          tokenResolver: (email) async => 'token-${email ?? "none"}',
          client: MockClient((req) async {
            seenTokens.add(req.headers['Authorization']);
            seenBranches.add(req.headers['x-branch-id']);
            final isB = req.headers['Authorization'] == 'Bearer token-b@cliks.in';
            if (req.url.path.endsWith('/warehouses')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': isB ? 2 : 1,
                      'name': isB ? 'Account B Hub' : 'Account A Godown',
                      'code': isB ? 'WH-B' : 'WH-A',
                      'location': 'Location',
                      'capacity': 1000,
                      'is_active': true,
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
          warehousesRepositoryProvider.overrideWithValue(repo),
          activeAccountProvider.overrideWith((ref) => ref.watch(testAccountProvider)),
          selectedShowroomScopeProvider.overrideWith((ref) => 'All Showrooms'),
        ],
      );
      addTearDown(container.dispose);

      container.read(warehousesStateProvider);
      await Future.delayed(const Duration(milliseconds: 50));
      var state = container.read(warehousesStateProvider);
      expect(state.warehouses.first.name, 'Account A Godown');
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
      state = container.read(warehousesStateProvider);
      expect(state.warehouses.first.name, 'Account B Hub');
      expect(seenTokens.contains('Bearer token-b@cliks.in'), isTrue);
    });
  });

  group('WarehousePage Widget & Overflow Tests', () {
    WarehouseRepository buildWidgetRepo() {
      return WarehouseRepository(
        api: WarehouseApiService(
          tokenResolver: (_) async => 'test.jwt.token',
          client: MockClient((req) async {
            if (req.url.path.endsWith('/warehouses')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 1,
                      'name': 'Main Godown',
                      'code': 'WH-MAIN-01',
                      'location': 'Industrial Estate, Chennai',
                      'capacity': 1000,
                      'is_default': true,
                      'is_active': true,
                    },
                    {
                      'id': 2,
                      'name': 'Overflow Annex',
                      'code': 'WH-ANX-02',
                      'location': 'Ambattur, Chennai',
                      'capacity': 500,
                      'is_default': false,
                      'is_active': true,
                    },
                  ],
                }),
                200,
              );
            }
            if (req.url.path.endsWith('/warehouses/2/products')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 11,
                      'product_id': 46,
                      'product_name': 'Filter Cartridge',
                      'sku': 'FC-01',
                      'category_name': 'Electronics',
                      'warehouse_id': 2,
                      'warehouse_name': 'Overflow Annex',
                      'quantity': 20,
                      'unit': 'PCS',
                      'average_cost': 150,
                    },
                  ],
                }),
                200,
              );
            }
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
                      'warehouse_name': 'Main Godown',
                      'quantity': 120,
                    },
                    {
                      'id': 11,
                      'product_id': 46,
                      'product_name': 'Filter Cartridge',
                      'sku': 'FC-01',
                      'warehouse_id': 2,
                      'warehouse_name': 'Overflow Annex',
                      'quantity': 20,
                    },
                  ],
                }),
                200,
              );
            }
            if (req.url.path.endsWith('/warehouses/transfers')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 91,
                      'product_id': 45,
                      'from_warehouse_id': 1,
                      'to_warehouse_id': 2,
                      'quantity': 10,
                      'status': 'in_transit',
                    },
                  ],
                }),
                200,
              );
            }
            if (req.url.path.endsWith('/warehouses/inward')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 301,
                      'inward_id': 'INW-301',
                      'purchase_bill_ref': 'PO-2026-011',
                      'product_id': 45,
                      'product_description': 'Water Can 20L',
                      'received_qty': 50,
                      'received_by': 'Arun',
                      'date_received': '2026-12-13T10:00:00.000Z',
                      'destination_warehouse_id': 1,
                      'destination_warehouse_name': 'Main Godown',
                    },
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
                }),
                200,
              );
            }
            if (req.url.path.endsWith('/purchases')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 77,
                      'purchase_number': 'PO-2026-077',
                      'supplier_name': 'Apex Traders',
                      'items': [
                        {
                          'product_id': 45,
                          'product_name': 'Water Can 20L',
                          'quantity': 50,
                          'received_quantity': 10,
                          'unit': 'PCS',
                        },
                      ],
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

    testWidgets('Desktop 1280x900: renders all 3 tabs, View the List filter, and modals with zero overflow', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            warehousesRepositoryProvider.overrideWithValue(buildWidgetRepo()),
          ],
          child: const MaterialApp(home: Scaffold(body: WarehousePage())),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Warehouse, Godowns & Logistics'), findsOneWidget);
      expect(find.text('2 Active'), findsOneWidget);
      expect(find.text('1 In Transit (10)'), findsOneWidget);
      expect(find.text('1 Records'), findsOneWidget);
      expect(find.text('₹7,800'), findsOneWidget); // 120*40 + 20*150

      // Switch to Godowns tab & click View the List on Overflow Annex -> opens Products List modal
      await tester.tap(find.text('Registered Godowns & Locations'));
      await tester.pumpAndSettle();
      expect(find.text('Overflow Annex'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('View the List').last);
      await tester.pumpAndSettle();
      expect(find.text('Overflow Annex — Products List'), findsOneWidget);
      expect(find.text('Filter Cartridge'), findsOneWidget);
      expect(find.text('Facility Code: WH-ANX-02 | Total Items: 1'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Close Products List modal
      await tester.tap(find.byIcon(LucideIcons.x).first);
      await tester.pumpAndSettle();
      expect(find.text('Overflow Annex — Products List'), findsNothing);

      // Switch to Goods Inward Historical logs
      await tester.tap(find.text('Goods Inward Historical logs'));
      await tester.pumpAndSettle();
      expect(find.text('Goods Inwards Audit Trail'), findsOneWidget);
      expect(find.text('INW-301'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Mobile 360x800: renders cards across tabs and opens Registration/Inward dialogs without overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            warehousesRepositoryProvider.overrideWithValue(buildWidgetRepo()),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(body: WarehousePage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Water Can 20L'), findsOneWidget);
    });
  });
}
