import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/models/account_model.dart';
import 'package:clicks_business_frontend/features/purchases/pages/suppliers_page.dart';
import 'package:clicks_business_frontend/features/purchases/suppliers/providers/supplier_state_provider.dart';
import 'package:clicks_business_frontend/features/purchases/suppliers/repositories/supplier_repository.dart';
import 'package:clicks_business_frontend/features/purchases/suppliers/services/supplier_api_service.dart';

Map<String, dynamic> _ok(dynamic data) => {'success': true, 'data': data};

final _testSupplierAccountProvider = StateProvider<AccountModel>(
  (ref) => const AccountModel(
    id: 'sup-a',
    name: 'Supplier Biz A',
    email: 'supa@cliks.test',
    avatarColor: Color(0xFF195BAC),
    isActive: true,
  ),
);

void main() {
  group('SupplierApiService & SupplierRepository', () {
    test('calls all 14 documented Supplier endpoints + GET /purchases with auth and x-branch-id', () async {
      final calls = <String>[];
      final client = MockClient((req) async {
        expect(req.headers['Authorization'], 'Bearer test-jwt');
        expect(req.headers['x-branch-id'], 'BR-22');
        calls.add('${req.method} ${req.url.path}');

        final p = req.url.path;
        if (p.endsWith('/suppliers') && req.method == 'GET') {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 1,
                'name': 'Alpha Traders',
                'company': 'Alpha Traders Pvt Ltd',
                'phone': '9876543210',
                'email': 'alpha@bnxmail.com',
                'gstin': '27AAAAA0000A1Z5',
                'pan': 'AAAAA0000A',
                'credit_limit': 50000,
                'outstanding_balance': 590,
                'advance_balance': 0,
              },
            ])),
            200,
          );
        }
        if (p.endsWith('/suppliers') && req.method == 'POST') {
          return http.Response(
            jsonEncode(_ok({'id': 2, 'name': 'Beta Supply', 'outstanding_balance': 0})),
            201,
          );
        }
        if (p.endsWith('/suppliers/2') && req.method == 'PUT') {
          return http.Response(
            jsonEncode(_ok({'id': 2, 'name': 'Beta Supply Updated'})),
            200,
          );
        }
        if (p.endsWith('/suppliers/2') && req.method == 'DELETE') {
          return http.Response(jsonEncode(_ok({'deleted': true})), 200);
        }
        if (p.endsWith('/suppliers/1/ledger') && req.method == 'GET') {
          return http.Response(
            jsonEncode(_ok({
              'opening_balance': 0,
              'closing_balance': 590,
              'ledger': [
                {
                  'id': 'L1',
                  'date': '2026-12-11',
                  'description': 'PO-1',
                  'debit': 590,
                  'running_balance': 590,
                },
              ],
            })),
            200,
          );
        }
        if (p.endsWith('/suppliers/1/payments') && req.method == 'POST') {
          return http.Response(jsonEncode(_ok({'paid': true})), 200);
        }
        if (p.endsWith('/suppliers/import') && req.method == 'POST') {
          return http.Response(
            jsonEncode(_ok({'imported': 1, 'failed': 0, 'duplicates': 0})),
            200,
          );
        }
        if (p.endsWith('/suppliers/export') && req.method == 'GET') {
          return http.Response('name,phone,outstanding_balance\nAlpha Traders,9876543210,590', 200);
        }
        if (p.endsWith('/suppliers/1/chats') && req.method == 'GET') {
          return http.Response(
            jsonEncode(_ok([
              {'id': 'C1', 'sender': 'Alpha Traders', 'message': 'Dispatched'},
            ])),
            200,
          );
        }
        if (p.endsWith('/suppliers/1/chats') && req.method == 'POST') {
          return http.Response(
            jsonEncode(_ok({'id': 'C2', 'sender': 'You', 'message': 'Thanks'})),
            201,
          );
        }
        if (p.endsWith('/suppliers/1/balance-alert') && req.method == 'POST') {
          return http.Response(jsonEncode(_ok({'sent': true})), 200);
        }
        if (p.endsWith('/suppliers/auto-reminders') && req.method == 'POST') {
          return http.Response(jsonEncode(_ok({'dispatched': 1})), 200);
        }
        if (p.endsWith('/suppliers/1/send-email') && req.method == 'POST') {
          return http.Response(jsonEncode(_ok({'sent': true})), 200);
        }
        if (p.endsWith('/compliance/verify-gstin') && req.method == 'POST') {
          return http.Response(
            jsonEncode(_ok({
              'valid': true,
              'legal_name': 'Alpha Traders Pvt Ltd',
              'status': 'Active',
              'state': 'Maharashtra',
            })),
            200,
          );
        }
        if (p.endsWith('/purchases') && req.method == 'GET') {
          return http.Response(
            jsonEncode(_ok([
              {'id': 'PO-1', 'supplier_id': '1', 'supplier_name': 'Alpha Traders', 'grand_total': 590, 'paid_amount': 0, 'due_date': '2026-12-01', 'status': 'Pending'},
            ])),
            200,
          );
        }
        return http.Response(jsonEncode({'success': false, 'message': 'Unexpected $p'}), 404);
      });

      final repo = SupplierRepository(
        apiService: SupplierApiService(
          client: client,
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'test-jwt',
        ),
      );

      final suppliers = await repo.getSuppliers(branchId: 'BR-22');
      expect(suppliers.single.name, 'Alpha Traders');

      final created = await repo.createSupplier(
        payload: {'name': 'Beta Supply'},
        branchId: 'BR-22',
      );
      expect(created.id, '2');

      final updated = await repo.updateSupplier(
        supplierId: '2',
        payload: {'name': 'Beta Supply Updated'},
        branchId: 'BR-22',
      );
      expect(updated.name, 'Beta Supply Updated');

      await repo.deleteSupplier(supplierId: '2', branchId: 'BR-22');

      final ledger = await repo.getSupplierLedger(supplierId: '1', branchId: 'BR-22');
      expect(ledger.entries.single.runningBalance, 590.0);

      await repo.recordSupplierPayment(
        supplierId: '1',
        payload: {'amount': 590, 'payment_mode': 'Bank Transfer'},
        branchId: 'BR-22',
      );

      final imp = await repo.importSuppliers(payload: {'suppliers': []}, branchId: 'BR-22');
      expect(imp.importedCount, 1);

      final csv = await repo.exportSuppliers(branchId: 'BR-22');
      expect(csv, contains('Alpha Traders'));

      final chats = await repo.getSupplierChats(supplierId: '1', branchId: 'BR-22');
      expect(chats.single.message, 'Dispatched');

      final sentChat = await repo.sendSupplierChat(
        supplierId: '1',
        payload: {'message': 'Thanks'},
        branchId: 'BR-22',
      );
      expect(sentChat.message, 'Thanks');

      await repo.triggerBalanceAlert(supplierId: '1', branchId: 'BR-22');
      await repo.dispatchAutoReminders(branchId: 'BR-22');
      await repo.sendEmailReminder(supplierId: '1', branchId: 'BR-22');

      final gst = await repo.verifyGstin(gstin: '27AAAAA0000A1Z5', branchId: 'BR-22');
      expect(gst.isValid, isTrue);
      expect(gst.legalName, 'Alpha Traders Pvt Ltd');

      final purchases = await repo.getPurchasesForAging(branchId: 'BR-22');
      expect(purchases.single.grandTotal, 590.0);

      expect(calls, containsAll([
        'GET /api/v1/suppliers',
        'POST /api/v1/suppliers',
        'PUT /api/v1/suppliers/2',
        'DELETE /api/v1/suppliers/2',
        'GET /api/v1/suppliers/1/ledger',
        'POST /api/v1/suppliers/1/payments',
        'POST /api/v1/suppliers/import',
        'GET /api/v1/suppliers/export',
        'GET /api/v1/suppliers/1/chats',
        'POST /api/v1/suppliers/1/chats',
        'POST /api/v1/suppliers/1/balance-alert',
        'POST /api/v1/suppliers/auto-reminders',
        'POST /api/v1/suppliers/1/send-email',
        'POST /api/v1/compliance/verify-gstin',
        'GET /api/v1/purchases',
      ]));
    });

    test('handles 401, 404, 422, 500 and network failures cleanly', () async {
      for (final code in [401, 404, 422, 500]) {
        final client = MockClient((_) async => http.Response(
              jsonEncode({'success': false, 'message': 'Err $code', 'error': 'E_$code'}),
              code,
            ));
        final repo = SupplierRepository(
          apiService: SupplierApiService(
            client: client,
            baseUrl: 'https://api.cliksbusiness.com/api/v1',
            tokenResolver: (_) async => 'jwt',
          ),
        );
        await expectLater(
          () => repo.getSuppliers(),
          throwsA(isA<SupplierApiException>().having((e) => e.statusCode, 'statusCode', code)),
        );
      }

      final netFail = SupplierRepository(
        apiService: SupplierApiService(
          client: MockClient((_) async => throw Exception('No network')),
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'jwt',
        ),
      );
      await expectLater(() => netFail.getSuppliers(), throwsA(isA<SupplierApiException>()));
    });
  });

  group('SupplierStateNotifier account isolation, ledger switching & aging', () {
    test('clears previous account data on switch and prevents rapid ledger race condition', () async {
      final staleA = Completer<http.Response>();
      final slowLedgerA = Completer<http.Response>();
      var isAcctA = true;

      final client = MockClient((req) async {
        final p = req.url.path;
        if (p.endsWith('/suppliers/A-1/ledger')) {
          return slowLedgerA.future;
        }
        if (p.endsWith('/suppliers/B-1/ledger')) {
          return http.Response(
            jsonEncode(_ok({
              'ledger': [
                {'id': 'LB1', 'date': '2026-12-10', 'description': 'Ledger B Item', 'debit': 2000, 'running_balance': 2000},
              ],
            })),
            200,
          );
        }
        if (p.endsWith('/suppliers')) {
          if (isAcctA) return staleA.future;
          return http.Response(
            jsonEncode(_ok([
              {'id': 'B-1', 'name': 'Vendor B', 'outstanding_balance': 2000, 'advance_balance': 500},
            ])),
            200,
          );
        }
        if (p.endsWith('/purchases')) {
          final now = DateTime.now();
          final d15 = now.subtract(const Duration(days: 15)).toIso8601String().split('T').first;
          final d45 = now.subtract(const Duration(days: 45)).toIso8601String().split('T').first;
          final d75 = now.subtract(const Duration(days: 75)).toIso8601String().split('T').first;
          final futureDue = now.add(const Duration(days: 10)).toIso8601String().split('T').first;
          return http.Response(
            jsonEncode(_ok([
              {'id': 'P1', 'supplier_id': 'B-1', 'supplier_name': 'Vendor B', 'grand_total': 1000, 'paid_amount': 200, 'due_date': d15, 'status': 'Pending'},
              {'id': 'P2', 'supplier_id': 'B-1', 'supplier_name': 'Vendor B', 'grand_total': 500, 'paid_amount': 0, 'due_date': d45, 'status': 'Pending'},
              {'id': 'P3', 'supplier_id': 'B-1', 'supplier_name': 'Vendor B', 'grand_total': 300, 'paid_amount': 0, 'due_date': d75, 'status': 'Pending'},
              {'id': 'P4', 'supplier_id': 'B-1', 'supplier_name': 'Vendor B', 'grand_total': 900, 'paid_amount': 0, 'due_date': futureDue, 'status': 'Pending'},
              {'id': 'P5', 'supplier_id': 'B-1', 'supplier_name': 'Vendor B', 'grand_total': 700, 'paid_amount': 0, 'due_date': d75, 'status': 'Cancelled'},
            ])),
            200,
          );
        }
        return http.Response(jsonEncode(_ok([])), 200);
      });

      final repo = SupplierRepository(
        apiService: SupplierApiService(
          client: client,
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'jwt',
        ),
      );

      final container = ProviderContainer(
        overrides: [
          activeAccountProvider.overrideWith((ref) => ref.watch(_testSupplierAccountProvider)),
          supplierRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      container.read(supplierStateProvider);
      isAcctA = false;
      container.read(_testSupplierAccountProvider.notifier).state = const AccountModel(
        id: 'sup-b',
        name: 'Supplier Biz B',
        email: 'supb@cliks.test',
        avatarColor: Color(0xFF195BAC),
        isActive: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(container.read(supplierStateProvider).suppliers.data.single.name, 'Vendor B');

      // Stale A arrives late -> must be ignored
      staleA.complete(http.Response(
        jsonEncode(_ok([
          {'id': 'A-1', 'name': 'Stale Vendor A', 'outstanding_balance': 99999},
        ])),
        200,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(container.read(supplierStateProvider).suppliers.data.single.name, 'Vendor B');

      // Aging verification (excluding future due & cancelled)
      final aging = container.read(supplierStateProvider).agingSummary;
      expect(aging.bucket0To30, 800.0);
      expect(aging.bucket31To60, 500.0);
      expect(aging.bucket61Plus, 300.0);
      expect(container.read(supplierStateProvider).totalProcuredValue, 2700.0);

      // Race condition test: start ledger A (slow), switch immediately to B (fast), then complete A late
      final notifier = container.read(supplierStateProvider.notifier);
      unawaited(notifier.selectLedgerSupplier('A-1', force: true));
      await notifier.selectLedgerSupplier('B-1', force: true);
      slowLedgerA.complete(http.Response(
        jsonEncode(_ok({
          'ledger': [
            {'id': 'LA1', 'date': '2026-12-01', 'description': 'Stale A Entry', 'debit': 9999, 'running_balance': 9999},
          ],
        })),
        200,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final finalState = container.read(supplierStateProvider);
      expect(finalState.selectedLedgerSupplierId, 'B-1');
      expect(finalState.ledger.data?.entries.single.description, 'Ledger B Item');
    });
  });

  group('SuppliersPage Widget Integration', () {
    testWidgets('renders live suppliers on desktop and mobile, supports payment, alert, register & zero overflow', (tester) async {
      Map<String, dynamic>? recordedPayment;
      final client = MockClient((req) async {
        final p = req.url.path;
        if (p.endsWith('/suppliers') && req.method == 'GET') {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 'S-100',
                'supplier_code': 'SUP-100',
                'name': 'Live Vendor One',
                'phone': '9900112233',
                'email': 'livevendor@bnxmail.com',
                'gstin': '27AABCT1234F1Z5',
                'pan': 'AABCT1234F',
                'credit_limit': 100000,
                'outstanding_balance': 4500,
              },
            ])),
            200,
          );
        }
        if (p.endsWith('/suppliers/S-100/ledger') && req.method == 'GET') {
          return http.Response(
            jsonEncode(_ok({
              'ledger': [
                {'id': 'E1', 'date': '2026-12-10', 'description': 'Bill #501', 'debit': 4500, 'running_balance': 4500},
              ],
            })),
            200,
          );
        }
        if (p.endsWith('/suppliers/S-100/payments') && req.method == 'POST') {
          recordedPayment = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(jsonEncode(_ok({'paid': true})), 200);
        }
        if (p.endsWith('/suppliers/S-100/balance-alert') && req.method == 'POST') {
          return http.Response(jsonEncode(_ok({'sent': true})), 200);
        }
        if (p.endsWith('/purchases') && req.method == 'GET') {
          return http.Response(
            jsonEncode(_ok([
              {'id': 'P1', 'supplier_id': 'S-100', 'supplier_name': 'Live Vendor One', 'grand_total': 4500, 'paid_amount': 0, 'due_date': '2026-12-01', 'status': 'Pending'},
            ])),
            200,
          );
        }
        return http.Response(jsonEncode(_ok([])), 200);
      });

      final repo = SupplierRepository(
        apiService: SupplierApiService(
          client: client,
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'jwt',
        ),
      );

      Widget buildApp(ProviderContainer c) => UncontrolledProviderScope(
            container: c,
            child: const MaterialApp(home: Scaffold(body: SuppliersPage())),
          );

      for (final size in const [Size(1280, 900), Size(360, 800)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        final container = ProviderContainer(
          overrides: [
            activeAccountProvider.overrideWithValue(
              const AccountModel(
                id: 'live-sup',
                name: 'Live Biz',
                email: 'live@cliks.test',
                avatarColor: Color(0xFF195BAC),
                isActive: true,
              ),
            ),
            supplierRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pumpWidget(buildApp(container));
        await tester.pumpAndSettle();

        expect(find.text('Live Vendor One', skipOffstage: false), findsWidgets);
        // Ensure old hardcoded seed values never appear
        expect(find.text('86,23,901', skipOffstage: false), findsNothing);
        expect(find.text('jeni fancy 5050', skipOffstage: false), findsNothing);
        expect(tester.takeException(), isNull);

        if (size.width >= 1200) {
          // Switch to Ledger tab, select vendor, record payment, and trigger alert
          final ledgerTab = find.text('Running Ledger Statements');
          await tester.ensureVisible(ledgerTab);
          await tester.tap(ledgerTab);
          await tester.pumpAndSettle();
          final vendorCard = find.text('Live Vendor One').last;
          await tester.ensureVisible(vendorCard);
          await tester.tap(vendorCard);
          await tester.pumpAndSettle();
          expect(find.text('Bill #501'), findsOneWidget);

          final payBtn = find.text('Record Payment');
          await tester.ensureVisible(payBtn);
          await tester.tap(payBtn);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Confirm Payment'));
          await tester.pumpAndSettle();
          expect(recordedPayment?['amount'], 4500);

          final alertBtn = find.text('⚡ Auto-Trigger Alert');
          await tester.ensureVisible(alertBtn);
          await tester.tap(alertBtn);
          await tester.pumpAndSettle();
          expect(find.text('⚡ Automated Balance Alert Triggered!'), findsOneWidget);
          await tester.tap(find.text('Got it'));
          await tester.pumpAndSettle();
        }
      }
      addTearDown(tester.view.resetPhysicalSize);
    });
  });
}
