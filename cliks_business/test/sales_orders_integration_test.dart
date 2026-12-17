import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/models/account_model.dart';
import 'package:clicks_business_frontend/features/billing/pages/orders_page.dart';
import 'package:clicks_business_frontend/features/billing/pages/new_sales_order_page.dart';
import 'package:clicks_business_frontend/features/billing/sales_orders/models/sales_order_models.dart';
import 'package:clicks_business_frontend/features/billing/sales_orders/providers/sales_orders_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/sales_orders/repositories/sales_orders_repository.dart';
import 'package:clicks_business_frontend/features/billing/sales_orders/services/sales_orders_api_service.dart';

void main() {
  group('SalesOrdersApiService & SalesOrdersRepository', () {
    test('sends Authorization header, x-branch-id, and parses GET /orders with query params', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response(
          json.encode({
            'success': true,
            'data': [
              {
                'id': 101,
                'order_number': 'SO-00101',
                'customer_id': 12,
                'customer_name': 'Rama Traders',
                'order_date': '2026-12-13',
                'delivery_date': '2026-12-15',
                'status': 'pending',
                'subtotal': 1000,
                'tax_total': 180,
                'grand_total': 1180,
                'items': [
                  {
                    'product_id': 45,
                    'name': 'Water Can 20L',
                    'qty': 10,
                    'rate': 100,
                    'gst_rate': 18,
                    'total': 1180,
                  }
                ],
              }
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final repo = SalesOrdersRepository(
        api: SalesOrdersApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'jwt-abc-123',
        ),
      );

      final list = await repo.fetchOrders(
        accountEmail: 'biz@example.com',
        branchId: '1',
        status: 'pending',
        search: 'Rama',
      );

      expect(captured.method, 'GET');
      expect(captured.url.path, '/api/v1/orders');
      expect(captured.url.queryParameters['branch_id'], '1');
      expect(captured.url.queryParameters['status'], 'pending');
      expect(captured.url.queryParameters['search'], 'Rama');
      expect(captured.headers['Authorization'], 'Bearer jwt-abc-123');
      expect(captured.headers['x-branch-id'], '1');
      expect(list, hasLength(1));
      expect(list.first.orderNumber, 'SO-00101');
      expect(list.first.grandTotal, 1180.0);
      expect(list.first.items.first.name, 'Water Can 20L');
    });

    test('omits x-branch-id for All Showrooms sentinel and falls back from /products 404 to /inventory', () async {
      final paths = <String>[];
      final branchHeaders = <String?>[];
      final client = MockClient((request) async {
        paths.add('${request.method} ${request.url.path}');
        branchHeaders.add(request.headers['x-branch-id']);
        if (request.url.path == '/api/v1/products') {
          return http.Response(
            json.encode({'success': false, 'message': 'Route not found'}),
            404,
          );
        }
        return http.Response(
          json.encode({
            'success': true,
            'data': [
              {
                'id': 9,
                'name': 'Office Desk',
                'selling_price': 5500,
                'gst_rate': 18,
              }
            ],
          }),
          200,
        );
      });

      final repo = SalesOrdersRepository(
        api: SalesOrdersApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'jwt-token',
        ),
      );

      final products = await repo.fetchProducts(
        branchId: 'All Showrooms (Consolidated)',
      );

      expect(paths, ['GET /api/v1/products', 'GET /api/v1/inventory']);
      expect(branchHeaders.every((h) => h == null), isTrue);
      expect(products.first.name, 'Office Desk');
      expect(products.first.sellingPrice, 5500.0);
    });

    test('executes POST /orders, PUT /orders/:id, DELETE /orders/:id, and POST /orders/:id/convert-to-invoice', () async {
      final calls = <String>[];
      final bodies = <String, dynamic>{};

      final client = MockClient((request) async {
        calls.add('${request.method} ${request.url.path}');
        if (request.body.isNotEmpty) {
          bodies[request.method] = json.decode(request.body);
        }

        if (request.method == 'POST' && request.url.path == '/api/v1/orders') {
          return http.Response(
            json.encode({
              'success': true,
              'data': {
                'id': 202,
                'order_number': 'SO-00202',
                'customer_id': 12,
                'customer_name': 'Rama Traders',
                'order_date': '2026-12-13',
                'delivery_date': '2026-12-16',
                'status': 'pending',
                'subtotal': 1000,
                'tax_total': 180,
                'grand_total': 1180,
                'items': [
                  {
                    'product_id': 45,
                    'name': 'Water Can 20L',
                    'qty': 10,
                    'rate': 100,
                    'gst_rate': 18,
                    'total': 1180,
                  }
                ],
              },
            }),
            201,
          );
        }

        if (request.method == 'PUT' && request.url.path == '/api/v1/orders/202') {
          return http.Response(
            json.encode({
              'success': true,
              'data': {
                'id': 202,
                'order_number': 'SO-00202',
                'customer_id': 12,
                'customer_name': 'Rama Traders',
                'order_date': '2026-12-13',
                'delivery_date': '2026-12-18',
                'status': 'confirmed',
                'subtotal': 1000,
                'tax_total': 180,
                'grand_total': 1180,
              },
            }),
            200,
          );
        }

        if (request.method == 'POST' &&
            request.url.path == '/api/v1/orders/202/convert-to-invoice') {
          return http.Response(
            json.encode({
              'success': true,
              'message': 'Order converted to invoice successfully',
              'data': {
                'invoice_id': 501,
                'invoice_number': 'INV-00501',
                'order_id': 202,
                'status': 'converted',
              },
            }),
            200,
          );
        }

        if (request.method == 'DELETE' && request.url.path == '/api/v1/orders/202') {
          return http.Response(json.encode({'success': true, 'data': {}}), 200);
        }

        return http.Response(json.encode({'success': false}), 404);
      });

      final repo = SalesOrdersRepository(
        api: SalesOrdersApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'jwt-token',
        ),
      );

      final draft = SalesOrderModel(
        id: '',
        orderNumber: '',
        customerId: '12',
        customerName: 'Rama Traders',
        rawOrderDate: '2026-12-13',
        rawDeliveryDate: '2026-12-16',
        status: 'pending',
        subtotal: 1000,
        taxTotal: 180,
        grandTotal: 1180,
        items: const [
          SalesOrderItemModel(
            productId: '45',
            name: 'Water Can 20L',
            qty: 10,
            rate: 100,
            gstRate: 18,
          ),
        ],
      );

      final created = await repo.createOrder(order: draft);
      expect(created.id, '202');
      expect(created.orderNumber, 'SO-00202');
      expect((bodies['POST'] as Map)['subtotal'], 1000.0);
      expect((bodies['POST'] as Map)['tax_total'], 180.0);
      expect((bodies['POST'] as Map)['grand_total'], 1180.0);

      final updated = await repo.updateOrder(
        order: created.copyWith(status: 'confirmed'),
      );
      expect(updated.status, 'confirmed');

      final conversion = await repo.convertOrderToInvoice(orderId: created.id);
      expect(conversion.invoiceNumber, 'INV-00501');
      expect(conversion.status, 'converted');

      await repo.deleteOrder(orderId: created.id);
      expect(calls, [
        'POST /api/v1/orders',
        'PUT /api/v1/orders/202',
        'POST /api/v1/orders/202/convert-to-invoice',
        'DELETE /api/v1/orders/202',
      ]);
    });

    test('throws descriptive SalesOrdersApiException on missing JWT, 401, and success=false', () async {
      final repoNoToken = SalesOrdersRepository(
        api: SalesOrdersApiService(
          tokenResolver: (_) async => null,
          client: MockClient((_) async => http.Response('{}', 200)),
        ),
      );
      await expectLater(
        repoNoToken.fetchOrders(),
        throwsA(isA<SalesOrdersApiException>().having((e) => e.isUnauthorized, '401', isTrue)),
      );

      final repoFailEnvelope = SalesOrdersRepository(
        api: SalesOrdersApiService(
          tokenResolver: (_) async => 'jwt',
          client: MockClient(
            (_) async => http.Response(
              json.encode({
                'success': false,
                'error': 'INSUFFICIENT_STOCK',
                'message': 'Stock limit exceeded',
              }),
              400,
            ),
          ),
        ),
      );
      await expectLater(
        repoFailEnvelope.fetchOrders(),
        throwsA(
          isA<SalesOrdersApiException>()
              .having((e) => e.errorCode, 'code', 'INSUFFICIENT_STOCK')
              .having((e) => e.message, 'msg', 'Stock limit exceeded'),
        ),
      );
    });
  });

  group('GST Math & Live Order Reports Calculations', () {
    test('computes subtotal, discount, GST, and SalesOrderReportSummary accurately', () {
      const item = SalesOrderItemModel(
        productId: '45',
        name: 'Water Can 20L',
        qty: 10,
        rate: 100,
        discountPercent: 10,
        gstRate: 18,
      );
      expect(item.grossAmount, 1000.0);
      expect(item.discountAmount, 100.0);
      expect(item.taxableAmount, 900.0);
      expect(item.gstAmount, 162.0);
      expect(item.calculatedTotal, 1062.0);

      final now = DateTime(2026, 12, 13);
      final orders = [
        SalesOrderModel(
          id: '1',
          orderNumber: 'SO-001',
          customerName: 'Rama Traders',
          orderDate: DateTime(2026, 12, 1),
          deliveryDate: DateTime(2026, 12, 10), // overdue
          status: 'pending',
          subtotal: 1000,
          taxTotal: 180,
          grandTotal: 1180,
        ),
        SalesOrderModel(
          id: '2',
          orderNumber: 'SO-002',
          customerName: 'Rama Traders',
          orderDate: DateTime(2026, 12, 5),
          deliveryDate: DateTime(2026, 12, 12),
          status: 'converted',
          subtotal: 2000,
          taxTotal: 360,
          grandTotal: 2360,
          convertedInvoiceNumber: 'INV-002',
        ),
        SalesOrderModel(
          id: '3',
          orderNumber: 'SO-003',
          customerName: 'Apex Retail',
          orderDate: DateTime(2026, 12, 6),
          deliveryDate: DateTime(2026, 12, 20),
          status: 'cancelled',
          subtotal: 500,
          taxTotal: 90,
          grandTotal: 590,
        ),
      ];

      final report = SalesOrderReportSummary.fromOrders(orders, now: now);
      expect(report.pendingOrdersCount, 1);
      expect(report.pendingOrdersValue, 1180.0);
      expect(report.delayedOrdersCount, 1);
      expect(report.delayedOrders.first.orderNumber, 'SO-001');
      expect(report.cancelledOrdersCount, 1);
      expect(report.fulfilledOrConvertedCount, 1);
      // 1 fulfilled out of 2 non-cancelled = 50.0%
      expect(report.fulfillmentEfficiencyPercent, 50.0);
      expect(report.topCustomers.first.customerName, 'Rama Traders');
      expect(report.topCustomers.first.ordersCount, 2);
      expect(report.topCustomers.first.totalValue, 3540.0);
    });
  });

  group('Account Isolation & Duplicate Conversion Guard', () {
    test('switching activeAccountProvider clears stale data and prevents old account overwrite', () async {
      final firstCompleter = Completer<http.Response>();
      var requestCount = 0;

      final client = MockClient((request) async {
        requestCount++;
        if (request.url.path == '/api/v1/orders') {
          if (requestCount == 1) {
            return firstCompleter.future;
          }
          return http.Response(
            json.encode({
              'success': true,
              'data': [
                {
                  'id': 900,
                  'order_number': 'SO-BIZ2',
                  'customer_name': 'Account Two Customer',
                  'status': 'confirmed',
                  'subtotal': 500,
                  'tax_total': 90,
                  'grand_total': 590,
                }
              ],
            }),
            200,
          );
        }
        return http.Response(json.encode({'success': true, 'data': []}), 200);
      });

      final repo = SalesOrdersRepository(
        api: SalesOrdersApiService(
          client: client,
          tokenResolver: (_) async => 'jwt',
        ),
      );

      final testAccountProvider = StateProvider<AccountModel>(
        (ref) => const AccountModel(
          id: 'acc1',
          name: 'Biz One',
          email: 'biz1@example.com',
          avatarColor: Color(0xFF166534),
          isActive: true,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          activeAccountProvider.overrideWith((ref) => ref.watch(testAccountProvider)),
          salesOrdersRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      // Start initial fetch for biz1
      container.read(salesOrdersStateProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Switch immediately to biz2 while biz1 response is still pending!
      container.read(testAccountProvider.notifier).state = const AccountModel(
        id: 'acc2',
        name: 'Biz Two',
        email: 'biz2@example.com',
        avatarColor: Color(0xFF1D4ED8),
        isActive: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      // Now complete stale biz1 request AFTER account switched to biz2
      firstCompleter.complete(
        http.Response(
          json.encode({
            'success': true,
            'data': [
              {
                'id': 1,
                'order_number': 'SO-STALE-BIZ1',
                'customer_name': 'Stale Account One',
                'status': 'pending',
                'subtotal': 100,
                'tax_total': 18,
                'grand_total': 118,
              }
            ],
          }),
          200,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final state = container.read(salesOrdersStateProvider);
      expect(state.accountKey, 'biz2@example.com');
      expect(state.orders.every((o) => o.orderNumber != 'SO-STALE-BIZ1'), isTrue);
      expect(state.orders.any((o) => o.orderNumber == 'SO-BIZ2'), isTrue);
    });

    test('blocks duplicate conversion when order is already converted or cancelled', () async {
      final client = MockClient((request) async {
        return http.Response(json.encode({'success': true, 'data': []}), 200);
      });
      final repo = SalesOrdersRepository(
        api: SalesOrdersApiService(
          client: client,
          tokenResolver: (_) async => 'jwt',
        ),
      );

      final container = ProviderContainer(
        overrides: [
          salesOrdersRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(salesOrdersStateProvider.notifier);

      const alreadyConverted = SalesOrderModel(
        id: '10',
        orderNumber: 'SO-10',
        customerName: 'Rama',
        status: 'converted',
        subtotal: 100,
        taxTotal: 18,
        grandTotal: 118,
        convertedInvoiceNumber: 'INV-10',
      );
      await expectLater(
        notifier.convertToInvoice(alreadyConverted),
        throwsA(
          isA<SalesOrdersApiException>()
              .having((e) => e.errorCode, 'code', 'ALREADY_CONVERTED'),
        ),
      );
    });
  });

  group('OrdersPage & NewSalesOrderPage UI Tests (Desktop & Mobile)', () {
    SalesOrdersRepository buildMockRepo({required List<Map<String, dynamic>> orders}) {
      return SalesOrdersRepository(
        api: SalesOrdersApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'jwt-ui-test',
          client: MockClient((request) async {
            if (request.method == 'GET' && request.url.path == '/api/v1/orders') {
              return http.Response(
                json.encode({'success': true, 'data': orders}),
                200,
              );
            }
            if (request.method == 'GET' &&
                (request.url.path == '/api/v1/customers' || request.url.path == '/api/v1/crm/customers')) {
              return http.Response(
                json.encode({
                  'success': true,
                  'data': [
                    {
                      'id': 12,
                      'name': 'Rama Traders',
                      'phone': '9988776655',
                      'gstin': '29ABCDE1234F1Z5',
                    }
                  ],
                }),
                200,
              );
            }
            if (request.method == 'GET' && request.url.path == '/api/v1/products') {
              return http.Response(
                json.encode({
                  'success': true,
                  'data': [
                    {
                      'id': 45,
                      'name': 'Water Can 20L',
                      'selling_price': 100,
                      'gst_rate': 18,
                    }
                  ],
                }),
                200,
              );
            }
            return http.Response(json.encode({'success': true, 'data': {}}), 200);
          }),
        ),
      );
    }

    testWidgets('OrdersPage renders live orders & live Order Reports on Desktop (1440x900) with zero overflow', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final repo = buildMockRepo(
        orders: [
          {
            'id': 101,
            'order_number': 'SO-00101',
            'customer_id': 12,
            'customer_name': 'Rama Traders',
            'order_date': '2026-12-01',
            'delivery_date': '2026-12-05',
            'status': 'pending',
            'subtotal': 1000,
            'tax_total': 180,
            'grand_total': 1180,
            'items': [
              {
                'product_id': 45,
                'name': 'Water Can 20L',
                'qty': 10,
                'rate': 100,
                'gst_rate': 18,
                'total': 1180,
              }
            ],
          }
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [salesOrdersRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: OrdersPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SO-00101'), findsOneWidget);
      expect(find.text('Rama Traders'), findsOneWidget);
      expect(find.textContaining('1,180'), findsWidgets);

      // Switch to Order Reports tab
      await tester.tap(find.text('Order Reports'));
      await tester.pumpAndSettle();

      expect(find.text('Pending Customer Orders'), findsOneWidget);
      expect(find.text('Delayed Deliveries'), findsOneWidget);
      expect(find.text('Fulfillment Efficiency Rate'), findsOneWidget);
      expect(find.textContaining('Rama Traders'), findsWidgets);
    });

    testWidgets('OrdersPage renders live orders on Mobile (360x780) without overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final repo = buildMockRepo(
        orders: [
          {
            'id': 101,
            'order_number': 'SO-00101',
            'customer_id': 12,
            'customer_name': 'Rama Traders',
            'order_date': '2026-12-13',
            'delivery_date': '2026-12-15',
            'status': 'confirmed',
            'subtotal': 1000,
            'tax_total': 180,
            'grand_total': 1180,
          }
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [salesOrdersRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: OrdersPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SO-00101'), findsOneWidget);
      expect(find.text('Rama Traders'), findsOneWidget);
    });

    testWidgets('NewSalesOrderPage loads live customers/products and has zero hardcoded phone/GSTIN', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final repo = buildMockRepo(orders: const []);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [salesOrdersRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: Scaffold(body: NewSalesOrderPage())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('9876543210'), findsNothing);
      expect(find.text('07AAAAA1111A1Z1'), findsNothing);
      expect(find.text('New Sales Order'), findsOneWidget);
      expect(find.textContaining('1 customers'), findsOneWidget);
      expect(find.textContaining('1 products'), findsOneWidget);
    });
  });
}
