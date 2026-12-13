import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/models/account_model.dart';
import 'package:clicks_business_frontend/features/billing/loyalty/models/loyalty_models.dart';
import 'package:clicks_business_frontend/features/billing/loyalty/providers/loyalty_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/loyalty/repositories/loyalty_repository.dart';
import 'package:clicks_business_frontend/features/billing/loyalty/services/loyalty_api_service.dart';
import 'package:clicks_business_frontend/features/payments/pages/rewards_page.dart';

void main() {
  group('LoyaltyRepository & API Contracts', () {
    test('loads settings, stats, paginated customers, adjusts points & fetches transactions with auth and branch headers', () async {
      final calls = <String>[];
      final seenBranches = <String?>[];
      final client = MockClient((req) async {
        calls.add('${req.method} ${req.url.path}');
        seenBranches.add(req.headers['x-branch-id']);
        expect(req.headers['Authorization'], 'Bearer jwt-loy-1');

        if (req.method == 'GET' && req.url.path == '/api/v1/loyalty/program-settings') {
          return http.Response(
            json.encode({
              'loyaltyEnabled': true,
              'customProgramName': 'ClikZ Rewards',
              'loyaltyRsPer1Point': 100,
              'pointValueCurrency': 1,
              'minPointsToRedeem': 50,
              'maxPointsPerOrder': 500,
              'loyaltyMaxClaimPercent': 20,
              'enableTiers': true,
              'excludeTaxFromPoints': true,
              'birthdayBonusPoints': 100,
            }),
            200,
          );
        }
        if (req.method == 'PATCH' && req.url.path == '/api/v1/loyalty/program-settings') {
          final body = json.decode(req.body) as Map<String, dynamic>;
          expect(body['customProgramName'], 'ClikZ VIP Rewards');
          expect(body['loyaltyRsPer1Point'], 50);
          return http.Response(
            json.encode({'success': true, 'data': body}),
            200,
          );
        }
        if (req.method == 'GET' && req.url.path == '/api/v1/loyalty/stats') {
          return http.Response(
            json.encode({
              'total_members': 145,
              'total_points_issued': 12500,
              'total_points_redeemed': 3200,
              'active_tiers': 3,
            }),
            200,
          );
        }
        if (req.method == 'GET' && req.url.path == '/api/v1/loyalty/customers') {
          final page = req.url.queryParameters['page'] ?? '1';
          if (page == '1') {
            return http.Response(
              json.encode({
                'success': true,
                'meta': {'total': 2},
                'data': [
                  {
                    'customer_id': 12,
                    'name': 'Rama Traders',
                    'phone': '9876543210',
                    'tier': 'Gold',
                    'points_balance': 450,
                    'lifetime_points': 1200,
                  }
                ],
              }),
              200,
            );
          }
          return http.Response(
            json.encode({
              'success': true,
              'meta': {'total': 2},
              'data': [
                {
                  'customer_id': 13,
                  'name': 'Meena Stores',
                  'phone': '9123456789',
                  'tier': 'Silver',
                  'points_balance': 150,
                  'lifetime_points': 400,
                }
              ],
            }),
            200,
          );
        }
        if (req.method == 'POST' && req.url.path == '/api/v1/loyalty/customers/12/adjust') {
          final body = json.decode(req.body) as Map<String, dynamic>;
          expect(body['points'], 100);
          expect(body['type'], 'credit');
          expect(body['reason'], 'Festival bonus');
          return http.Response(
            json.encode({
              'success': true,
              'data': {'customer_id': 12, 'points_balance': 550},
            }),
            200,
          );
        }
        if (req.method == 'GET' && req.url.path == '/api/v1/loyalty/transactions') {
          return http.Response(
            json.encode({
              'success': true,
              'data': [
                {
                  'id': 88,
                  'customer_id': 12,
                  'customer_name': 'Rama Traders',
                  'type': 'credit',
                  'points': 100,
                  'reason': 'Festival bonus',
                  'created_at': '2026-12-13T10:00:00.000Z',
                }
              ],
            }),
            200,
          );
        }
        return http.Response(json.encode({'success': true, 'data': {}}), 200);
      });

      final repo = LoyaltyRepository(
        api: LoyaltyApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'jwt-loy-1',
        ),
      );

      final s = await repo.fetchProgramSettings(accountEmail: 'a@b.com', branchId: '2');
      expect(s.loyaltyEnabled, isTrue);
      expect(s.customProgramName, 'ClikZ Rewards');
      expect(s.loyaltyRsPer1Point, 100.0);

      final updated = await repo.updateProgramSettings(
        settings: s.copyWith(customProgramName: 'ClikZ VIP Rewards', loyaltyRsPer1Point: 50),
        accountEmail: 'a@b.com',
        branchId: '2',
      );
      expect(updated.customProgramName, 'ClikZ VIP Rewards');

      final stats = await repo.fetchStats(accountEmail: 'a@b.com', branchId: '2');
      expect(stats.totalMembers, 145);
      expect(stats.totalPointsIssued, 12500);
      expect(stats.totalPointsRedeemed, 3200);

      final customers = await repo.fetchAllCustomers(
        accountEmail: 'a@b.com',
        branchId: '2',
        limit: 1,
      );
      expect(customers, hasLength(2));
      expect(customers.fold<int>(0, (sum, c) => sum + c.pointsBalance), 600);

      final newBal = await repo.adjustCustomerPoints(
        customerId: '12',
        points: 100,
        type: 'credit',
        reason: 'Festival bonus',
        accountEmail: 'a@b.com',
        branchId: '2',
      );
      expect(newBal, 550);

      final txs = await repo.fetchTransactions(
        accountEmail: 'a@b.com',
        branchId: '2',
        customerId: '12',
      );
      expect(txs.single.reason, 'Festival bonus');
      expect(seenBranches.every((b) => b == '2'), isTrue);
    });
  });

  group('Account Isolation & Validation Guards', () {
    test('account switch clears stale loyalty data and drops delayed Account A responses', () async {
      final firstCompleter = Completer<http.Response>();
      var callCount = 0;

      final client = MockClient((req) async {
        if (req.url.path == '/api/v1/loyalty/program-settings') {
          callCount++;
          if (callCount == 1) return firstCompleter.future;
          return http.Response(
            json.encode({
              'loyaltyEnabled': false,
              'customProgramName': 'Account B Club',
              'loyaltyRsPer1Point': 200,
              'pointValueCurrency': 0.5,
            }),
            200,
          );
        }
        return http.Response(json.encode({'success': true, 'data': []}), 200);
      });

      final repo = LoyaltyRepository(
        api: LoyaltyApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'jwt',
        ),
      );

      final testAccount = StateProvider<AccountModel>(
        (ref) => const AccountModel(
          id: 'a',
          name: 'Acct A',
          email: 'a@biz.com',
          avatarColor: Color(0xFF166534),
          isActive: true,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          activeAccountProvider.overrideWith((ref) => ref.watch(testAccount)),
          loyaltyRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      container.read(loyaltyStateProvider);
      await Future<void>.delayed(Duration.zero);

      container.read(testAccount.notifier).state = const AccountModel(
        id: 'b',
        name: 'Acct B',
        email: 'b@biz.com',
        avatarColor: Color(0xFF2563EB),
        isActive: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      firstCompleter.complete(
        http.Response(
          json.encode({
            'loyaltyEnabled': true,
            'customProgramName': 'Account A VIP',
            'loyaltyRsPer1Point': 50,
            'pointValueCurrency': 1,
          }),
          200,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final state = container.read(loyaltyStateProvider);
      expect(state.settings?.customProgramName, 'Account B Club');
      expect(state.settings?.loyaltyEnabled, isFalse);
    });

    test('blocks invalid negative/excessive debit adjustments and empty program names', () async {
      final client = MockClient(
        (req) async => http.Response(json.encode({'success': true, 'data': {}}), 200),
      );
      final repo = LoyaltyRepository(
        api: LoyaltyApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'jwt',
        ),
      );
      final container = ProviderContainer(
        overrides: [loyaltyRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(loyaltyStateProvider.notifier);
      await expectLater(
        notifier.saveSettings(
          const LoyaltyProgramSettingsModel(customProgramName: ''),
        ),
        throwsA(isA<LoyaltyApiException>()),
      );
      await expectLater(
        notifier.adjustCustomerPoints(
          customer: const LoyaltyCustomerModel(
            customerId: '12',
            name: 'Rama Traders',
            pointsBalance: 50,
          ),
          points: 100,
          type: 'debit',
          reason: 'Over debit',
        ),
        throwsA(isA<LoyaltyApiException>()),
      );
    });
  });

  group('RewardsPage UI Rendering & Workflows (Desktop & 360px Mobile)', () {
    LoyaltyRepository buildUiMockRepo() {
      var programName = 'ClikZ Rewards';
      var ramaPoints = 450;
      final txs = <Map<String, dynamic>>[
        {
          'id': 88,
          'customer_id': 12,
          'customer_name': 'Rama Traders',
          'type': 'EARNED',
          'points_delta': -836,
          'reason': 'Invoice #POS-607267',
          'created_at': '2026-12-12T11:25:31.000Z',
        },
      ];

      return LoyaltyRepository(
        api: LoyaltyApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'jwt-ui',
          client: MockClient((req) async {
            if (req.method == 'GET' && req.url.path == '/api/v1/loyalty/program-settings') {
              return http.Response(
                json.encode({
                  'loyaltyEnabled': true,
                  'customProgramName': programName,
                  'loyaltyRsPer1Point': 100,
                  'pointValueCurrency': 1,
                  'minPointsToRedeem': 50,
                  'maxPointsPerOrder': 500,
                  'loyaltyMaxClaimPercent': 20,
                  'enableTiers': true,
                  'excludeTaxFromPoints': true,
                  'birthdayBonusPoints': 100,
                }),
                200,
              );
            }
            if (req.method == 'PATCH' && req.url.path == '/api/v1/loyalty/program-settings') {
              final body = json.decode(req.body) as Map<String, dynamic>;
              programName = body['customProgramName']?.toString() ?? programName;
              return http.Response(
                json.encode({'success': true, 'data': body}),
                200,
              );
            }
            if (req.method == 'GET' && req.url.path == '/api/v1/loyalty/stats') {
              return http.Response(
                json.encode({
                  'total_members': 145,
                  'total_points_issued': 12500,
                  'total_points_redeemed': 3200,
                  'active_tiers': 3,
                }),
                200,
              );
            }
            if (req.method == 'GET' && req.url.path == '/api/v1/loyalty/customers') {
              return http.Response(
                json.encode({
                  'success': true,
                  'data': [
                    {
                      'customer_id': 12,
                      'name': 'Rama Traders',
                      'phone': '9876543210',
                      'tier': {
                        'id': 'platinum',
                        'name': 'Platinum Elite',
                        'multiplier': 2,
                        'badge_bg': '#EEF2FF',
                        'badge_text': '#3730A3',
                      },
                      'loyalty_points': ramaPoints,
                      'lifetime_spend': 50000,
                      'lifetime_points': 1200,
                    },
                  ],
                }),
                200,
              );
            }
            if (req.method == 'POST' && req.url.path == '/api/v1/loyalty/customers/12/adjust') {
              final body = json.decode(req.body) as Map<String, dynamic>;
              final delta = (body['points'] as num).toInt();
              ramaPoints += body['type'] == 'debit' ? -delta : delta;
              txs.insert(0, {
                'id': 89,
                'customer_id': 12,
                'customer_name': 'Rama Traders',
                'type': body['type'],
                'points': delta,
                'reason': body['reason'],
                'created_at': '2026-12-13T11:00:00.000Z',
              });
              return http.Response(
                json.encode({
                  'success': true,
                  'data': {'customer_id': 12, 'points_balance': ramaPoints},
                }),
                200,
              );
            }
            if (req.method == 'GET' && req.url.path == '/api/v1/loyalty/transactions') {
              return http.Response(
                json.encode({'success': true, 'data': txs}),
                200,
              );
            }
            return http.Response(json.encode({'success': true, 'data': {}}), 200);
          }),
        ),
      );
    }

    testWidgets('renders API-driven KPIs, removes hardcoded dummy data, saves settings & adjusts points on Desktop (1280x900)', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [loyaltyRepositoryProvider.overrideWithValue(buildUiMockRepo())],
          child: const MaterialApp(home: RewardsPage()),
        ),
      );
      await tester.pumpAndSettle();

      // No hardcoded dummy data
      expect(find.text('ravinew2004'), findsNothing);
      expect(find.text('1908435845'), findsNothing);
      expect(find.text('116961216'), findsNothing);
      expect(find.text('Invoice #POS-607267'), findsNothing);

      // Real API data rendered
      expect(find.text('Customer Loyalty Program: ClikZ Rewards'), findsOneWidget);
      expect(find.text('145'), findsOneWidget);
      expect(find.text('12,500 pts'), findsOneWidget);
      expect(find.text('3,200 pts'), findsOneWidget);

      // Save All Customizations
      await tester.tap(find.text('Save All Customizations'));
      await tester.pumpAndSettle();
      expect(
        find.text('Loyalty program settings saved and verified with server.'),
        findsOneWidget,
      );

      // Customer Balances & Manual Points Adjustment
      await tester.tap(find.textContaining('Customer Balances'));
      await tester.pumpAndSettle();
      expect(find.text('Rama Traders'), findsOneWidget);
      expect(find.text('Platinum Elite (2x)'), findsOneWidget);
      expect(find.text('450 pts'), findsOneWidget);

      await tester.tap(find.text('Adjust Points').first);
      await tester.pumpAndSettle();
      expect(find.text('Adjust Points Balance'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'e.g. 50'), '100');
      await tester.enterText(
        find.widgetWithText(TextField, 'Internal memo or audit reference'),
        'Festival bonus',
      );
      await tester.tap(find.text('Confirm Credit'));
      await tester.pumpAndSettle();
      expect(find.text('550 pts'), findsOneWidget);

      // Transaction Audit Trail reflects live backend transaction
      await tester.ensureVisible(find.text('Transaction Audit Trail'));
      await tester.tap(find.text('Transaction Audit Trail'));
      await tester.pumpAndSettle();
      expect(find.text('Loyalty Transactions Audit Log'), findsOneWidget);
      expect(find.textContaining('Customer goodwill'), findsOneWidget);
      expect(find.text('-836 pts'), findsOneWidget);
    });

    testWidgets('renders all 6 tabs on 360px Mobile without overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [loyaltyRepositoryProvider.overrideWithValue(buildUiMockRepo())],
          child: const MaterialApp(home: RewardsPage()),
        ),
      );
      await tester.pumpAndSettle();

      for (final label in [
        'Redemption & Value',
        'VIP Membership Tiers',
        'Customer Balances (1)',
        'Transaction Audit Trail',
        'Receipt & Display',
      ]) {
        final tab = find.text(label);
        await tester.ensureVisible(tab);
        await tester.tap(tab);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  });
}
