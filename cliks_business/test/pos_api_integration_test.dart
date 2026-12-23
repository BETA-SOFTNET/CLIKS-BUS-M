import 'dart:async';
import 'dart:convert';
import 'package:clicks_business_frontend/features/billing/widgets/pos_settings_dialog.dart';
import 'package:clicks_business_frontend/features/billing/pos/providers/pos_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/pos/repositories/pos_repository.dart';
import 'package:clicks_business_frontend/features/billing/pos/services/pos_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await PosApiService.invalidateAuthCache();
  });

  tearDown(() async {
    await PosApiService.invalidateAuthCache();
  });

  group('PosApiService auth & headers', () {
    test('attaches Bearer token and sanitized x-branch-id header', () async {
      final capturedHeaders = <Map<String, String>>[];
      final client = MockClient((req) async {
        capturedHeaders.add(Map<String, String>.from(req.headers));
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final api = PosApiService(
        client: client,
        tokenResolver: (_) async => 'Bearer token_abc',
      );

      await api.get('/products', branchId: 'br_101', accountEmail: 'a@test.com');
      await api.get('/products', branchId: 'All Showrooms', accountEmail: 'a@test.com');

      expect(capturedHeaders[0]['Authorization'], 'Bearer token_abc');
      expect(capturedHeaders[0]['x-branch-id'], 'br_101');
      expect(capturedHeaders[1]['Authorization'], 'Bearer token_abc');
      expect(capturedHeaders[1].containsKey('x-branch-id'), isFalse);
    });

    test('retries once on HTTP 401 after refreshing token', () async {
      var calls = 0;
      var refreshCalls = 0;
      final client = MockClient((req) async {
        calls++;
        if (calls == 1) {
          return http.Response(jsonEncode({'message': 'Unauthorized'}), 401);
        }
        expect(req.headers['Authorization'], 'Bearer fresh_tok');
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final api = PosApiService(
        client: client,
        tokenResolver: (_) async => 'stale_tok',
        tokenRefresher: (_) async {
          refreshCalls++;
          return 'fresh_tok';
        },
      );

      final res = await api.get('/pos/orders', accountEmail: 'a@test.com');
      expect(res, isA<List>());
      expect(calls, 2);
      expect(refreshCalls, 1);
    });
  });

  group('PosRepository documented endpoints', () {
    test('covers catalog, warehouses, stocks, customers, loyalty, session, analytics, checkout, and 404-guarded settings', () async {
      final hitPaths = <String>[];
      final client = MockClient((req) async {
        hitPaths.add('${req.method} ${req.url.path}');
        final path = req.url.path;
        if (req.method == 'GET' && path.endsWith('/products')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'products': [
                  {
                    'id': '1',
                    'name': 'Apple',
                    'sku': 'APP-1',
                    'barcode': '123456',
                    'category': 'Food',
                    'selling_price': 100.0,
                    'gst_rate': 5.0,
                    'stock_quantity': 12,
                  }
                ],
                'total': 1,
              },
            }),
            200,
          );
        }
        if (req.method == 'GET' && path.endsWith('/products/categories')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'id': 'c1', 'category_name': 'Food'}
              ],
            }),
            200,
          );
        }
        if (req.method == 'GET' && path.endsWith('/warehouses')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'id': 'w1', 'name': 'Main Hub', 'code': 'MH'}
              ],
            }),
            200,
          );
        }
        if (req.method == 'GET' && path.endsWith('/stocks')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'product_id': '1', 'quantity': 9}
              ],
            }),
            200,
          );
        }
        if (req.method == 'POST' && path.endsWith('/products')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': '2',
                'name': body['name'],
                'barcode': body['barcode'],
                'category': body['category'],
                'selling_price': body['selling_price'],
                'gst_rate': body['gst_rate'],
                'stock_quantity': body['stock_quantity'],
              },
            }),
            201,
          );
        }
        if (req.method == 'PATCH' && path.endsWith('/stock/1/adjust-quantity')) {
          return http.Response(
            jsonEncode({'success': true, 'data': {'new_quantity': 17}}),
            200,
          );
        }
        if (req.method == 'GET' && (path.endsWith('/customers') || path.endsWith('/crm/customers'))) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 'cust1',
                  'name': 'Riya',
                  'phone': '9876543210',
                  'points_balance': 50,
                  'credit_limit': 10000,
                  'outstanding_balance': 200,
                }
              ],
            }),
            200,
          );
        }
        if (req.method == 'POST' && (path.endsWith('/customers') || path.endsWith('/crm/customers'))) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'id': 'cust2', 'name': body['name'], 'phone': body['phone']},
            }),
            201,
          );
        }
        if (req.method == 'GET' && (path.endsWith('/customers/lookup') || path.endsWith('/crm/customers/lookup'))) {
          return http.Response(
            jsonEncode({'success': true, 'data': {'id': 'cust1', 'name': 'Riya', 'phone': '9876543210'}}),
            200,
          );
        }
        if (req.method == 'GET' && path.endsWith('/loyalty/program-settings')) {
          return http.Response(
            jsonEncode({'success': true, 'data': {'enabled': true, 'point_value': 1.0, 'earn_rate_per_hundred': 2.0}}),
            200,
          );
        }
        if (req.method == 'GET' && path.endsWith('/loyalty/customers')) {
          return http.Response(
            jsonEncode({'success': true, 'data': [{'customer_id': 'cust1', 'points': 75}]}),
            200,
          );
        }
        if (req.method == 'GET' && path.endsWith('/pos/session')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'cart': [],
                'held_carts': [
                  {'id': 'h1', 'label': 'Hold 1', 'cart': [{'product_id': '1', 'qty': 2}]}
                ],
              },
            }),
            200,
          );
        }
        if (req.method == 'POST' && path.endsWith('/pos/session')) {
          return http.Response(jsonEncode({'success': true, 'data': {'id': 'h2'}}), 201);
        }
        if (req.method == 'DELETE' && path.endsWith('/pos/session/h1')) {
          return http.Response(jsonEncode({'success': true}), 200);
        }
        if (req.method == 'POST' && path.endsWith('/pos/checkout')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['payment_mode'], 'SPLIT');
          expect(body['payment_splits'], isNotEmpty);
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 'ord99',
                'order_number': 'POS-000099',
                'customer_name': body['customer_name'],
                'subtotal': body['subtotal'],
                'tax_total': body['tax_total'],
                'grand_total': body['grand_total'],
                'payment_mode': 'SPLIT',
              },
            }),
            201,
          );
        }
        if (req.method == 'GET' && path.endsWith('/pos/orders')) {
          return http.Response(
            jsonEncode({'success': true, 'data': [{'id': 'ord99', 'order_number': 'POS-000099', 'grand_total': 210.0}]}),
            200,
          );
        }
        if (req.method == 'GET' && path.endsWith('/pos/today-summary')) {
          return http.Response(
            jsonEncode({'success': true, 'data': {'total_sales': 210.0, 'order_count': 1}}),
            200,
          );
        }
        if (req.method == 'GET' && path.endsWith('/pos/product-analytics/1')) {
          return http.Response(
            jsonEncode({'success': true, 'data': {'units_sold': 14, 'revenue': 1400.0}}),
            200,
          );
        }
        if (req.method == 'GET' && path.endsWith('/settings') && !path.endsWith('/program-settings')) {
          return http.Response(
            jsonEncode({'success': true, 'data': {'receiptPrinterSize': '3inch'}}),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true}), 200);
      });

      final repo = PosRepository(
        apiService: PosApiService(
          client: client,
          tokenResolver: (_) async => 'eyJ.pos.ok',
        ),
      );

      final catalog = await repo.fetchProducts(branchId: 'b1');
      expect(catalog.products.length, 1);
      expect((await repo.fetchCategories()).length, 1);
      expect((await repo.fetchWarehouses()).length, 1);
      expect(await repo.fetchWarehouseStock(warehouseId: 'w1'), {'1': 9});

      final createdProd = await repo.createProduct(
        name: 'Mango',
        barcode: 'MNG-1',
        category: 'Food',
        sellingPrice: 120,
        purchasePrice: 80,
        gstRate: 5,
        stockQuantity: 10,
      );
      expect(createdProd.name, 'Mango');
      expect(await repo.adjustStock(stockId: '1', productId: '1', adjustmentType: 'IN', quantity: 5, reason: 'Restock'), 17);

      expect((await repo.fetchCustomers()).first.name, 'Riya');
      expect((await repo.createCustomer(name: 'Aman', phone: '9000011111')).id, 'cust2');
      expect((await repo.lookupCustomerByBnxMail(email: 'riya@bnxmail.com'))?.name, 'Riya');
      expect((await repo.fetchLoyaltySettings()).enabled, isTrue);
      expect(await repo.fetchCustomerLoyaltyBalance(search: 'cust1'), 50);

      final session = await repo.fetchSession();
      expect(session.heldCarts.length, 1);
      expect(await repo.holdCart(cart: [{'product_id': '1', 'qty': 1}], label: 'Hold 2'), 'h2');
      await repo.deleteHeldCart(heldId: 'h1');

      final order = await repo.checkout(
        customerName: 'Riya',
        paymentMode: 'SPLIT',
        paymentSplits: [
          {'mode': 'CASH', 'amount': 100.0},
          {'mode': 'UPI', 'amount': 110.0},
        ],
        subtotal: 200,
        discountAmount: 0,
        taxTotal: 10,
        grandTotal: 210,
        amountPaid: 210,
        loyaltyPointsRedeemed: 0,
        items: [{'product_id': '1', 'qty': 2, 'rate': 100, 'gst_rate': 5}],
      );
      expect(order.orderNumber, 'POS-000099');
      expect((await repo.fetchOrders()).length, 1);
      expect((await repo.fetchTodaySummary()).orderCount, 1);
      expect((await repo.fetchProductAnalytics(productId: '1')).unitsSold, 14);

      // Program settings + normal settings (never /pos/settings)
      final settings = await repo.fetchSettings();
      expect(settings, isNotNull);
      final saved = await repo.saveSettings(settings: const PosSystemSettings());
      expect(saved, isTrue);
      expect(hitPaths, contains('GET /api/v1/loyalty/program-settings'));
      expect(hitPaths, contains('GET /api/v1/settings'));
      expect(hitPaths, contains('PATCH /api/v1/loyalty/program-settings'));
      expect(hitPaths, isNot(contains('GET /api/v1/pos/settings')));
    });
  });

  group('PosStateNotifier isolation, stock, cart, and duplicate checkout guard', () {
    test('clears cart and reloads on account/branch change, enforces stock, and blocks double checkout', () async {
      final branchesSeen = <String?>[];
      final completer = Completer<void>();

      final client = MockClient((req) async {
        branchesSeen.add(req.headers['x-branch-id']);
        final path = req.url.path;
        if (path.endsWith('/products')) {
          final isBranch2 = req.headers['x-branch-id'] == 'br_2';
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'products': [
                  {
                    'id': isBranch2 ? 'p2' : 'p1',
                    'name': isBranch2 ? 'Branch2 Item' : 'Branch1 Item',
                    'sku': 'S1',
                    'barcode': 'B1',
                    'category': 'General',
                    'selling_price': 100.0,
                    'gst_rate': 18.0,
                    'stock_quantity': 2,
                  }
                ],
                'total': 1,
              },
            }),
            200,
          );
        }
        if (path.endsWith('/pos/checkout')) {
          await completer.future;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 'o1',
                'order_number': 'POS-100',
                'customer_name': 'Walk-in Customer',
                'subtotal': 200.0,
                'tax_total': 36.0,
                'grand_total': 236.0,
                'payment_mode': 'CASH',
              },
            }),
            201,
          );
        }
        if (path.endsWith('/pos/settings')) {
          return http.Response(jsonEncode({'message': 'Not found'}), 404);
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final repo = PosRepository(
        apiService: PosApiService(
          client: client,
          tokenResolver: (_) async => 'eyJ.pos.ok',
        ),
      );

      final notifier = PosStateNotifier(
        repository: repo,
        accountKey: 'acc1@cliks.in',
        branchScope: 'br_1',
      );
      await notifier.initializeIfNeeded();
      expect(notifier.state.products.first.name, 'Branch1 Item');

      // Stock guard: max 2 units
      final prod = notifier.state.products.first;
      expect(notifier.addToCart(prod), isNull);
      expect(notifier.addToCart(prod), isNull);
      expect(notifier.addToCart(prod), isNotNull); // blocked at 3

      // Duplicate checkout lock
      final firstCheckout = notifier.checkout(paymentMode: 'CASH');
      expect(notifier.state.isCheckingOut, isTrue);
      await expectLater(
        () => notifier.checkout(paymentMode: 'CASH'),
        throwsStateError,
      );
      completer.complete();
      final order = await firstCheckout;
      expect(order.orderNumber, 'POS-100');
      expect(notifier.state.cart, isEmpty);

      // Account / branch switch clears state and fetches branch 2
      notifier.addToCart(prod);
      expect(notifier.state.cart, isNotEmpty);
      notifier.updateContext(accountKey: 'acc2@cliks.in', branchScope: 'br_2');
      expect(notifier.state.cart, isEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(notifier.state.products.first.name, 'Branch2 Item');
      expect(branchesSeen, contains('br_2'));
    });
  });
}
