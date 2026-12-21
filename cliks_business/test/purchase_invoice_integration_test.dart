import 'support/subscription_fixture.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/features/purchases/pages/purchase_invoice_page.dart';
import 'package:clicks_business_frontend/features/purchases/purchase_invoice/providers/purchase_state_provider.dart';
import 'package:clicks_business_frontend/features/purchases/purchase_invoice/repositories/purchase_repository.dart';
import 'package:clicks_business_frontend/features/purchases/purchase_invoice/services/purchase_api_service.dart';
import 'package:clicks_business_frontend/models/account_model.dart';

final _testPurchaseAccountProvider = StateProvider<AccountModel>(
  (ref) => const AccountModel(
    id: 'pur-a',
    name: 'Purchase Biz A',
    email: 'pura@cliks.test',
    avatarColor: Color(0xFF195BAC),
    isActive: true,
  ),
);

Map<String, dynamic> _ok(dynamic data) => {
      'success': true,
      'message': 'ok',
      'data': data,
    };

void main() {
  group('PurchaseApiService & PurchaseRepository', () {
    test('calls all 22 documented Purchase endpoints with auth and x-branch-id headers',
        () async {
      final calls = <String>[];
      final headersList = <Map<String, String>>[];

      final client = MockClient((req) async {
        calls.add('${req.method} ${req.url.path}');
        headersList.add(Map<String, String>.from(req.headers));
        final p = req.url.path;

        if (req.method == 'GET' && p.endsWith('/purchases/export')) {
          return http.Response('po_number,supplier,total\nPO-1,Alpha,590', 200);
        }
        if (req.method == 'GET' && p.endsWith('/purchases')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': '1',
                'purchase_number': 'PO-2026-001',
                'supplier_name': 'Alpha Traders',
                'grand_total': 590,
                'paid_amount': 0,
                'gst_total': 90,
                'status': 'Pending',
              }
            ])),
            200,
          );
        }
        if (req.method == 'POST' && p.endsWith('/purchases')) {
          return http.Response(
            jsonEncode(_ok({'id': '2', 'purchase_number': 'PO-2026-002', 'grand_total': 590})),
            201,
          );
        }
        if (req.method == 'PUT' && p.endsWith('/purchases/2')) {
          return http.Response(
            jsonEncode(_ok({'id': '2', 'purchase_number': 'PO-2026-002', 'grand_total': 600})),
            200,
          );
        }
        if (req.method == 'GET' && p.endsWith('/products')) {
          return http.Response(
            jsonEncode(_ok([{'id': '10', 'name': 'Bat', 'purchase_price': 50, 'tax_percentage': 18}])),
            200,
          );
        }
        if (req.method == 'GET' && p.endsWith('/stock')) {
          return http.Response(
            jsonEncode(_ok([{'id': '1', 'product_id': '10', 'product_name': 'Bat', 'quantity': 25}])),
            200,
          );
        }
        if (req.method == 'GET' && p.endsWith('/suppliers')) {
          return http.Response(
            jsonEncode(_ok([{'id': '5', 'name': 'Alpha Traders', 'gstin': '27AAAAA0000A1Z5'}])),
            200,
          );
        }
        if (req.method == 'GET' && p.endsWith('/suppliers/network')) {
          return http.Response(
            jsonEncode(_ok([{'id': '8', 'name': 'Net Supplier'}])),
            200,
          );
        }
        if (req.method == 'GET' && p.endsWith('/returns')) {
          return http.Response(
            jsonEncode(_ok([{'id': '1', 'return_number': 'RET-100', 'supplier_name': 'Alpha Traders', 'refund_amount': 100}])),
            200,
          );
        }
        if (req.method == 'GET' && p.endsWith('/warehouses')) {
          return http.Response(
            jsonEncode(_ok([{'id': 'W1', 'name': 'Main Godown'}])),
            200,
          );
        }
        if (req.method == 'GET' && p.endsWith('/settings')) {
          return http.Response(
            jsonEncode(_ok({'default_warehouse': 'Main Godown', 'purchase_prefix': 'PO'})),
            200,
          );
        }
        if (req.method == 'GET' && p.endsWith('/suppliers/5/chats')) {
          return http.Response(
            jsonEncode(_ok([{'id': 'C1', 'message': 'Dispatched'}])),
            200,
          );
        }
        return http.Response(jsonEncode(_ok({'ok': true})), 200);
      });

      final repo = PurchaseRepository(
        apiService: PurchaseApiService(
          client: client,
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'purchase-jwt',
        ),
      );
      const email = 'pura@cliks.test';
      const branch = 'BR-11';

      final list = await repo.getPurchases(accountEmail: email, branchId: branch);
      expect(list.first.purchaseNumber, 'PO-2026-001');
      await repo.createPurchase(payload: {'supplier_name': 'Alpha Traders'}, accountEmail: email, branchId: branch);
      await repo.updatePurchase(purchaseId: '2', payload: {'grand_total': 600}, accountEmail: email, branchId: branch);
      await repo.deletePurchase(purchaseId: '2', accountEmail: email, branchId: branch);
      await repo.recordPayment(purchaseId: '1', payload: {'amount': 590, 'payment_mode': 'UPI'}, accountEmail: email, branchId: branch);
      await repo.receiveGoods(purchaseId: '1', payload: {'received_quantity': 10}, accountEmail: email, branchId: branch);
      await repo.updateStockFromPurchase(purchaseId: '1', payload: {'quantity': 10}, accountEmail: email, branchId: branch);
      await repo.fulfillInternalRequisition(purchaseId: '1', payload: {'quantity': 5}, accountEmail: email, branchId: branch);
      await repo.supplierConfirm(purchaseId: '1', accountEmail: email, branchId: branch);
      await repo.buyerResponse(purchaseId: '1', action: 'accept', accountEmail: email, branchId: branch);
      await repo.sendWhatsapp(purchaseId: '1', accountEmail: email, branchId: branch);
      await repo.importPurchases(payload: {'rows': []}, accountEmail: email, branchId: branch);
      final csv = await repo.exportPurchases(accountEmail: email, branchId: branch);
      expect(csv, contains('PO-1'));
      final prods = await repo.getProducts(accountEmail: email, branchId: branch);
      expect(prods.first.name, 'Bat');
      final stk = await repo.getStock(accountEmail: email, branchId: branch);
      expect(stk.first.quantity, 25);
      final sups = await repo.getSuppliers(accountEmail: email, branchId: branch);
      expect(sups.first.name, 'Alpha Traders');
      final netSups = await repo.getNetworkSuppliers(accountEmail: email, branchId: branch);
      expect(netSups.first.isNetwork, isTrue);
      final rets = await repo.getReturns(accountEmail: email, branchId: branch);
      expect(rets.first.refundAmount, 100.0);
      final whs = await repo.getWarehouses(accountEmail: email, branchId: branch);
      expect(whs.first.name, 'Main Godown');
      final settings = await repo.getSettings(accountEmail: email, branchId: branch);
      expect(settings.defaultWarehouse, 'Main Godown');
      final chats = await repo.getSupplierChats(supplierId: '5', accountEmail: email, branchId: branch);
      expect(chats.first.message, 'Dispatched');
      await repo.sendSupplierChat(supplierId: '5', payload: {'message': 'Thanks'}, accountEmail: email, branchId: branch);

      expect(calls.length, 22);
      for (final h in headersList) {
        expect(h['Authorization'], 'Bearer purchase-jwt');
        expect(h['Accept'], 'application/json');
        expect(h['x-branch-id'], 'BR-11');
      }
    });

    test('handles 400, 401, 403, 404, 422, 500 and network errors cleanly', () async {
      for (final code in [400, 401, 403, 404, 422, 500]) {
        final service = PurchaseApiService(
          client: MockClient((_) async => http.Response(
                jsonEncode({'success': false, 'message': 'Err $code', 'error': 'E_$code'}),
                code,
              )),
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'jwt',
        );
        await expectLater(
          service.get('/purchases'),
          throwsA(isA<PurchaseApiException>().having((e) => e.statusCode, 'statusCode', code)),
        );
      }

      final netService = PurchaseApiService(
        client: MockClient((_) async => throw const SocketException('Offline')),
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'jwt',
      );
      await expectLater(
        netService.get('/purchases'),
        throwsA(isA<PurchaseApiException>().having((e) => e.errorCode, 'errorCode', 'NETWORK_ERROR')),
      );
    });
  });

  group('PurchaseStateNotifier account & branch isolation', () {
    test('clears previous account data immediately and discards stale responses', () async {
      final staleA = Completer<http.Response>();
      var isA = true;

      final client = MockClient((req) async {
        if (req.url.path.endsWith('/purchases')) {
          if (isA) return staleA.future;
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 'B-1',
                'purchase_number': 'PO-ACCT-B',
                'supplier_name': 'Supplier B',
                'grand_total': 2000,
                'gst_total': 360,
                'status': 'Pending',
              }
            ])),
            200,
          );
        }
        return http.Response(jsonEncode(_ok([])), 200);
      });

      final repo = PurchaseRepository(
        apiService: PurchaseApiService(
          client: client,
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'jwt',
        ),
      );

      final container = ProviderContainer(
        overrides: [
          activeAccountProvider.overrideWith((ref) => ref.watch(_testPurchaseAccountProvider)),
          purchaseRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      container.read(purchaseStateProvider);
      isA = false;
      container.read(_testPurchaseAccountProvider.notifier).state = const AccountModel(
        id: 'pur-b',
        name: 'Purchase Biz B',
        email: 'purb@cliks.test',
        avatarColor: Color(0xFF195BAC),
        isActive: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(container.read(purchaseStateProvider).purchases.data.single.purchaseNumber, 'PO-ACCT-B');

      // Complete stale A response late -> must be discarded
      staleA.complete(http.Response(
        jsonEncode(_ok([
          {'id': 'A-1', 'purchase_number': 'PO-STALE-A', 'grand_total': 9999}
        ])),
        200,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final state = container.read(purchaseStateProvider);
      expect(state.purchases.data.single.purchaseNumber, 'PO-ACCT-B');
      expect(state.outwardProcurement, 2000.0);
      expect(state.claimableItc, 360.0);
    });

    test('Incoming orders extraction & supplierConfirm keeps confirmed order in incomingOrders', () async {
      var confirmed = false;
      final client = MockClient((req) async {
        final p = req.url.path;
        if (p.endsWith('/purchases/INC-1/supplier-confirm') && req.method == 'POST') {
          confirmed = true;
          return http.Response(jsonEncode(_ok({'id': 'INC-1', 'status': 'Confirmed by You'})), 200);
        }
        if (p.endsWith('/purchases') && req.method == 'GET') {
          return http.Response(
            jsonEncode(_ok({
              'purchases': [
                {'id': 'PO-1', 'purchase_number': 'PO-OUT-1', 'supplier_name': 'Vendor X', 'grand_total': 1000},
              ],
              'incomingOrders': [
                {
                  'id': 'INC-1',
                  'purchase_number': 'CN-3983',
                  'buyer_name': 'daneshkumar2526',
                  'buyer_email': 'daneshkumar2526@bnxmail.com',
                  'grand_total': 36,
                  'status': confirmed ? 'Confirmed by You' : 'Awaiting Your Review',
                  'supplier_confirmed': confirmed,
                },
              ],
            })),
            200,
          );
        }
        return http.Response(jsonEncode(_ok([])), 200);
      });

      final repo = PurchaseRepository(
        apiService: PurchaseApiService(
          client: client,
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'jwt',
        ),
      );

      final container = ProviderContainer(
        overrides: [
          activeAccountProvider.overrideWith((ref) => ref.watch(_testPurchaseAccountProvider)),
          purchaseRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      await container.read(purchaseStateProvider.notifier).fetchPurchases(force: true);
      var state = container.read(purchaseStateProvider);
      expect(state.purchaseOrders.length, 1);
      expect(state.incomingOrders.length, 1);
      expect(state.incomingOrders.single.purchaseNumber, 'CN-3983');
      expect(state.incomingOrders.single.supplierConfirmed, isFalse);

      await container.read(purchaseStateProvider.notifier).supplierConfirm(
        purchaseId: 'INC-1',
        payload: const {'confirmed': true, 'response': 'Confirm Order', 'status': 'Confirmed by You'},
      );
      state = container.read(purchaseStateProvider);
      expect(state.incomingOrders.length, 1);
      expect(state.incomingOrders.single.supplierConfirmed, isTrue);
      expect(state.incomingOrders.single.status, 'Confirmed by You');
    });
  });

  group('PurchaseInvoicePage Widget Integration', () {
    Widget buildApp(ProviderContainer container) {
      return UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: PurchaseInvoicePage()),
        ),
      );
    }

    testWidgets('renders live API data on desktop and mobile with zero overflow and records payment',
        (tester) async {
      Map<String, dynamic>? recordedPayment;
      final client = MockClient((req) async {
        final p = req.url.path;
        if (req.method == 'GET' && p.endsWith('/purchases')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 'P-100',
                'purchase_number': 'PO-LIVE-100',
                'purchase_date': '2026-12-11',
                'due_date': '2026-12-25',
                'supplier_name': 'Live Alpha Suppliers',
                'supplier_gstin': '27AAAAA0000A1Z5',
                'order_type': 'BILL',
                'items': [
                  {'product_id': '10', 'name': 'Steel Rod', 'quantity': 10, 'unit_price': 100, 'tax_percentage': 18}
                ],
                'grand_total': 1180,
                'paid_amount': 180,
                'gst_total': 180,
                'status': 'CONFIRMED BY SUPPLIER',
              }
            ])),
            200,
          );
        }
        if (req.method == 'POST' && p.endsWith('/purchases/P-100/payments')) {
          recordedPayment = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(jsonEncode(_ok({'paid_amount': 1180})), 200);
        }
        if (req.method == 'GET' && p.endsWith('/returns')) {
          return http.Response(jsonEncode(_ok([])), 200);
        }
        if (req.method == 'GET' && p.endsWith('/warehouses')) {
          return http.Response(jsonEncode(_ok([{'id': 'W1', 'name': 'Live Warehouse'}])), 200);
        }
        return http.Response(jsonEncode(_ok([])), 200);
      });

      final repo = PurchaseRepository(
        apiService: PurchaseApiService(
          client: client,
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'jwt',
        ),
      );

      for (final size in [const Size(1280, 900), const Size(360, 800)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        final container = ProviderContainer(
          overrides: [
          standardPlan,
            activeAccountProvider.overrideWithValue(
              const AccountModel(
                id: 'live-pur',
                name: 'Live Purchase Biz',
                email: 'livepur@cliks.test',
                avatarColor: Color(0xFF195BAC),
                isActive: true,
              ),
            ),
            purchaseRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pumpWidget(buildApp(container));
        await tester.pumpAndSettle();

        expect(find.text('PO-LIVE-100', skipOffstage: false), findsWidgets);
        expect(find.text('Live Alpha Suppliers', skipOffstage: false), findsWidgets);
        expect(find.text('PO-9348', skipOffstage: false), findsNothing);
        expect(find.text('13,84,608', skipOffstage: false), findsNothing);
        expect(find.text('2,03,584.11', skipOffstage: false), findsNothing);
        expect(tester.takeException(), isNull);

        if (size.width >= 1200) {
          await tester.tap(find.text('Purchase Bills & Invoices'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Pay Balance'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Confirm Payment'));
          await tester.pumpAndSettle();
          expect(recordedPayment?['amount'], 1000);
          expect(tester.takeException(), isNull);

          // Verify New Supplier Return dialog opens without dropdown assertion errors
          final returnsTab = find.text('Purchase Returns (Suppliers)');
          await tester.ensureVisible(returnsTab);
          await tester.tap(returnsTab);
          await tester.pumpAndSettle();
          final newReturnBtn = find.text('New Supplier Return');
          await tester.ensureVisible(newReturnBtn);
          await tester.tap(newReturnBtn);
          await tester.pumpAndSettle();
          expect(find.text('Log Purchase Return (Debit Note)'), findsOneWidget);
          expect(tester.takeException(), isNull);
          Navigator.of(tester.element(find.text('Log Purchase Return (Debit Note)'))).pop();
          await tester.pumpAndSettle();
        }
      }
      addTearDown(tester.view.resetPhysicalSize);
    });
  });
}
