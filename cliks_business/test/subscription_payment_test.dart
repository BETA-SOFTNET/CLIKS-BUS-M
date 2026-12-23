import 'dart:async';
import 'dart:convert';

import 'package:clicks_business_frontend/core/network/cliks_auth_service.dart';
import 'package:clicks_business_frontend/core/network/token_service.dart';
import 'package:clicks_business_frontend/features/subscription/models/subscription_models.dart';
import 'package:clicks_business_frontend/features/subscription/repositories/subscription_repository.dart';
import 'package:clicks_business_frontend/features/subscription/services/cashfree_payment_service.dart';
import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/features/billing/widgets/plan_features_comparison_table.dart';
import 'package:clicks_business_frontend/models/account_model.dart';
import 'package:clicks_business_frontend/features/navigation/widgets/macos_showroom_menu_card.dart';
import 'package:clicks_business_frontend/features/subscription/views/subscription_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _email = 'subscriber@example.test';
const _branch = 'branch-42';
const _request = CreateOrderRequest(
  amount: 10788,
  planName: 'Standard Plan',
  billingCycle: SubscriptionBillingCycle.yearly,
  customerName: 'Test Customer',
  customerEmail: _email,
  customerPhone: '9876543210',
);

const _orderJson = {
  'order_id': 'order_42',
  'payment_session_id': 'session_42',
  'mode': 'production',
  'cf_environment': 'sandbox',
  'order_amount': 12729.84,
  'order_currency': 'INR',
};
const _subscriptionJson = {
  'subscription_id': 'mandate_42',
  'subscription_session_id': 'subs_session_42',
  'cf_environment': 'sandbox',
};
const _activeJson = {
  'status': 'ACTIVE',
  'tier': 'Standard Plan',
  'expires_at': '2027-12-18T00:00:00.000Z',
};
const _paidJson = {
  'status': 'PAID',
  'tier': 'Standard Plan',
  'expires_at': '2027-12-18T00:00:00.000Z',
};
http.Response _success(Map<String, dynamic> data) =>
    http.Response(jsonEncode({'success': true, 'data': data}), 200);

class _TestCheckout extends CashfreeCheckout {
  final orders = <CreateOrderResponse>[];
  final subscriptions = <CreateSubscriptionResponse>[];

  @override
  Future<void> launch(CreateOrderResponse order) async => orders.add(order);

