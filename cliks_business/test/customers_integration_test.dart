import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/features/billing/customers/models/customer_models.dart';
import 'package:clicks_business_frontend/features/billing/customers/providers/customers_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/customers/repositories/customer_repository.dart';
import 'package:clicks_business_frontend/features/billing/customers/services/customer_api_service.dart';
import 'package:clicks_business_frontend/features/billing/pages/customers_page.dart';
import 'package:clicks_business_frontend/features/navigation/widgets/macos_showroom_menu_card.dart';
import 'package:clicks_business_frontend/models/account_model.dart';

void main() {
  group('Customers API Integration & State Tests', () {
    test('Paginated GET /crm/customers, Loyalty customer_id join, and CSV export', () async {
      final capturedRequests = <http.Request>[];
      final repo = CustomerRepository(
        api: CustomerApiService(
          tokenResolver: (_) async => 'jwt-token-account-a',
          client: MockClient((req) async {
            capturedRequests.add(req);
            if (req.url.path == '/api/v1/customers' || req.url.path.endsWith('/crm/customers')) {
              final page = int.tryParse(req.url.queryParameters['page'] ?? '1') ?? 1;
              if (page == 1) {
                return http.Response(
                  jsonEncode({
                    'success': true,
                    'data': {
                      'customers': [
                        {
                          'id': 'c1',
                          'customer_code': 'CUST-101',
                          'name': 'Apex Traders',
                          'business_name': 'Apex Enterprises',
                          'customer_type': 'Wholesale',
                          'phone': '9876543210',
                          'email': 'apex@example.com',
                          'gstin': '27AABCU9603R1ZN',
                          'credit_limit': 100000,
                          'outstanding_balance': 25000,
                          'status': 'Active',
                        },
                      ],
                      'pagination': {'page': 1, 'limit': 50, 'total': 2, 'totalPages': 2},
                    },
                  }),
                  200,
                );
              }
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'customers': [
                      {
                        'id': 'c2',
                        'customer_code': 'CUST-102',
                        'name': 'Bharath Stores',
                        'business_name': 'Bharath Retail',
                        'customer_type': 'Retail',
                        'phone': '9123456789',
                        'email': 'bharath@example.com',
                        'gstin': 'Unregistered',
                        'credit_limit': 50000,
                        'advance_balance': 5000,
                        'status': 'Active',
                      },
                    ],
                    'pagination': {'page': 2, 'limit': 50, 'total': 2, 'totalPages': 2},
                  },
                }),
                200,
              );
            }
            if (req.url.path.endsWith('/loyalty/customers')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'customers': [
                      {'customer_id': 'c1', 'name': 'Different Name', 'points_balance': 420},
                      {'customer_id': '999', 'name': 'Bharath Stores', 'points_balance': 9999},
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

      final all = await repo.fetchAllCustomers(
        accountEmail: 'a@cliks.in',
        branchId: '12',
      );
      expect(all.length, 2);
      expect(all[0].id, 'c1');
      expect(all[1].id, 'c2');
      expect(all[1].advance, 5000);

      // Verify x-branch-id & Authorization header
      expect(capturedRequests.first.headers['Authorization'], 'Bearer jwt-token-account-a');
      expect(capturedRequests.first.headers['x-branch-id'], '12');
      expect(capturedRequests.first.url.queryParameters['branch_id'], '12');

      // Verify loyalty join uses customer_id strictly (never name alone)
      final ptsMap = await repo.fetchLoyaltyPointsMap(accountEmail: 'a@cliks.in');
      expect(ptsMap['c1'], 420);
      expect(ptsMap.containsKey('c2'), isFalse);

      // Verify CSV generation
      final csv = buildCustomersCsv(all);
      expect(csv, contains('Apex Traders'));
      expect(csv, contains('Bharath Stores'));
      expect(csv, contains('25000.00'));
    });

    test('CRUD + Ledger + Payment + Verify GSTIN endpoints work end-to-end', () async {
      final calls = <String>[];
      final repo = CustomerRepository(
        api: CustomerApiService(
          tokenResolver: (_) async => 'jwt-token',
          client: MockClient((req) async {
            calls.add('${req.method} ${req.url.path}');
            if (req.method == 'POST' && (req.url.path.endsWith('/customers') || req.url.path.endsWith('/crm/customers'))) {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {'id': 'c-new', ...body},
                }),
                201,
              );
            }
            if (req.method == 'PUT' && (req.url.path.endsWith('/customers/c-new') || req.url.path.endsWith('/crm/customers/c-new'))) {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {'id': 'c-new', ...body},
                }),
                200,
              );
            }
            if (req.method == 'DELETE' && (req.url.path.endsWith('/customers/c-new') || req.url.path.endsWith('/crm/customers/c-new'))) {
              return http.Response(jsonEncode({'success': true}), 200);
            }
            if (req.method == 'GET' && (req.url.path.endsWith('/customers/c-new/ledger') || req.url.path.endsWith('/crm/customers/c-new/ledger'))) {
              expect(req.url.queryParameters['from_date'], '2026-12-01');
              expect(req.url.queryParameters['to_date'], '2026-12-31');
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'opening_balance': 1000,
                    'total_debit': 5000,
                    'total_credit': 2000,
                    'net_outstanding': 4000,
                    'entries': [
                      {
                        'id': 'e1',
                        'date': '2026-12-05',
                        'type': 'INVOICE',
                        'reference': 'INV-101',
                        'debit': 5000,
                        'credit': 0,
                        'running_balance': 6000,
                      },
                      {
                        'id': 'e2',
                        'date': '2026-12-10',
                        'type': 'PAYMENT',
                        'reference': 'PAY-55',
                        'debit': 0,
                        'credit': 2000,
                        'running_balance': 4000,
                      },
                    ],
                  },
                }),
                200,
              );
            }
            if (req.method == 'POST' && (req.url.path.endsWith('/customers/c-new/payments') || req.url.path.endsWith('/crm/customers/c-new/payments'))) {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              expect(body['amount'], 1500);
              expect(body['payment_type'], 'payment_in');
              return http.Response(jsonEncode({'success': true, 'data': {'id': 'p1'}}), 201);
            }
            if (req.method == 'POST' && req.url.path.endsWith('/compliance/verify-gstin')) {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              if (body['gstin'] == '27AABCU9603R1ZN') {
                return http.Response(
                  jsonEncode({
                    'success': true,
                    'data': {
                      'gstin': '27AABCU9603R1ZN',
                      'legal_name': 'CLIKS RETAIL PVT LTD',
                      'trade_name': 'CLIKS STORE',
                      'status': 'Active',
                      'state': 'Maharashtra',
                    },
                  }),
                  200,
                );
              }
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'gstin': body['gstin'],
                    'legal_name': 'OLD FIRM',
                    'status': 'Cancelled',
                  },
                }),
                200,
              );
            }
            return http.Response(jsonEncode({'success': false, 'message': 'Not found'}), 404);
          }),
        ),
      );

      final created = await repo.createCustomer({'name': 'Test Party'});
      expect(created.id, 'c-new');

      final updated = await repo.updateCustomer('c-new', {'name': 'Updated Party'});
      expect(updated.name, 'Updated Party');

      final ledger = await repo.fetchCustomerLedger(
        'c-new',
        fromDate: '2026-12-01',
        toDate: '2026-12-31',
      );
      expect(ledger.openingBalance, 1000);
      expect(ledger.totalDebit, 5000);
      expect(ledger.totalCredit, 2000);
      expect(ledger.netOutstanding, 4000);
      expect(ledger.entries.length, 2);

      await repo.recordCustomerPayment(
        'c-new',
        amount: 1500,
        paymentType: 'payment_in',
        paymentMode: 'upi',
        paymentDate: '2026-12-12',
        reference: 'UTR-123',
      );

      final activeGstin = await repo.verifyGstin('27AABCU9603R1ZN');
      expect(activeGstin.isActive, isTrue);
      expect(activeGstin.legalName, 'CLIKS RETAIL PVT LTD');

      final inactiveGstin = await repo.verifyGstin('27AAAAA0000A1Z5');
      expect(inactiveGstin.isActive, isFalse);
      expect(inactiveGstin.status, 'Cancelled');

      await repo.deleteCustomer('c-new');
      expect(calls.any((c) => c.endsWith('/customers/c-new')), isTrue);
    });

    test('Account & branch switching clears stale data and passes new context', () async {
      final seenBranches = <String?>[];
      final seenTokens = <String?>[];

      final mockRepo = CustomerRepository(
        api: CustomerApiService(
          tokenResolver: (email) async => 'token-for-${email ?? "none"}',
          client: MockClient((req) async {
            seenTokens.add(req.headers['Authorization']);
            seenBranches.add(req.headers['x-branch-id']);
            final isB = req.headers['Authorization'] == 'Bearer token-for-b@test.com';
            if (req.url.path == '/api/v1/customers' || req.url.path.endsWith('/crm/customers')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'customers': [
                      {
                        'id': isB ? 'b1' : 'a1',
                        'name': isB ? 'Account B Customer' : 'Account A Customer',
                        'outstanding_balance': isB ? 9000 : 1000,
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
          email: 'a@test.com',
          avatarColor: Colors.blue,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          customersRepositoryProvider.overrideWithValue(mockRepo),
          activeAccountProvider.overrideWith(
            (ref) => ref.watch(testAccountProvider),
          ),
          selectedShowroomScopeProvider.overrideWith((ref) => 'All Showrooms'),
        ],
      );
      addTearDown(container.dispose);

      container.read(customersStateProvider);
      await Future.delayed(const Duration(milliseconds: 50));
      var state = container.read(customersStateProvider);
      expect(state.customers.length, 1);
      expect(state.customers.first.name, 'Account A Customer');
      expect(seenBranches.contains(null), isTrue);

      // Switch branch to '7'
      container.read(selectedShowroomScopeProvider.notifier).state = '7';
      await Future.delayed(const Duration(milliseconds: 50));
      expect(seenBranches.contains('7'), isTrue);

      // Switch account to Account B
      container.read(testAccountProvider.notifier).state = const AccountModel(
        id: 'acc-b',
        name: 'Account B',
        email: 'b@test.com',
        avatarColor: Colors.green,
      );
      await Future.delayed(const Duration(milliseconds: 50));
      state = container.read(customersStateProvider);
      expect(state.customers.length, 1);
      expect(state.customers.first.name, 'Account B Customer');
      expect(seenTokens.contains('Bearer token-for-b@test.com'), isTrue);
    });
  });

  group('CustomersPage Widget & Overflow Tests', () {
    CustomerRepository buildWidgetMockRepo() {
      final now = DateTime.now();
      final ym = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      return CustomerRepository(
        api: CustomerApiService(
          tokenResolver: (_) async => 'test.jwt.token',
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/customers' || req.url.path.endsWith('/crm/customers')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'customers': [
                      {
                        'id': 'c1',
                        'customer_code': 'CUST-501',
                        'name': 'Kaveri Wholesale',
                        'business_name': 'Kaveri Mart',
                        'customer_type': 'Wholesale',
                        'phone': '9988776655',
                        'email': 'kaveri@example.com',
                        'gstin': '27AABCU9603R1ZN',
                        'credit_limit': 150000,
                        'outstanding_balance': 45000,
                        'status': 'Active',
                      },
                      {
                        'id': 'c2',
                        'customer_code': 'CUST-502',
                        'name': 'Meera Retail',
                        'business_name': 'Meera Shop',
                        'customer_type': 'Retail',
                        'phone': '9876501234',
                        'email': 'meera@example.com',
                        'gstin': 'Unregistered',
                        'credit_limit': 25000,
                        'advance_balance': 3000,
                        'status': 'Active',
                      },
                    ],
                    'pagination': {'page': 1, 'limit': 50, 'total': 2, 'totalPages': 1},
                  },
                }),
                200,
              );
            }
            if (req.url.path.endsWith('/loyalty/customers')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'customers': [
                      {'customer_id': 'c1', 'points_balance': 320},
                    ],
                  },
                }),
                200,
              );
            }
            if (req.url.path.endsWith('/billing/invoices')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'invoices': [
                      {
                        'id': 'inv1',
                        'invoice_number': 'INV-9001',
                        'customer_id': 'c1',
                        'customer_name': 'Kaveri Wholesale',
                        'invoice_date': '$ym-05',
                        'due_date': '$ym-05',
                        'total_amount': 60000,
                        'paid_amount': 15000,
                        'due_amount': 45000,
                        'items_summary': 'Rice Bags x 20',
                      },
                    ],
                  },
                }),
                200,
              );
            }
            if (req.url.path.endsWith('/customers/c1/ledger') || req.url.path.endsWith('/crm/customers/c1/ledger')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'opening_balance': 0,
                    'total_debit': 60000,
                    'total_credit': 15000,
                    'net_outstanding': 45000,
                    'entries': [
                      {
                        'id': 'l1',
                        'date': '$ym-05',
                        'type': 'INVOICE',
                        'reference': 'INV-9001',
                        'debit': 60000,
                        'credit': 0,
                        'running_balance': 60000,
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
    }

    testWidgets('Desktop 1280x900: renders API data, filters, Aging Reports, Ledger & Monthly Bill with zero overflow', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            customersRepositoryProvider.overrideWithValue(buildWidgetMockRepo()),
          ],
          child: const MaterialApp(
            home: Scaffold(body: CustomersPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Kaveri Wholesale'), findsOneWidget);
      expect(find.text('Meera Retail'), findsOneWidget);
      expect(find.text('320 pts'), findsOneWidget);
      expect(find.text('₹45,000'), findsWidgets);

      // Search filter
      await tester.enterText(find.byType(TextField).first, 'Kaveri');
      await tester.pumpAndSettle();
      expect(find.text('Kaveri Wholesale'), findsOneWidget);
      expect(find.text('Meera Retail'), findsNothing);

      // Clear search
      await tester.enterText(find.byType(TextField).first, '');
      await tester.pumpAndSettle();

      // Open View Ledger modal
      await tester.ensureVisible(find.text('View Ledger').first);
      await tester.tap(find.text('View Ledger').first);
      await tester.pumpAndSettle();
      expect(find.text('OPENING BALANCE'), findsOneWidget);
      expect(find.text('INV-9001'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byIcon(LucideIcons.x));
      await tester.pumpAndSettle();

      // Open Monthly Bill modal
      await tester.ensureVisible(find.text('Monthly Bill').first);
      await tester.tap(find.text('Monthly Bill').first);
      await tester.pumpAndSettle();
      expect(find.text('Print Monthly Bill'), findsOneWidget);
      expect(find.text('INV-9001'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byIcon(LucideIcons.x));
      await tester.pumpAndSettle();

      // Switch to Aging & Collection Reports tab
      await tester.tap(find.text('Aging & Collection Reports'));
      await tester.pumpAndSettle();
      expect(find.text('Collection Efficiency Rate'), findsOneWidget);
      expect(find.text('Top Customer Sales Contribution'), findsOneWidget);
      expect(find.text('25%'), findsWidgets); // 15000 / 60000 = 25%
      expect(tester.takeException(), isNull);
    });

    testWidgets('Mobile 360x800: renders customer cards and modals with zero overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            customersRepositoryProvider.overrideWithValue(buildWidgetMockRepo()),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(body: CustomersPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Kaveri Wholesale'), findsOneWidget);
      expect(find.text('Add Customer'), findsOneWidget);
    });

    test('GET /customers parses production response envelope and customer fields', () async {
      final repo = CustomerRepository(
        api: CustomerApiService(
          tokenResolver: (_) async => 'prod-jwt',
          client: MockClient((req) async {
            expect(req.method, 'GET');
            expect(req.url.path, '/api/v1/customers');
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'customers': [
                    {
                      'id': 132,
                      'user_id': 73,
                      'name': 'sdkhjcb',
                      'email': 'kdhjfsb123@bnxmail.com',
                      'phone': '9283923847',
                      'company': 'sdcvbnds',
                      'status': 'active',
                      'total_spent': 1180017503,
                      'outstanding_balance': 0,
                      'customer_code': 'CUST-6299',
                      'business_name': 'sdcvbnds',
                      'phone_number': '9283923847',
                      'alternate_phone': '9284329382',
                      'customer_type': 'wholesale',
                      'gstin': null,
                      'tax_type': 'registered',
                      'place_of_supply': 'Delhi',
                      'credit_limit': 50000,
                      'due_days': 30,
                      'loyalty_points': 11800296,
                      'total_sales': 1180017503,
                    },
                    {
                      'id': 131,
                      'user_id': 73,
                      'name': 'ramani',
                      'email': 'ramaniteam123@bnxmail.com',
                      'phone': '9952542226',
                      'company': 'ramani mobile ',
                      'status': 'Connected',
                      'outstanding_balance': 6074,
                      'customer_code': 'CUST-1136',
                      'business_name': 'ramani mobile ',
                      'customer_type': 'ACCEPTED',
                      'credit_limit': 50000,
                      'loyalty_points': 104,
                      'total_sales': 115641227824,
                      'connection_type': 'Supplier Connection Request',
                    },
                  ],
                },
                'message': 'Customers fetched successfully',
              }),
              200,
            );
          }),
        ),
      );

      final page = await repo.fetchCustomersPage();
      expect(page.customers, hasLength(2));
      expect(page.customers[0].id, '132');
      expect(page.customers[0].code, 'CUST-6299');
      expect(page.customers[0].name, 'sdkhjcb');
      expect(page.customers[0].businessName, 'sdcvbnds');
      expect(page.customers[0].loyaltyPoints, 11800296);
      expect(page.customers[1].id, '131');
      expect(page.customers[1].outstanding, 6074);
      expect(page.customers[1].connectionRequest, 'Supplier Connection Request');
    });
  });
}
