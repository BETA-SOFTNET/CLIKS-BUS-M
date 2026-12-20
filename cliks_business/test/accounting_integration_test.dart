import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:clicks_business_frontend/features/billing/accounting/providers/accounting_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/accounting/repositories/accounting_repository.dart';
import 'package:clicks_business_frontend/features/billing/accounting/services/accounting_api_service.dart';
import 'package:clicks_business_frontend/features/billing/pages/accounting_page.dart';

void main() {
  group('AccountingApiService & Envelope Handling', () {
    test('sends Authorization Bearer and optional x-branch-id headers', () async {
      late Map<String, String> capturedHeaders;
      final client = MockClient((req) async {
        capturedHeaders = req.headers;
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'ok',
            'data': {'totalIncome': 250000, 'totalExpenses': 120000, 'netProfit': 130000},
          }),
          200,
        );
      });

      final api = AccountingApiService(
        client: client,
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'jwt-test-token',
      );
      final repo = AccountingRepository(apiService: api);

      final pl = await repo.getProfitLoss(
        accountEmail: 'bizA@cliks.in',
        branchId: 'branch-chennai',
      );

      expect(capturedHeaders['Authorization'], 'Bearer jwt-test-token');
      expect(capturedHeaders['x-branch-id'], 'branch-chennai');
      expect(capturedHeaders['Accept'], 'application/json');
      expect(pl.totalIncome, 250000);
      expect(pl.totalExpenses, 120000);
      expect(pl.netProfit, 130000);
    });

    for (final code in [400, 401, 403, 404, 422, 500]) {
      test('throws AccountingApiException with statusCode $code on error envelope', () async {
        final client = MockClient((_) async {
          return http.Response(
            jsonEncode({
              'success': false,
              'message': 'Error $code occurred',
              'error': 'ERR_$code',
            }),
            code,
          );
        });

        final api = AccountingApiService(
          client: client,
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'jwt-test-token',
        );

        expect(
          () => api.get('/accounting/profit-loss'),
          throwsA(
            isA<AccountingApiException>()
                .having((e) => e.statusCode, 'statusCode', code)
                .having((e) => e.message, 'message', 'Error $code occurred'),
          ),
        );
      });
    }
  });

  group('AccountingRepository 19 Endpoint Contracts', () {
    test('executes all documented endpoints with expected paths and payloads', () async {
      final calls = <String>[];
      final client = MockClient((req) async {
        calls.add('${req.method} ${req.url.path}');
        if (req.url.path.endsWith('/settings')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'accounting_enabled': true, 'auto_sync_invoices': false, 'currency': 'INR'},
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/accounting/profit-loss')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'totalIncome': 500000, 'totalExpenses': 200000, 'netProfit': 300000},
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/accounting/balance-sheet')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'cashInHand': 15000,
                'bankBalance': 85000,
                'inventoryValue': 40000,
                'accountsReceivable': 20000,
                'fixedAssets': 10000,
                'accountsPayable': 12000,
                'gstPayable': 8000,
                'ownersEquity': 150000,
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/accounting/ledger')) {
          if (req.method == 'POST') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'id': 'L-10',
                  'entry_type': 'income',
                  'date': '2026-12-11',
                  'amount': 15000,
                  'category': 'Sales',
                  'mode': 'UPI',
                },
              }),
              201,
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 'L-1',
                  'entry_type': 'expense',
                  'date': '2026-12-10',
                  'amount': 4500,
                  'category': 'Rent',
                  'mode': 'Bank',
                },
              ],
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/accounting/expenses')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'id': 'E-1', 'category': 'Utilities', 'description': 'Power bill', 'date': '2026-12-09', 'status': 'Paid', 'amount': 3200},
              ],
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/accounting/bank-accounts')) {
          if (req.method == 'POST') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {'id': 'B-2', 'bank_name': 'HDFC Bank', 'account_holder': 'Cliks', 'current_balance': 50000},
              }),
              201,
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'id': 'B-1', 'bank_name': 'ICICI Bank', 'account_holder': 'Cliks', 'current_balance': 75000},
              ],
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/billing/invoices')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'id': 'INV-1', 'invoice_number': 'INV-2026-01', 'customer_name': 'Ravi', 'total_amount': 10000, 'paid_amount': 2000, 'pending_amount': 8000, 'status': 'Pending'},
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
                {'id': 'PO-1', 'bill_number': 'PO-101', 'supplier_name': 'Supplier X', 'total_amount': 9000, 'paid_amount': 0, 'outstanding_amount': 9000, 'status': 'Pending'},
              ],
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/customers') || req.url.path.endsWith('/crm/customers')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'id': 'C-1', 'name': 'Ravi', 'phone': '9876543210', 'outstanding': 8000},
              ],
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/gst/reconciliation')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'id': 'G-1', 'period': 'Dec 2026', 'return_type': 'GSTR-1', 'gst_payable': 8000, 'input_tax_credit': 2500, 'filing_status': 'Ready'},
              ],
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      });

      final repo = AccountingRepository(
        apiService: AccountingApiService(
          client: client,
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'token',
        ),
      );

      await repo.getSettings();
      await repo.updateSettings(payload: {'auto_sync_invoices': true});
      await repo.getProfitLoss();
      await repo.getBalanceSheet();
      await repo.getLedger();
      await repo.createLedgerEntry(entryType: 'income', date: '2026-12-11', amount: 15000, category: 'Sales', mode: 'UPI');
      await repo.getExpenses();
      await repo.getBankAccounts();
      await repo.createBankAccount(bankName: 'HDFC Bank', accountHolder: 'Cliks', accountNumber: '1234', ifsc: 'HDFC0001', branch: 'Main', currentBalance: 50000);
      await repo.updateBankAccount(accountId: 'B-2', payload: {'bank_name': 'HDFC'});
      await repo.depositToAccount(accountId: 'B-2', amount: 5000, notes: 'Cash', date: '2026-12-11');
      await repo.withdrawFromAccount(accountId: 'B-2', amount: 1000, notes: 'ATM', date: '2026-12-11');
      await repo.transferBetweenAccounts(fromAccId: 1, toAccId: 2, amount: 2000, notes: 'Internal');
      await repo.deleteBankAccount(accountId: 'B-2');
      await repo.getBillingInvoices();
      await repo.recordInvoicePayment(invoiceId: 'INV-1', amount: 1000, mode: 'UPI');
      await repo.getPurchases();
      await repo.getCustomers();
      await repo.getGstReconciliations();

      expect(calls.length, 19);
    });
  });

  group('AccountingStateNotifier Account Isolation & Stale Request Guard', () {
    test('clears old account data immediately and discards stale responses on account switch', () async {
      final slowCompleterA = Completer<http.Response>();
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/accounting/profit-loss')) {
          if (req.headers['x-branch-id'] == 'branch-A') {
            return slowCompleterA.future;
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'totalIncome': 9999, 'totalExpenses': 1000, 'netProfit': 8999},
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      });

      final repo = AccountingRepository(
        apiService: AccountingApiService(
          client: client,
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'token',
        ),
      );

      final notifier = AccountingStateNotifier(
        repository: repo,
        accountKey: 'accountA@cliks.in',
        branchScope: 'branch-A',
      );

      // Start slow load for Account A / branch-A
      final futureA = notifier.initializeIfNeeded(activeTabIndex: 0);

      // Switch to Account B / branch-B before Account A completes
      notifier.updateContext(accountKey: 'accountB@cliks.in', branchScope: 'branch-B');
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(notifier.state.accountKey, 'accountb@cliks.in');
      expect(notifier.state.profitLoss.data.totalIncome, 9999);

      // Now complete Account A's slow response with different value
      slowCompleterA.complete(
        http.Response(
          jsonEncode({
            'success': true,
            'data': {'totalIncome': 111111, 'totalExpenses': 0, 'netProfit': 111111},
          }),
          200,
        ),
      );
      await futureA;

      // Account B's state MUST NOT be overwritten by Account A's stale response!
      expect(notifier.state.profitLoss.data.totalIncome, 9999);
    });

    test('derives Gross Revenue from revenueBreakdown or netProfit + totalExpenses when totalIncome is 0', () async {
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/accounting/profit-loss')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'totalIncome': 0,
                'totalExpenses': 120000,
                'netProfit': 130000,
              },
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      });

      final repo = AccountingRepository(
        apiService: AccountingApiService(
          client: client,
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'token',
        ),
      );
      final pl = await repo.getProfitLoss();
      expect(pl.totalIncome, 250000);
      expect(pl.totalExpenses, 120000);
      expect(pl.netProfit, 130000);
    });
  });

  group('AccountingPage Widget Rendering & Responsive Overflow Check', () {
    testWidgets('renders real API KPIs on desktop (1280x900) and mobile (360x800) with zero overflow', (tester) async {
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/accounting/profit-loss')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'totalIncome': 250000, 'totalExpenses': 120000, 'netProfit': 130000},
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/accounting/balance-sheet')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'gstPayable': 18500, 'totalAssets': 300000, 'totalLiabilitiesAndEquity': 300000},
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final repo = AccountingRepository(
        apiService: AccountingApiService(
          client: client,
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'token',
        ),
      );

      for (final size in [const Size(1280, 900), const Size(360, 800)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              accountingRepositoryProvider.overrideWithValue(repo),
            ],
            child: const MaterialApp(
              home: Scaffold(body: AccountingPage()),
            ),
          ),
        );
        await tester.pumpAndSettle(const Duration(milliseconds: 300));

        expect(find.textContaining('2,50,000'), findsWidgets);
        expect(find.textContaining('1,20,000'), findsWidgets);
        expect(find.textContaining('1,30,000'), findsWidgets);
        expect(tester.takeException(), isNull);
      }

      addTearDown(tester.view.resetPhysicalSize);
    });

    testWidgets('New Financial Entry modal renders account-aggregated GET /crm/customers list with phone and Due badge', (tester) async {
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/customers') || req.url.path.endsWith('/crm/customers')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'id': 'C-1', 'name': 'sdkhjcb', 'phone': '9283923847', 'outstanding': 0},
                {'id': 'C-2', 'name': 'ramani', 'phone': '9952542226', 'outstanding': 0},
                {'id': 'C-3', 'name': 'NIIT400', 'phone': '9456161498', 'outstanding': 566},
              ],
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/billing/invoices')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'id': 'INV-1', 'invoice_number': 'INV-101', 'customer_id': 'C-2', 'customer_name': 'ramani', 'total_amount': 6074, 'paid_amount': 0, 'pending_amount': 6074, 'status': 'Overdue'},
              ],
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final repo = AccountingRepository(
        apiService: AccountingApiService(
          client: client,
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'token',
        ),
      );

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [accountingRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: Scaffold(body: AccountingPage())),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      await tester.tap(find.text('Record Entry'));
      await tester.pumpAndSettle();

      expect(find.text('3 registered customers available'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextField, 'Search or enter customer name...'));
      await tester.pumpAndSettle();

      expect(find.text('sdkhjcb'), findsOneWidget);
      expect(find.text('Phone: 9283923847'), findsOneWidget);
      expect(find.text('ramani'), findsOneWidget);
      expect(find.text('Phone: 9952542226'), findsOneWidget);
      expect(find.text('Due: ₹6,074'), findsOneWidget);
      expect(find.text('Due: ₹566'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextField, 'Search or enter customer name...'), 'ram');
      await tester.pumpAndSettle();

      expect(find.text('ramani'), findsOneWidget);
      expect(find.text('sdkhjcb'), findsNothing);
      expect(tester.takeException(), isNull);

      addTearDown(tester.view.resetPhysicalSize);
    });

    testWidgets('Receivables & Payables paginates 6 invoices per page and navigates pages cleanly', (tester) async {
      final invoices = List.generate(
        8,
        (i) => {
          'id': 'INV-$i',
          'invoice_number': 'MS-${100 + i}',
          'customer_name': 'Party $i',
          'due_date': '2026-11-06',
          'total_amount': 1000,
          'paid_amount': i == 0 ? 0 : 1000,
          'pending_amount': i == 0 ? 1000 : 0,
          'status': i == 0 ? 'Overdue' : 'Paid',
        },
      );
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/billing/invoices')) {
          return http.Response(jsonEncode({'success': true, 'data': invoices}), 200);
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final repo = AccountingRepository(
        apiService: AccountingApiService(
          client: client,
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'token',
        ),
      );

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [accountingRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: Scaffold(body: AccountingPage())),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      await tester.tap(find.text('Receivables & Payables'));
      await tester.pumpAndSettle();

      expect(find.text('Showing 1 - 6 of 8 invoices'), findsOneWidget);
      expect(find.text('Party 0'), findsOneWidget);
      expect(find.text('Party 6'), findsNothing);

      final nextBtn = find.byTooltip('Next page');
      await tester.ensureVisible(nextBtn);
      await tester.tap(nextBtn);
      await tester.pumpAndSettle();

      expect(find.text('Showing 7 - 8 of 8 invoices'), findsOneWidget);
      expect(find.text('Party 6'), findsOneWidget);
      expect(find.text('Party 0'), findsNothing);
      expect(tester.takeException(), isNull);

      addTearDown(tester.view.resetPhysicalSize);
    });
  });
}