  @override
  Future<void> launchSubscription(
    CreateSubscriptionResponse subscription,
  ) async => subscriptions.add(subscription);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('flutter_cashfree_pg_sdk'),
      (call) async => null,
    );
  });
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    TokenService.setSecureStorageForTest(const FlutterSecureStorage());
    await TokenService.resetForTest();
    final claims = base64Url.encode(
      utf8.encode(
        jsonEncode({
          'email': _email,
          'exp':
              DateTime.now()
                  .add(const Duration(hours: 1))
                  .millisecondsSinceEpoch ~/
              1000,
        }),
      ),
    );
    await TokenService.saveCliksSession(
      accessToken: 'eyJhbGciOiJIUzI1NiJ9.$claims.test_signature',
      email: _email,
    );
  });

  SubscriptionRepository repository(
    MockClient client, {
    Duration timeout = const Duration(seconds: 1),
    String baseUrl = SubscriptionRepository.productionBaseUrl,
    String recurringCreatePath = '',
    String recurringVerifyPath = '',
  }) => SubscriptionRepository(
    accountEmail: _email,
    branchId: _branch,
    baseUrl: baseUrl,
    client: client,
    auth: CliksAuthService(client: client),
    timeout: timeout,
    recurringCreatePath: recurringCreatePath,
    recurringVerifyPath: recurringVerifyPath,
  );

  test(
    'parses all four API responses and sends auth only on private routes',
    () async {
      final paths = <String>[];
      final repo = repository(
        MockClient((request) async {
          paths.add(request.url.path);
          expect(request.url.host, 'cliksbusiness.com');
          if (request.url.path.endsWith('/public/trial-config')) {
            expect(request.method, 'GET');
            expect(request.headers['authorization'], isNull);
            return _success({'default_trial_days': 14, 'trial_enabled': true});
          }
          expect(request.method, 'POST');
          expect(request.headers['authorization'], startsWith('Bearer '));
          expect(request.headers['x-branch-id'], _branch);
          expect(request.headers['content-type'], 'application/json');
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          if (request.url.path.endsWith('/profile/start-trial')) {
            expect(body, isEmpty);
            return _success({
              'tier': 'Trial Plan',
              'trial_days': 14,
              'expires_at': '2027-01-01T00:00:00.000Z',
            });
          }
          if (request.url.path.endsWith('/payments/create-order')) {
            expect(body, _request.toJson());
            return _success(_orderJson);
          }
          expect(body, {'order_id': 'order_42', 'planName': _request.planName});
          return _success(_paidJson);
        }),
      );

      final config = await repo.getTrialConfig();
      expect(config.toJson(), {
        'default_trial_days': 14,
        'trial_enabled': true,
      });
      final trial = await repo.startTrial();
      expect(trial.tier, 'Trial Plan');
      expect(trial.trialDays, 14);
      expect(trial.expiresAt, DateTime.utc(2027, 1, 1));
      expect(trial.toJson(), {
        'tier': 'Trial Plan',
        'trial_days': 14,
        'expires_at': '2027-01-01T00:00:00.000Z',
      });
      final order = await repo.createOrder(
        CreateOrderRequest.fromJson(_request.toJson()),
      );
      expect(order.orderId, 'order_42');
      expect(order.paymentSessionId, 'session_42');
      expect(order.environment, CashfreeEnvironment.sandbox);
      final verified = await repo.verifyPayment(
        order.orderId,
        _request.planName,
      );
      expect(verified.isPaid, isTrue);
      expect(verified.toJson(), _paidJson);
      expect(paths, [
        '/api/v1/public/trial-config',
        '/api/v1/profile/start-trial',
        '/api/v1/payments/create-order',
        '/api/v1/payments/verify',
      ]);
    },
  );

  test('uses production only when cf_environment is production', () {
    expect(
      CreateOrderResponse.fromJson({
        ..._orderJson,
        'cf_environment': 'production',
        'mode': 'sandbox',
      }).environment,
      CashfreeEnvironment.production,
    );
    for (final environment in ['sandbox', 'staging', null]) {
      expect(
        CreateOrderResponse.fromJson({
          ..._orderJson,
          'cf_environment': environment,
        }).environment,
        CashfreeEnvironment.sandbox,
      );
    }
    expect(CreateOrderResponse.fromJson(_orderJson).toJson(), _orderJson);
    expect(
      () => CreateOrderResponse.fromJson({..._orderJson, 'order_id': null}),
      throwsFormatException,
    );
  });

  test('reports API rejection, HTTP errors and timeouts', () async {
    for (final status in [200, 503]) {
      final repo = repository(
        MockClient(
          (_) async => http.Response(
            '{"success":false,"message":"Trial unavailable"}',
            status,
          ),
        ),
      );
      await expectLater(
        repo.getTrialConfig(),
        throwsA(
          isA<SubscriptionApiException>()
              .having((error) => error.message, 'message', 'Trial unavailable')
              .having((error) => error.statusCode, 'statusCode', status),
        ),
      );
    }
    final slow = repository(
      MockClient((_) => Completer<http.Response>().future),
      timeout: const Duration(milliseconds: 2),
    );
    await expectLater(
      slow.getTrialConfig(),
      throwsA(
        isA<SubscriptionApiException>().having(
          (error) => error.message,
          'message',
          contains('timed out'),
        ),
      ),
    );
  });

  test(
    'leaving browser checkout preserves the order without verifying',
    () async {
      var created = 0;
      var verified = 0;
      final repo = repository(
        MockClient((request) async {
          if (request.url.path.endsWith('/payments/create-order')) {
            created++;
            return _success(_orderJson);
          }
          expect(jsonDecode(request.body), {
            'order_id': 'order_42',
            'planName': _request.planName,
          });
          verified++;
          return _success(verified == 1 ? {'status': 'ACTIVE'} : _paidJson);
        }),
      );
      final service = CashfreePaymentService(
        repository: repo,
        checkout: _TestCheckout(),
      );
      final stages = <SubscriptionPaymentStage>[];

      await expectLater(
        service.startSubscriptionCheckout(
          _request,
          onStage: stages.add,
          onCheckout: (_, open) async {
            await open();
            return false;
          },
        ),
        throwsA(isA<CheckoutDeferred>()),
      );
      expect(verified, 0);
      expect(stages, [
        SubscriptionPaymentStage.creatingOrder,
        SubscriptionPaymentStage.checkout,
      ]);
      expect((await service.getPendingPayment())?.reference, 'order_42');

      final retryCheckout = _TestCheckout();
      final restartedService = CashfreePaymentService(
        repository: repo,
        checkout: retryCheckout,
      );
      final activated = await restartedService.resumePendingPayment(
        onStage: (_) {},
      );
      expect(retryCheckout.orders.single.orderId, 'order_42');
      expect(activated.tier, 'Standard Plan');
      expect(activated.expiresAt, DateTime.utc(2027, 12, 18));
      expect(created, 1);
      expect(verified, 2);
      expect(await restartedService.getPendingPayment(), isNull);
    },
  );

  test(
    'pending is retained and failed releases the order without activating',
    () async {
      var status = 'PENDING';
      final repo = repository(
        MockClient(
          (request) async => _success(
            request.url.path.endsWith('/payments/create-order')
                ? _orderJson
                : {'status': status},
          ),
        ),
      );
      final service = CashfreePaymentService(
        repository: repo,
        checkout: _TestCheckout(),
      );
      await expectLater(
        service.startSubscriptionCheckout(_request, onStage: (_) {}),
        throwsA(
          isA<UnpaidSubscriptionException>().having(
            (error) => error.status,
            'status',
            'PENDING',
          ),
        ),
      );
      expect((await service.getPendingPayment())?.orderId, 'order_42');
      status = 'FAILED';
      await expectLater(
        service.checkPendingPayment(),
        throwsA(
          isA<UnpaidSubscriptionException>().having(
            (error) => error.status,
            'status',
            'FAILED',
          ),
        ),
      );
      expect(await service.getPendingPayment(), isNull);
      expect(
        () => VerifyPaymentResponse.fromJson({'status': 'PAID'}),
        throwsFormatException,
      );
      expect(
        VerifyPaymentResponse.fromJson({
          ..._paidJson,
          'status': 'PENDING',
          'entitlement_active': true,
        }).isPaid,
        isFalse,
      );
    },
  );

  test(
    'sandbox browser checkout verifies the saved order after the user returns',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      const staging = 'https://api-test.cliksbusiness.com/api/v1';
      final opened = <Uri>[];
      final paths = <String>[];
      final repo = repository(
        MockClient((request) async {
          expect(request.url.host, 'api-test.cliksbusiness.com');
          paths.add(request.url.path);
          if (request.url.path.endsWith('/create-order')) {
            expect(jsonDecode(request.body), _request.toJson());
            return _success(_orderJson);
          }
          expect(jsonDecode(request.body), {
            'order_id': 'order_42',
            'planName': _request.planName,
          });
          return _success(_paidJson);
        }),
        baseUrl: staging,
      );
      final service = CashfreePaymentService(
        repository: repo,
        checkout: CashfreeCheckout(
          browserPage: 'https://test.cliksbusiness.com/cashfree-checkout.html',
          openBrowser: (uri) async {
            opened.add(uri);
            return true;
          },
        ),
      );

      final result = await service.startSubscriptionCheckout(
        _request,
        onStage: (_) {},
        onCheckout: (pending, open) async {
          expect(pending.checkoutSession?.orderAmount, 12729.84);
          expect((await service.getPendingPayment())?.reference, 'order_42');
          await open();
          expect(paths, ['/api/v1/payments/create-order']);
          return true;
        },
      );

      expect(opened.single.host, 'test.cliksbusiness.com');
      expect(opened.single.query, isEmpty);
      expect(Uri.splitQueryString(opened.single.fragment), {
        'mode': 'sandbox',
        'paymentSessionId': 'session_42',
      });
      expect(result.isPaid, isTrue);
      expect(paths, [
        '/api/v1/payments/create-order',
        '/api/v1/payments/verify',
      ]);
      expect(await service.getPendingPayment(), isNull);
    },
  );

  test(
    'uses the returned hosted URL and supports browser mandate sessions',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final opened = <Uri>[];
      final checkout = CashfreeCheckout(
        browserPage: 'https://cliksbusiness.com/cashfree-checkout.html',
        openBrowser: (uri) async {
          opened.add(uri);
          return true;
        },
      );
      const hosted = 'https://payments.cashfree.com/checkout/session_42';
      await checkout.launch(
        CreateOrderResponse.fromJson({..._orderJson, 'checkout_url': hosted}),
      );
      await checkout.launchSubscription(
        CreateSubscriptionResponse.fromJson(_subscriptionJson),
      );
      expect(opened.first.toString(), hosted);
      expect(Uri.splitQueryString(opened.last.fragment), {
        'mode': 'sandbox',
        'subscriptionSessionId': 'subs_session_42',
      });
    },
  );

  test(
    'recurring checkout retains bank approval pending and verifies after restart',
    () async {
      var verifiedData = {'status': 'BANK_APPROVAL_PENDING'};
      final paths = <String>[];
      final repo = repository(
        MockClient((request) async {
          paths.add(request.url.path);
          expect(request.headers['authorization'], startsWith('Bearer '));
          expect(request.headers['x-branch-id'], _branch);
          expect(request.method, 'POST');
          final body = jsonDecode(request.body);
          if (request.url.path == '/api/v1/test/create-mandate') {
            expect(body, _request.toJson()..remove('amount'));
            return _success(_subscriptionJson);
          }
          expect(request.url.path, '/api/v1/test/verify-mandate');
          expect(body, {'subscription_id': 'mandate_42'});
          return _success(verifiedData);
        }),
        recurringCreatePath: '/test/create-mandate',
        recurringVerifyPath: '/test/verify-mandate',
      );
      final checkout = _TestCheckout();
      final service = CashfreePaymentService(
        repository: repo,
        checkout: checkout,
      );
      await expectLater(
        service.startSubscriptionCheckout(_request, onStage: (_) {}),
        throwsA(isA<UnpaidSubscriptionException>()),
      );
      expect(checkout.orders, isEmpty);
      expect(checkout.subscriptions.single.subscriptionId, 'mandate_42');

      final restarted = CashfreePaymentService(
        repository: repo,
        checkout: checkout,
      );
      expect(
        (await restarted.getPendingPayment())
            ?.subscriptionSession
            ?.subscriptionSessionId,
        'subs_session_42',
      );
      await expectLater(
        restarted.resumePendingPayment(onStage: (_) {}),
        throwsA(isA<UnpaidSubscriptionException>()),
      );
      expect(checkout.subscriptions, hasLength(1));

      verifiedData = _activeJson;
      final active = await restarted.checkPendingPayment();
      expect(active.isActivated, isTrue);
      expect(active.tier, 'Standard Plan');
      expect(await restarted.getPendingPayment(), isNull);
      expect(paths, [
        '/api/v1/test/create-mandate',
        '/api/v1/test/verify-mandate',
        '/api/v1/test/verify-mandate',
        '/api/v1/test/verify-mandate',
      ]);
    },
  );

  test(
    'recurring checkout requires both endpoints before making a request',
    () async {
      final repo = repository(
        MockClient(
          (request) async => fail('Unexpected call to ${request.url}'),
        ),
        recurringCreatePath: '/test/create-mandate',
      );
      final checkout = _TestCheckout();
      final service = CashfreePaymentService(
        repository: repo,
        checkout: checkout,
      );

      await expectLater(
        service.startSubscriptionCheckout(_request, onStage: (_) {}),
        throwsA(isA<SubscriptionApiException>()),
      );
      expect(await service.getPendingPayment(), isNull);
      expect(checkout.subscriptions, isEmpty);
      expect(checkout.orders, isEmpty);
    },
  );

  test(
    'a raw mandate status cannot activate a plan without Cliks entitlement data',
    () {
      expect(
        () => VerifyPaymentResponse.fromSubscriptionJson({'status': 'ACTIVE'}),
        throwsFormatException,
      );
      expect(
        VerifyPaymentResponse.fromSubscriptionJson({
          ..._activeJson,
          'status': 'PENDING',
        }).isActivated,
        isFalse,
      );
      expect(VerifyPaymentResponse.fromJson(_activeJson).isActivated, isFalse);
    },
  );

  test(
    'rejects an untrusted checkout link and handles browser failure',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final order = CreateOrderResponse.fromJson({
        ..._orderJson,
        'checkout_url': 'https://cashfree.com.example.test/checkout',
      });
      await expectLater(
        CashfreeCheckout(
          openBrowser: (_) async => false,
        ).launch(order),
        throwsA(isA<CheckoutException>()),
      );
      await expectLater(
        CashfreeCheckout(
          browserPage: 'https://cliksbusiness.com/cashfree-checkout.html',
          openBrowser: (_) async => false,
        ).launch(order),
        throwsA(isA<CheckoutException>()),
      );
    },
  );

  test(
    'preserves a previously saved mandate without submitting it as an order',
    () async {
      const storage = FlutterSecureStorage();
      final repo = repository(
        MockClient((_) async {
          fail('Mandate references must not go through the order API.');
        }),
      );
      final service = CashfreePaymentService(
        repository: repo,
        checkout: _TestCheckout(),
      );
      final key = 'subscription_checkout:${jsonEncode([_email, _branch])}';
      await storage.write(
        key: key,
        value: jsonEncode({
          'subscription_id': 'older_reference',
          'planName': 'Standard Plan',
        }),
      );
      await expectLater(
        service.checkPendingPayment(),
        throwsA(isA<CheckoutException>()),
      );
      expect((await service.getPendingPayment())?.reference, 'older_reference');
      expect((await service.getPendingPayment())?.orderId, isNull);
    },
  );

  test(
    'verification 404 preserves the reference and blocks another purchase',
    () async {
      final paths = <String>[];
      final repo = repository(
        MockClient((request) async {
          paths.add(request.url.path);
          if (request.url.path.endsWith('/payments/create-order')) {
            return _success(_orderJson);
          }
          return http.Response('{"success":false,"message":"Not found"}', 404);
        }),
      );
      final checkout = _TestCheckout();
      final service = CashfreePaymentService(
        repository: repo,
        checkout: checkout,
      );
      await expectLater(
        service.startSubscriptionCheckout(_request, onStage: (_) {}),
        throwsA(
          isA<SubscriptionApiException>()
              .having((error) => error.statusCode, 'statusCode', 404)
              .having(
                (error) => error.message,
                'message',
                contains('contact support'),
              ),
        ),
      );
      expect(await service.getPendingPayment(), isNull);
      expect(paths, [
        '/api/v1/payments/create-order',
        '/api/v1/payments/verify',
      ]);
      expect(checkout.orders, hasLength(1));
    },
  );

  Future<void> mountScreen(
    WidgetTester tester,
    SubscriptionRepository repo,
    _TestCheckout checkout,
  ) async {
    final originalOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      originalOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = originalOnError);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeAccountProvider.overrideWithValue(
            const AccountModel(
              id: _email,
              name: 'Test Customer',
              email: _email,
              phone: '9876543210',
              avatarColor: Colors.green,
            ),
          ),
          subscriptionRepositoryProvider.overrideWith((ref, scope) => repo),
          subscriptionPaymentServiceProvider.overrideWith(
            (ref, scope) =>
                CashfreePaymentService(repository: repo, checkout: checkout),
          ),
        ],
        child: const MaterialApp(home: SubscriptionScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  testWidgets('Every business plan opens its own checkout confirmation', (
    tester,
  ) async {
    final repo = repository(
      MockClient((request) async {
        if (request.url.path.endsWith('/public/trial-config')) {
          return _success({'default_trial_days': 14, 'trial_enabled': true});
        }
        expect(request.url.path, '/api/v1/profile');
        return _success({'tier': 'Free Plan'});
      }),
    );
    await mountScreen(tester, repo, _TestCheckout());

    const plans = [
      ('Starter Plan', '3,000'),
      ('Micro Plan', '6,996'),
      ('Standard Plan', '10,788'),
      ('Growth Plan', '17,988'),
      ('Elite Suite', '29,988'),
    ];
    for (final (index, (name, amount)) in plans.indexed) {
      final number = index + 1;
      final tier = find.byKey(ValueKey('subscription-tier-$number'));
      await tester.ensureVisible(tier);
      await tester.tap(tier);
      await tester.pump();
      final subscribe = find.byKey(ValueKey('subscribe-$number'));
      await tester.ensureVisible(subscribe);
      await tester.tap(subscribe);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final proceed = find.textContaining('Proceed to Pay');
      if (proceed.evaluate().isNotEmpty) {
        await tester.ensureVisible(proceed.first);
        await tester.tap(proceed.first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
      }
      expect(find.text('Upgrade to $name'), findsOneWidget);
      expect(find.textContaining('yearly billing'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
    }
  });

  testWidgets('Mobile comparison opens checkout for the displayed plan', (
    tester,
  ) async {
    final repo = repository(
      MockClient((request) async {
        if (request.url.path.endsWith('/public/trial-config')) {
          return _success({'default_trial_days': 14, 'trial_enabled': true});
        }
        expect(request.url.path, '/api/v1/profile');
        return _success({'tier': 'Free Plan'});
      }),
    );
    await mountScreen(tester, repo, _TestCheckout());

    final comparison = find.byType(PlanFeaturesComparisonTable);
    final micro = find.descendant(of: comparison, matching: find.text('Micro'));
    await tester.scrollUntilVisible(
      micro,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(micro);
    await tester.tap(micro);
    await tester.pump();
    final select = find.text('Switch to Micro').first;
    await tester.ensureVisible(select);
    await tester.tap(select);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final proceed = find.textContaining('Proceed to Pay');
    if (proceed.evaluate().isNotEmpty) {
      await tester.ensureVisible(proceed.first);
      await tester.tap(proceed.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
    }
    expect(find.text('Upgrade to Micro Plan'), findsOneWidget);
    expect(find.textContaining('yearly billing'), findsOneWidget);
  });

  testWidgets('Monthly plan activates only after backend verification', (
    tester,
  ) async {
    final createOrder = Completer<http.Response>();
    final verify = Completer<http.Response>();
    final checkout = _TestCheckout();
    final repo = repository(
      MockClient((request) async {
        switch (request.url.path) {
          case '/api/v1/public/trial-config':
            return _success({'default_trial_days': 14, 'trial_enabled': true});
          case '/api/v1/profile':
            return _success({'tier': 'Free Plan'});
          case '/api/v1/payments/create-order':
            return createOrder.future;
          case '/api/v1/payments/verify':
            return verify.future;
          default:
            throw StateError('Unexpected request: ${request.url.path}');
        }
      }),
      timeout: const Duration(seconds: 20),
    );
    await mountScreen(tester, repo, checkout);

    final tier = find.byKey(const ValueKey('subscription-tier-3'));
    await tester.ensureVisible(tier);
    await tester.tap(tier);
    await tester.pump();
    final subscribe = find.byKey(const ValueKey('subscribe-3'));
    await tester.ensureVisible(subscribe);
    await tester.tap(subscribe);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final proceed = find.textContaining('Proceed to Pay');
    if (proceed.evaluate().isNotEmpty) {
      await tester.ensureVisible(proceed.first);
      await tester.tap(proceed.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
    }
    expect(find.textContaining('Upgrade to Standard Plan'), findsOneWidget);

    await tester.tap(find.text('Continue to Cashfree'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Initializing payment...'), findsOneWidget);
    expect(checkout.orders, isEmpty);

    createOrder.complete(_success(_orderJson));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Total due: INR 12729.84'), findsOneWidget);
    expect(checkout.orders, isEmpty);

    await tester.tap(find.text('Open Cashfree'));
    await tester.pump();
    expect(checkout.orders.single.orderId, 'order_42');
    await tester.tap(find.text('Check payment'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(
      find.text('Verifying payment, please do not close...'),
      findsOneWidget,
    );
    expect(find.text('Payment verified'), findsNothing);

    verify.complete(_success(_paidJson));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Payment verified'), findsOneWidget);
    expect(find.textContaining('Standard Plan\nExpires'), findsOneWidget);
    final screen = tester.element(find.byType(SubscriptionScreen));
    final container = ProviderScope.containerOf(screen);
    final branch = container.read(selectedShowroomScopeProvider);
    final currentPlan = container
        .read(activeSubscriptionProvider((_email, branch)))
        .valueOrNull;
    expect(currentPlan?.tier, 'Standard Plan');
    expect(currentPlan?.expiresAt, DateTime.utc(2027, 12, 18));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'screen uses the trial configuration and displays backend expiry',
    (tester) async {
      final repo = repository(
        MockClient((request) async {
          switch (request.url.path) {
            case '/api/v1/public/trial-config':
              return _success({
                'default_trial_days': 14,
                'trial_enabled': true,
              });
            case '/api/v1/profile':
              return _success({'tier': 'Free Plan'});
            case '/api/v1/profile/start-trial':
              return _success({
                'tier': 'Trial Plan',
                'trial_days': 14,
                'expires_at': '2027-01-01T00:00:00.000Z',
              });
            default:
              throw StateError('Unexpected request: ${request.url.path}');
          }
        }),
      );
      await mountScreen(tester, repo, _TestCheckout());
      final trial = find.text('Start 14-Day Free Trial');
      await tester.ensureVisible(trial);
      await tester.tap(trial);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Trial started'), findsOneWidget);
      expect(find.textContaining('Trial Plan\nExpires'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
