import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/models/account_model.dart';
import 'package:clicks_business_frontend/features/billing/expenses/providers/expenses_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/expenses/repositories/expenses_repository.dart';
import 'package:clicks_business_frontend/features/billing/expenses/services/expenses_api_service.dart';
import 'package:clicks_business_frontend/features/billing/pages/expenses_page.dart';
import 'package:clicks_business_frontend/features/navigation/widgets/macos_showroom_menu_card.dart';

final _testAccountProvider = StateProvider<AccountModel>(
  (ref) => const AccountModel(
    id: 'acct-a',
    name: 'Account A',
    email: 'acctA@cliks.test',
    avatarColor: Color(0xFF195BAC),
    isActive: true,
  ),
);

Map<String, dynamic> _ok(dynamic data, [String message = 'OK']) => {
      'success': true,
      'message': message,
      'data': data,
    };

void main() {
  group('ExpensesApiService & ExpensesRepository', () {
    test('calls all 18 documented endpoints with auth and x-branch-id headers',
        () async {
      final calls = <String>[];
      final capturedHeaders = <Map<String, String>>[];
      final capturedBodies = <String, dynamic>{};

      final client = MockClient((request) async {
        calls.add('${request.method} ${request.url.path}');
        capturedHeaders.add(Map<String, String>.from(request.headers));
        if (request.body.isNotEmpty) {
          capturedBodies['${request.method} ${request.url.path}'] =
              jsonDecode(request.body);
        }

        final path = request.url.path;
        if (request.method == 'GET' && path.endsWith('/expenses')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 1,
                'voucher_no': 'EXP-101',
                'title': 'Office Rent',
                'category': 'Rent',
                'amount': 15000,
                'itc_claim': 1800,
                'date': '2026-12-11',
                'payment_mode': 'Bank Transfer',
              }
            ])),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/expenses')) {
          return http.Response(
            jsonEncode(_ok({
              'id': 2,
              'voucher_no': 'EXP-102',
              'title': 'Office Rent',
              'category': 'Rent',
              'amount': 15000,
              'date': '2026-12-11',
              'payment_mode': 'Bank Transfer',
            })),
            201,
          );
        }
        if (request.method == 'GET' && path.endsWith('/expenses/budgets')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 10,
                'category': 'Marketing',
                'limit_amount': 50000,
                'actual_spent': 10000,
                'period': 'monthly',
              }
            ])),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/expenses/budgets')) {
          return http.Response(
            jsonEncode(_ok({'id': 11, 'category': 'Marketing', 'limit_amount': 50000})),
            201,
          );
        }
        if (request.method == 'PUT' && path.endsWith('/expenses/budgets/10')) {
          return http.Response(
            jsonEncode(_ok({'id': 10, 'category': 'Marketing', 'limit_amount': 60000})),
            200,
          );
        }
        if (request.method == 'DELETE' && path.endsWith('/expenses/budgets/10')) {
          return http.Response(jsonEncode(_ok({'deleted': true})), 200);
        }
        if (request.method == 'GET' && path.endsWith('/expenses/reimbursements')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 358,
                'employee_name': 'Asha',
                'employee_code': 'CLK-0033',
                'travel_expense': 'Travel',
                'date': '2026-12-10',
                'claim_amount': '1200',
                'reimbursement_status': 'Pending Approval',
                'receipt': 'receipt.png',
              }
            ])),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/expenses/reimburse')) {
          return http.Response(
            jsonEncode(_ok({'id': 'CLM-2', 'employee_name': 'Asha', 'amount': 1200})),
            201,
          );
        }
        if (request.method == 'POST' && path.endsWith('/expenses/claims/CLM-1/approve')) {
          return http.Response(jsonEncode(_ok({'status': 'APPROVED'})), 200);
        }
        if (request.method == 'POST' && path.endsWith('/expenses/claims/CLM-1/reject')) {
          return http.Response(jsonEncode(_ok({'status': 'REJECTED'})), 200);
        }
        if (request.method == 'POST' && path.endsWith('/expenses/claims/CLM-1/pay')) {
          return http.Response(jsonEncode(_ok({'status': 'PAID'})), 200);
        }
        if (request.method == 'DELETE' && path.endsWith('/expenses/claims/CLM-1')) {
          return http.Response(jsonEncode(_ok({'deleted': true})), 200);
        }
        if (request.method == 'GET' && path.endsWith('/expenses/recurring')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 'REC-1',
                'title': 'Internet Bill',
                'category': 'Utilities',
                'amount': 1500,
                'frequency': 'monthly',
                'next_due_date': '2026-12-15',
                'status': 'active',
              }
            ])),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/expenses/recurring')) {
          return http.Response(
            jsonEncode(_ok({'id': 'REC-2', 'title': 'Internet Bill', 'amount': 1500})),
            201,
          );
        }
        if (request.method == 'PUT' && path.endsWith('/expenses/recurring/REC-1')) {
          return http.Response(
            jsonEncode(_ok({'id': 'REC-1', 'status': 'paused'})),
            200,
          );
        }
        if (request.method == 'DELETE' && path.endsWith('/expenses/recurring/REC-1')) {
          return http.Response(jsonEncode(_ok({'deleted': true})), 200);
        }
        if (request.method == 'POST' &&
            path.endsWith('/expenses/recurring/REC-1/send-reminder')) {
          return http.Response(
            jsonEncode(_ok({'sent': true}, 'WhatsApp reminder dispatched')),
            200,
          );
        }
        if (request.method == 'GET' && path.endsWith('/staffing/employees')) {
          return http.Response(
            jsonEncode(_ok([
              {'id': 'EMP-1', 'name': 'Asha', 'role': 'Accountant'}
            ])),
            200,
          );
        }
        return http.Response(jsonEncode({'success': false, 'message': 'Not Found'}), 404);
      });

      final service = ExpensesApiService(
        client: client,
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'test-jwt-token',
      );
      final repo = ExpensesRepository(apiService: service);

      const email = 'biz@cliks.test';
      const branch = 'BR-99';

      final exps = await repo.getExpenses(accountEmail: email, branchId: branch);
      expect(exps.length, 1);
      expect(exps.first.voucherNo, 'EXP-101');
      await repo.createExpense(
        payload: {'title': 'Office Rent', 'amount': 15000},
        accountEmail: email,
        branchId: branch,
      );

      final buds = await repo.getBudgets(accountEmail: email, branchId: branch);
      expect(buds.length, 1);
      await repo.createBudget(
        payload: {'category': 'Marketing', 'limit_amount': 50000},
        accountEmail: email,
        branchId: branch,
      );
      await repo.updateBudget(
        budgetId: '10',
        payload: {'limit_amount': 60000},
        accountEmail: email,
        branchId: branch,
      );
      await repo.deleteBudget(budgetId: '10', accountEmail: email, branchId: branch);

      final claims = await repo.getClaims(accountEmail: email, branchId: branch);
      expect(claims.length, 1);
      await repo.createClaim(
        payload: {'employee_name': 'Asha', 'amount': 1200},
        accountEmail: email,
        branchId: branch,
      );
      await repo.approveClaim(claimId: 'CLM-1', accountEmail: email, branchId: branch);
      await repo.rejectClaim(
        claimId: 'CLM-1',
        reason: 'Insufficient supporting documents',
        accountEmail: email,
        branchId: branch,
      );
      await repo.payClaim(claimId: 'CLM-1', accountEmail: email, branchId: branch);
      await repo.deleteClaim(claimId: 'CLM-1', accountEmail: email, branchId: branch);

      final recs = await repo.getRecurring(accountEmail: email, branchId: branch);
      expect(recs.length, 1);
      await repo.createRecurring(
        payload: {'title': 'Internet Bill', 'amount': 1500},
        accountEmail: email,
        branchId: branch,
      );
      await repo.updateRecurring(
        recurringId: 'REC-1',
        payload: {'status': 'paused'},
        accountEmail: email,
        branchId: branch,
      );
      await repo.deleteRecurring(
        recurringId: 'REC-1',
        accountEmail: email,
        branchId: branch,
      );
      final msg = await repo.sendRecurringReminder(
        recurringId: 'REC-1',
        channel: 'whatsapp',
        accountEmail: email,
        branchId: branch,
      );
      expect(msg, 'Reminder sent via whatsapp');

      final emps = await repo.getEmployees(accountEmail: email, branchId: branch);
      expect(emps.length, 1);
      expect(emps.first.name, 'Asha');

      expect(calls.length, 18);
      for (final headers in capturedHeaders) {
        expect(headers['Authorization'], 'Bearer test-jwt-token');
        expect(headers['Accept'], 'application/json');
        expect(headers['x-branch-id'], 'BR-99');
      }
      expect(
        capturedBodies['POST /api/v1/expenses/claims/CLM-1/reject'],
        {'reason': 'Insufficient supporting documents'},
      );
      expect(
        capturedBodies['POST /api/v1/expenses/recurring/REC-1/send-reminder'],
        {'channel': 'whatsapp'},
      );
    });

    test('handles 400, 401, 403, 404, 422, 500 and network errors', () async {
      for (final statusCode in [400, 401, 403, 404, 422, 500]) {
        final service = ExpensesApiService(
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({'success': false, 'message': 'Error $statusCode'}),
              statusCode,
            ),
          ),
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'token',
        );
        expect(
          () => service.get('/expenses', accountEmail: 'a@b.com'),
          throwsA(
            isA<ExpensesApiException>().having(
              (e) => e.statusCode,
              'statusCode',
              statusCode,
            ),
          ),
        );
      }

      final failingService = ExpensesApiService(
        client: MockClient(
          (_) async => throw const SocketException('Failed host lookup'),
        ),
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'token',
      );
      expect(
        () => failingService.get('/expenses', accountEmail: 'a@b.com'),
        throwsA(isA<ExpensesApiException>()),
      );
    });
  });

  group('ExpensesStateNotifier account & branch isolation', () {
    test('clears previous account data and discards stale in-flight response',
        () async {
      final accountACompleter = Completer<http.Response>();
      var isAccountB = false;

      final client = MockClient((request) async {
        if (!isAccountB && request.url.path.endsWith('/expenses')) {
          return accountACompleter.future;
        }
        if (isAccountB && request.url.path.endsWith('/expenses')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 200,
                'voucher_no': 'EXP-B-1',
                'title': 'Account B Expense',
                'category': 'Utilities',
                'amount': 2500,
                'itc_claim': 450,
                'date': '2026-12-12',
                'payment_mode': 'UPI',
              }
            ])),
            200,
          );
        }
        return http.Response(jsonEncode(_ok([])), 200);
      });

      final service = ExpensesApiService(
        client: client,
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'jwt',
      );
      final container = ProviderContainer(
        overrides: [
          activeAccountProvider.overrideWith(
            (ref) => ref.watch(_testAccountProvider),
          ),
          expensesRepositoryProvider.overrideWithValue(
            ExpensesRepository(apiService: service),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Start loading Account A (pending)
      final loadAFuture =
          container.read(expensesStateProvider.notifier).loadTabIfNeeded(0);

      // Switch to Account B before Account A finishes
      isAccountB = true;
      container.read(_testAccountProvider.notifier).state = const AccountModel(
        id: 'acct-b',
        name: 'Account B',
        email: 'acctB@cliks.test',
        avatarColor: Color(0xFF166534),
        isActive: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Now complete stale Account A request
      accountACompleter.complete(
        http.Response(
          jsonEncode(_ok([
            {
              'id': 100,
              'voucher_no': 'EXP-A-1',
              'title': 'Account A Expense',
              'category': 'Rent',
              'amount': 99999,
              'date': '2026-12-12',
              'payment_mode': 'Cash',
            }
          ])),
          200,
        ),
      );
      await loadAFuture;
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final state = container.read(expensesStateProvider);
      expect(state.accountKey, 'acctb@cliks.test');
      expect(state.expenses.data.length, 1);
      expect(state.expenses.data.first.voucherNo, 'EXP-B-1');
      expect(state.totalOperationalCostsMtd, 2500.0);
      expect(state.totalItcCredits, 450.0);

      // Switch branch scope -> resets state and reloads
      container.read(selectedShowroomScopeProvider.notifier).state = 'Branch 2';
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(container.read(expensesStateProvider).branchScope, 'Branch 2');
    });
  });

  group('ExpensesPage Widget Integration', () {
    Widget buildTestApp(ProviderContainer container) {
      return UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: ExpensesPage(),
        ),
      );
    }

    ProviderContainer createMockContainer() {
      final client = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/expenses')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 1,
                'voucher_no': 'EXP-LIVE-1',
                'title': 'Cloud Hosting',
                'category': 'Software & SaaS',
                'payee': 'DigitalOcean',
                'subtotal': 2000,
                'gst_amount': 360,
                'itc_claim': 360,
                'total_paid': 2360,
                'date': '2026-12-12',
                'payment_mode': 'UPI',
              }
            ])),
            200,
          );
        }
        if (path.endsWith('/expenses/recurring')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 'REC-LIVE-1',
                'title': 'Domain Renewal',
                'vendor': 'Cloudflare',
                'category': 'Software & SaaS',
                'amount': 1200,
                'frequency': 'monthly',
                'next_due_date': '2026-12-20',
                'status': 'active',
                'auto_post': true,
              }
            ])),
            200,
          );
        }
        return http.Response(jsonEncode(_ok([])), 200);
      });

      final service = ExpensesApiService(
        client: client,
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'jwt',
      );
      return ProviderContainer(
        overrides: [
          activeAccountProvider.overrideWithValue(
            const AccountModel(
              id: 'live-1',
              name: 'Live Biz',
              email: 'live@cliks.test',
              avatarColor: Color(0xFF195BAC),
              isActive: true,
            ),
          ),
          expensesRepositoryProvider.overrideWithValue(
            ExpensesRepository(apiService: service),
          ),
        ],
      );
    }

    testWidgets('renders backend data on desktop without overflow or hardcoded items',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = createMockContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(buildTestApp(container));
      await tester.pumpAndSettle();

      expect(find.text('Expenses & Operational Costs'), findsOneWidget);
      expect(find.text('EXP-LIVE-1'), findsOneWidget);
      expect(find.text('EXP-AUTO-4598-2786'), findsNothing);
      expect(find.text('₹53,45,599'), findsNothing);

      await tester.tap(find.text('Recurring Subscriptions'));
      await tester.pumpAndSettle();

      expect(find.text('Active Recurring bills & Subscriptions'), findsOneWidget);
      expect(find.text('REC-LIVE-1'), findsOneWidget);
      expect(find.text('REC-229'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders mobile layout (360x800) without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = createMockContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(buildTestApp(container));
      await tester.pumpAndSettle();

      expect(find.text('EXP-LIVE-1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Record Expense & Lodge Staff Claim buttons connect to APIs and 500 error shows clean message',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      Map<String, dynamic>? postedExpense;
      Map<String, dynamic>? postedClaim;

      final client = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'GET' && path.endsWith('/expenses')) {
          return http.Response(jsonEncode(_ok([])), 200);
        }
        if (request.method == 'POST' && path.endsWith('/expenses')) {
          postedExpense = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode(_ok({'id': 501, 'voucher_no': 'EXP-501'})),
            201,
          );
        }
        if (request.method == 'GET' && path.endsWith('/staffing/employees')) {
          return http.Response(
            jsonEncode(_ok([
              {'id': 'EMP-7', 'name': 'Meera Nair', 'role': 'Operations'}
            ])),
            200,
          );
        }
        if (request.method == 'GET' && path.endsWith('/expenses/reimbursements')) {
          return http.Response(
            jsonEncode({
              'success': false,
              'error': {'code': 'SERVER_ERROR', 'message': 'Retrieve failed'},
            }),
            500,
          );
        }
        if (request.method == 'POST' && path.endsWith('/expenses/reimburse')) {
          postedClaim = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode(_ok({'id': 'CLM-501', 'employee_name': 'Meera Nair'})),
            201,
          );
        }
        return http.Response(jsonEncode(_ok([])), 200);
      });

      final service = ExpensesApiService(
        client: client,
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'jwt',
      );
      final container = ProviderContainer(
        overrides: [
          activeAccountProvider.overrideWithValue(
            const AccountModel(
              id: 'live-1',
              name: 'Live Biz',
              email: 'live@cliks.test',
              avatarColor: Color(0xFF195BAC),
              isActive: true,
            ),
          ),
          expensesRepositoryProvider.overrideWithValue(
            ExpensesRepository(apiService: service),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(buildTestApp(container));
      await tester.pumpAndSettle();

      // 1. Tap Record Expense button and submit
      await tester.tap(find.text('Record Expense'));
      await tester.pumpAndSettle();
      expect(find.text('CALCULATION BREAKDOWN'), findsOneWidget);
      expect(find.text('Input Tax Credit (ITC) Eligibility'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Example : Office space rent or Annual software license'),
        'Office Rent',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Example : Property Landlord / AWS / Vendor'),
        'Landlord',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. 50000'),
        '80000',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('✓ Eligible for ITC Claim'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settle & Post Expense'));
      await tester.pumpAndSettle();

      expect(postedExpense, isNotNull);
      expect(postedExpense!['category'], 'Rent');
      expect(postedExpense!['payee'], 'Landlord');
      expect(postedExpense!['subtotal'], 80000.0);
      expect(tester.takeException(), isNull);

      // 2. Tap Lodge Staff Claim button -> loads employees and posts claim
      await tester.tap(find.text('Lodge Staff Claim'));
      await tester.pumpAndSettle();
      expect(find.text('Meera Nair'), findsOneWidget);
      await tester.tap(find.text('Meera Nair'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. Client visit taxi fare, team refreshments, emergency supplies'),
        'Client Visit Taxi',
      );
      final claimFields = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      );
      // Enter amount in the Claim Amount field
      await tester.ensureVisible(claimFields.at(4));
      await tester.enterText(claimFields.at(4), '1250');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Submit Reimbursement Claim'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit Reimbursement Claim'));
      await tester.pumpAndSettle();

      expect(postedClaim, isNotNull);
      expect(postedClaim!['employee_name'], 'Meera Nair');
      expect(postedClaim!['amount'], 1250.0);
      expect(tester.takeException(), isNull);

      // 3. Staff Reimbursements tab shows clean 500 error message + Retry
      expect(find.text('Retrieve failed (HTTP 500)'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Department Budgets parses budget_limit, spent_amount, effectiveLimit, remainingBalance and Set Budget Limit modal submits',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      Map<String, dynamic>? postedBudget;

      final client = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'GET' && path.endsWith('/expenses/budgets')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 233,
                'category': null,
                'category_name': 'developer team',
                'amount': '10000',
                'budget_limit': '10000',
                'spent_amount': '0',
                'alert_status': 'Optimal',
                'budget_month': 'December 2026',
                'carry_forward': 'true',
                'team_members': [
                  {
                    'employee_id': '32',
                    'name': 'Ravi Kumar',
                    'quota': 3333.3333,
                    'allocated_budget': 3333.3333,
                    'spent': 0,
                  },
                ],
              },
              {
                'id': 218,
                'category': null,
                'category_name': 'sridharan',
                'amount': '2000',
                'budget_limit': '2000',
                'spent_amount': '1000',
                'alert_status': 'Optimal',
                'budget_month': 'December 2026',
                'carry_forward': 'true',
                'team_members': [],
              },
            ])),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/expenses/budgets')) {
          postedBudget = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode(_ok({'id': 240, ...postedBudget!})),
            201,
          );
        }
        if (request.method == 'GET' && path.endsWith('/staffing/employees')) {
          return http.Response(
            jsonEncode(_ok([
              {'id': '32', 'name': 'Ravi Kumar', 'role': 'Engineering'}
            ])),
            200,
          );
        }
        return http.Response(jsonEncode(_ok([])), 200);
      });

      final service = ExpensesApiService(
        client: client,
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'jwt',
      );
      final container = ProviderContainer(
        overrides: [
          activeAccountProvider.overrideWithValue(
            const AccountModel(
              id: 'live-1',
              name: 'Live Biz',
              email: 'live@cliks.test',
              avatarColor: Color(0xFF195BAC),
              isActive: true,
            ),
          ),
          expensesRepositoryProvider.overrideWithValue(
            ExpensesRepository(apiService: service),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(buildTestApp(container));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Department Budgets & Limits'));
      await tester.pumpAndSettle();

      expect(find.text('Departmental Budgets & Spending Limits'), findsOneWidget);
      expect(find.text('developer team'), findsOneWidget);
      expect(find.text('sridharan'), findsOneWidget);
      expect(find.text('₹10,000'), findsWidgets);
      expect(find.text('₹2,000'), findsWidgets);
      expect(find.text('₹1,000'), findsWidgets);
      expect(find.text('OPTIMAL'), findsNWidgets(2));
      expect(tester.takeException(), isNull);

      // Open Set Budget Limit modal
      await tester.tap(find.text('Set Budget Limit'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. developer team, HR Team'),
        'QA Team',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. 10000'),
        '15000',
      );
      await tester.pumpAndSettle();

      // Add a staff member
      await tester.tap(find.text('Add Member'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ravi Kumar'));
      await tester.pumpAndSettle();

      // Submit Set Budget Limit
      final submitBtn = find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Set Budget Limit'),
      );
      await tester.ensureVisible(submitBtn.last);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn.last);
      await tester.pumpAndSettle();

      expect(postedBudget, isNotNull);
      expect(postedBudget!['category'], 'QA Team');
      expect(postedBudget!['budget_limit'], 15000.0);
      expect(postedBudget!['carry_forward'], true);
      expect(postedBudget!['team_members'], isA<List>());
      expect((postedBudget!['team_members'] as List).length, 1);
      expect(tester.takeException(), isNull);
    });
  });
}
