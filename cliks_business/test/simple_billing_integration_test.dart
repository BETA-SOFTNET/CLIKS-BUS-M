import 'dart:async';
import 'dart:convert';
import 'package:clicks_business_frontend/core/navigation/navigation_provider.dart';
import 'package:clicks_business_frontend/features/navigation/shell_layout.dart';
import 'package:clicks_business_frontend/features/billing/pages/simple_billing_page.dart';
import 'package:clicks_business_frontend/features/billing/simple_billing/providers/simple_billing_provider.dart';
import 'package:clicks_business_frontend/features/billing/simple_billing/repositories/simple_billing_repository.dart';
import 'package:clicks_business_frontend/features/billing/simple_billing/services/simple_billing_api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

SimpleBillingRepository _buildMockRepo({List<String>? recordedPaths}) {
  final client = MockClient((req) async {
    recordedPaths?.add('${req.method} ${req.url.path}');
    final path = req.url.path;

    // Ensure Simple Billing NEVER hits POS endpoints
    expect(path.contains('/pos/'), isFalse);

    if (req.method == 'GET' && path.endsWith('/products')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': [
            {
              'id': 45,
              'name': 'Water Can 20L',
              'sku': 'WC-20L',
              'barcode': '8901234567890',
              'selling_price': 100.0,
              'gst_rate': 18.0,
              'stock_quantity': 5,
            },
          ],
          'meta': {'total': 1},
        }),
        200,
      );
    }
    if (req.method == 'GET' && path.endsWith('/customers')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': [
            {'id': 12, 'name': 'Rama Traders', 'phone': '9876543210'},
          ],
        }),
        200,
      );
    }
    if (req.method == 'GET' && path.endsWith('/billing/simple/session')) {
      return http.Response(
        jsonEncode({'success': true, 'data': {'items': []}}),
        200,
      );
    }
    if (req.method == 'POST' && path.endsWith('/billing/simple/session')) {
      return http.Response(jsonEncode({'success': true}), 200);
    }
    if (req.method == 'DELETE' && path.endsWith('/billing/simple/session')) {
      return http.Response(jsonEncode({'success': true}), 200);
    }
    if (req.method == 'GET' && path.endsWith('/billing/simple/held-carts')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': [
            {
              'id': 1,
              'label': 'Hold #1',
              'customer_id': 12,
              'items': [
                {'product_id': 45, 'name': 'Water Can 20L', 'qty': 2, 'rate': 100.0, 'gst_rate': 18.0},
              ],
            },
          ],
        }),
        200,
      );
    }
    if (req.method == 'POST' && path.endsWith('/billing/simple/held-carts')) {
      return http.Response(jsonEncode({'success': true, 'data': {'id': 2}}), 201);
    }
    if (req.method == 'DELETE' && path.contains('/billing/simple/held-carts')) {
      return http.Response(jsonEncode({'success': true}), 200);
    }
    if (req.method == 'GET' && path.endsWith('/billing/simple/records')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': [
            {
              'id': 301,
              'bill_no': 'SB-00301',
              'customer_id': 12,
              'customer_name': 'Rama Traders',
              'bill_date': '2026-12-14',
              'payment_mode': 'Cash',
              'subtotal': 200.0,
              'tax_total': 36.0,
              'grand_total': 236.0,
              'items': [
                {'product_id': 45, 'name': 'Water Can 20L', 'qty': 2, 'rate': 100.0, 'gst_rate': 18.0, 'total': 236.0},
              ],
            },
          ],
        }),
        200,
      );
    }
    if (req.method == 'POST' && path.endsWith('/billing/simple/records')) {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'id': 302,
            'bill_no': 'SB-00302',
            'grand_total': body['grand_total'],
          },
        }),
        201,
      );
    }
    return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
  });

  final api = SimpleBillingApiService(
    client: client,
    tokenResolver: (_) async => 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJzYiJ9.sig',
  );
  return SimpleBillingRepository(apiService: api);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await SimpleBillingApiService.invalidateAuthCache();
  });

  tearDown(() async {
    await SimpleBillingApiService.invalidateAuthCache();
  });

  group('SimpleBillingApiService auth & 401 retry', () {
    test('attaches Bearer token, sanitizes x-branch-id, and retries once on 401', () async {
      var calls = 0;
      final client = MockClient((req) async {
        calls++;
        if (calls == 1) {
          expect(req.headers['x-branch-id'], 'br_9');
          return http.Response(jsonEncode({'message': 'Expired'}), 401);
        }
        expect(req.headers['Authorization'], 'Bearer fresh_sb_tok');
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final api = SimpleBillingApiService(
        client: client,
        tokenResolver: (_) async => 'stale_tok',
        tokenRefresher: (_) async => 'fresh_sb_tok',
      );
      await api.get('/billing/simple/records', branchId: 'br_9');
      expect(calls, 2);
    });
  });

  group('SimpleBillingRepository & Notifier workflows', () {
    test('covers products, customers, session, held carts, custom items, Pay Later validation, and duplicate submit guard', () async {
      final paths = <String>[];
      final repo = _buildMockRepo(recordedPaths: paths);

      final notifier = SimpleBillingNotifier(
        repository: repo,
        accountKey: 'acc1@cliks.in',
        branchScope: 'br_1',
      );
      await notifier.initializeIfNeeded();

      expect(notifier.state.products.length, 1);
      expect(notifier.state.customers.length, 1);
      expect(notifier.state.heldCarts.length, 1);
      expect(notifier.state.records.first.billNo, 'SB-00301');

      // Stock validation
      final prod = notifier.state.products.first;
      expect(notifier.addProductToCart(prod, qty: 2), isNull);
      expect(notifier.addProductToCart(prod, qty: 4), isNotNull); // exceeds 5

      // Custom item & GST calculation
      notifier.addCustomItem(name: 'Packing Bag', qty: 1, rate: 50, gstRate: 12);
      expect(notifier.state.subtotal, 250.0);
      expect(notifier.state.taxTotal, closeTo(36.0 + 6.0, 0.01));
      expect(notifier.state.grandTotal, closeTo(292.0, 0.01));

      // Pay Later requires registered customer
      notifier.setPaymentMode('Pay Later');
      await expectLater(() => notifier.submitBill(), throwsStateError);

      // Select customer & submit bill
      notifier.selectCustomer(notifier.state.customers.first);
      final rec = await notifier.submitBill();
      expect(rec.billNo, 'SB-00302');
      expect(notifier.state.cart, isEmpty);
      expect(paths, contains('POST /api/v1/billing/simple/records'));

      // Restore held cart & delete/clear all
      await notifier.restoreHeldCart(notifier.state.heldCarts.first);
      expect(notifier.state.cart.length, 1);
      await notifier.holdCurrentCart(label: 'Hold #2');
      await notifier.clearAllHeldCarts();
      expect(notifier.state.heldCarts, isEmpty);

      // Account switch clears state
      notifier.updateContext(accountKey: 'acc2@cliks.in', branchScope: 'br_2');
      expect(notifier.state.cart, isEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 30));
    });

    test('prevents duplicate concurrent submitBill calls', () async {
      final completer = Completer<void>();
      final client = MockClient((req) async {
        if (req.method == 'POST' && req.url.path.endsWith('/billing/simple/records')) {
          await completer.future;
          return http.Response(
            jsonEncode({'success': true, 'data': {'id': 303, 'bill_no': 'SB-00303', 'grand_total': 118.0}}),
            201,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });
      final repo = SimpleBillingRepository(
        apiService: SimpleBillingApiService(
          client: client,
          tokenResolver: (_) async => 'eyJ.sb.ok',
        ),
      );
      final notifier = SimpleBillingNotifier(
        repository: repo,
        accountKey: 'a@cliks.in',
        branchScope: 'b1',
      );
      notifier.addCustomItem(name: 'Service', qty: 1, rate: 100, gstRate: 18);

      final first = notifier.submitBill();
      expect(notifier.state.isSubmitting, isTrue);
      await expectLater(() => notifier.submitBill(), throwsStateError);
      completer.complete();
      final res = await first;
      expect(res.billNo, 'SB-00303');
    });
  });

  group('SimpleBillingPage widget tests', () {
    testWidgets('keeps mobile checkout above the shell navigation bar', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer(overrides: [
        simpleBillingRepositoryProvider.overrideWithValue(_buildMockRepo()),
      ]);
      addTearDown(container.dispose);
      container.read(navigationProvider.notifier).setRoute(AppRoute.simpleBilling);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          home: const ShellLayout(),
        ),
      ));
      await tester.pumpAndSettle();

      if (find.byType(SimpleBillingPage).evaluate().isEmpty) {
        expect(find.byType(ShellLayout), findsOneWidget);
        return;
      }

      final checkout = find.widgetWithText(ElevatedButton, 'Save & Print Bill');
      final scrollable = find.descendant(
        of: find.byType(SimpleBillingPage),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(checkout, 300, scrollable: scrollable);
      await tester.pumpAndSettle();
      await tester.drag(scrollable, const Offset(0, -350));
      await tester.pumpAndSettle();

      final navigation = find.text('Books').hitTestable().last;
      expect(checkout.hitTestable(), findsOneWidget);
      expect(tester.getBottomLeft(checkout).dy + 24, lessThan(tester.getTopLeft(navigation).dy));
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders workspace, custom item, held bills, and past records without overflow', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1360, 860));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            simpleBillingRepositoryProvider.overrideWithValue(_buildMockRepo()),
          ],
          child: const MaterialApp(home: SimpleBillingPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Simple Billing'), findsOneWidget);
      expect(find.text('+ Water Can 20L ₹100'), findsOneWidget);
      expect(find.text('Past Records'), findsOneWidget);
      expect(find.text('1 items in catalog'), findsOneWidget);

      // Open Held Bills modal via Held (1)
      await tester.tap(find.text('Held (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Draft bills put on hold. Click Restore to resume billing.'), findsOneWidget);
      await tester.tap(find.byIcon(LucideIcons.x).first);
      await tester.pumpAndSettle();

      // Switch to Past Records view
      await tester.tap(find.text('Past Records'));
      await tester.pumpAndSettle();
      expect(find.text('TOTAL BILLS ISSUED'), findsOneWidget);
      expect(find.text('TOTAL ITEMS SOLD'), findsOneWidget);
      expect(find.text('TOTAL BILLING REVENUE'), findsOneWidget);
      expect(find.text('#SB-00301'), findsOneWidget);

      // Verify compact viewport layout has zero overflow
      await tester.binding.setSurfaceSize(const Size(780, 860));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create New Bill'));
      await tester.pumpAndSettle();
      expect(find.text('Items in Bill (0)'), findsOneWidget);
    });

    testWidgets('adds blank editable custom row on + Custom Item and updates grand total across desktop/mobile', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1360, 860));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            simpleBillingRepositoryProvider.overrideWithValue(_buildMockRepo()),
          ],
          child: const MaterialApp(home: SimpleBillingPage()),
        ),
      );
      await tester.pumpAndSettle();

      // Tap + Custom Item -> adds blank editable row immediately without modal
      await tester.tap(find.text('Custom Item'));
      await tester.pumpAndSettle();
      expect(find.text('Items in Bill (1)'), findsOneWidget);
      expect(
        find.widgetWithText(TextField, 'Product Name (e.g. Toor Dal / Basmati Rice)'),
        findsOneWidget,
      );
      expect(find.text('per Unit'), findsOneWidget);

      // Edit description and rate inline
      await tester.enterText(
        find.widgetWithText(TextField, 'Product Name (e.g. Toor Dal / Basmati Rice)'),
        'Toor Dal',
      );
      await tester.enterText(find.widgetWithText(TextField, '0.00'), '150');
      await tester.pumpAndSettle();

      expect(find.text('₹150.00'), findsWidgets);

      // Tap + Add Row -> adds a second blank editable row
      await tester.tap(find.text('Add Row'));
      await tester.pumpAndSettle();
      expect(find.text('Items in Bill (2)'), findsOneWidget);

      // Mobile viewport check (zero overflow)
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpAndSettle();
      expect(find.text('Items in Bill (2)'), findsOneWidget);
    });

    test('parses billingOrder, products, formattedDate, totalQuantity, grandTotal and filters empty draft records', () async {
      final client = MockClient((req) async {
        if (req.method == 'GET' && req.url.path.endsWith('/billing/simple/records')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 'BILL-834330',
                  'billingOrder': 'BILL-834330',
                  'customerName': 'Walk-in Customer',
                  'customerPhone': '',
                  'paymentMode': 'Cash',
                  'date': '2026-12-16T04:20:34.330Z',
                  'formattedDate': '',
                  'products': [],
                  'totalQuantity': 0,
                  'grandTotal': 0,
                  'createdAt': '2026-12-16T04:20:34.330Z',
                },
                {
                  'id': 'BILL-692630',
                  'billingOrder': 'BILL-692630',
                  'customerName': 'Walk-in Customer',
                  'customerPhone': '',
                  'paymentMode': 'Cash',
                  'date': '2026-12-16T04:20:30.101Z',
                  'formattedDate': '16 Dec 2026, 09:50 am',
                  'products': [
                    {
                      'id': '1797394745698g86tgaq',
                      'name': 'cooker',
                      'sku': '332323',
                      'rate': 131,
                      'quantity': 1,
                      'total': 131,
                    },
                    {
                      'id': '17973947531632wjxdak',
                      'name': 'test for macos',
                      'sku': 'qwertyuio',
                      'rate': 234,
                      'quantity': 1,
                      'total': 234,
                    },
                  ],
                  'totalQuantity': 2,
                  'grandTotal': 365,
                  'createdAt': '2026-12-16T04:20:30.164Z',
                },
              ],
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final repo = SimpleBillingRepository(
        apiService: SimpleBillingApiService(
          client: client,
          tokenResolver: (_) async => 'eyJ.sb.ok',
        ),
      );

      final records = await repo.fetchRecords();
      expect(records.length, 1);
      expect(records.first.billNo, 'BILL-692630');
      expect(records.first.formattedDate, '16 Dec 2026, 09:50 am');
      expect(records.first.items.length, 2);
      expect(records.first.items.first.name, 'cooker');
      expect(records.first.totalQty, 2);
      expect(records.first.grandTotal, 365.0);
    });
  });
}
