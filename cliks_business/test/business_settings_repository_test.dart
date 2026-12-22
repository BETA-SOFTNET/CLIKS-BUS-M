import 'dart:convert';

import 'package:clicks_business_frontend/core/network/cliks_auth_service.dart';
import 'package:clicks_business_frontend/core/network/token_service.dart';
import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/features/settings/data/business_settings_repository.dart';
import 'package:clicks_business_frontend/features/settings/pages/settings_page.dart';
import 'package:clicks_business_frontend/models/account_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const email = 'settings@example.test';
  late String accessToken;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    TokenService.setSecureStorageForTest(const FlutterSecureStorage());
    await TokenService.resetForTest();
    final expires = DateTime.now().add(const Duration(hours: 1));
    final claims = base64Url.encode(
      utf8.encode(
        jsonEncode({
          'email': email,
          'exp': expires.millisecondsSinceEpoch ~/ 1000,
        }),
      ),
    );
    accessToken = 'eyJhbGciOiJIUzI1NiJ9.$claims.test_signature';
    await TokenService.saveCliksSession(accessToken: accessToken, email: email);
  });

  BusinessSettingsRepository repository(MockClient client) =>
      BusinessSettingsRepository(
        accountEmail: email,
        branchId: 'Main Showroom',
        auth: CliksAuthService(client: client),
      );

  http.Response envelope(Map<String, dynamic> data) =>
      http.Response(jsonEncode({'success': true, 'data': data}), 200);

  test(
    'saves each edited field to its own API and reloads after all writes',
    () async {
      final settings = <String, dynamic>{
        'registeredAddress': 'Stale address',
        'signatureUrl': 'https://example.test/signature.png',
        'deliveryChallan': true,
        'unknownField': 'preserve me',
        'prefixSale': 'OLD',
        'loyaltyEnabled': false,
      };
      final profile = <String, dynamic>{
        'business_name': 'Organization',
        'address': 'Old address',
        'phone': '12345',
        'settings': jsonEncode({'registeredAddress': 'Older address'}),
      };
      final loyalty = <String, dynamic>{
        'loyalty_enabled': true,
        'point_value_currency': '1.50',
        'customProgramName': 'Keep this program name',
      };
      final expectedWrites = {
        '/settings': (
          'PATCH',
          {'phone': '54321', 'signatureUrl': null, 'invoicePrefix': 'NEW'},
        ),
        '/profile': ('PATCH', {'address': 'New address'}),
        '/loyalty/program-settings': ('PATCH', {'pointValueCurrency': 2}),
      };
      final calls = <String>[];
      final repo = repository(
        MockClient((request) async {
          expect(request.headers['authorization'], 'Bearer $accessToken');
          expect(request.headers['x-branch-id'], 'Main Showroom');
          final path = request.url.path.substring('/api/v1'.length);
          calls.add('${request.method} $path');
          final target = switch (path) {
            '/settings' => settings,
            '/profile' => profile,
            '/loyalty/program-settings' => loyalty,
            _ => throw StateError('Unexpected request to $path'),
          };
          if (request.method != 'GET') {
            final payload = jsonDecode(request.body) as Map<String, dynamic>;
            final (method, body) = expectedWrites[path]!;
            expect(request.method, method);
            expect(payload, body);
            target.addAll(payload);
            return http.Response('', 204);
          }
          return envelope(path == '/settings' ? {'settings': target} : target);
        }),
      );

      final before = await repo.load();
      expect(before['companyName'], 'Organization');
      expect(before['registeredAddress'], 'Old address');
      expect(before['invoicePrefix'], 'OLD');
      expect(before['loyaltyEnabled'], isTrue);
      expect(before['pointValueCurrency'], '1.50');
      calls.clear();

      final saved = await repo.save({
        'registeredAddress': 'New address',
        'phone': '54321',
        'signatureUrl': null,
        'invoicePrefix': 'NEW',
        'pointValueCurrency': 2,
      });
      expect(calls.take(3), [
        'PATCH /settings',
        'PATCH /profile',
        'PATCH /loyalty/program-settings',
      ]);
      expect(
        calls.skip(3),
        unorderedEquals([
          'GET /settings',
          'GET /profile',
          'GET /loyalty/program-settings',
        ]),
      );
      expect(saved['registeredAddress'], 'New address');
      expect(saved['phone'], '54321');
      expect(saved['signatureUrl'], isNull);
      expect(saved['unknownField'], 'preserve me');
      expect(saved['invoicePrefix'], 'NEW');
      expect(saved['pointValueCurrency'], 2);
      expect(loyalty['customProgramName'], 'Keep this program name');
    },
  );

  test('uses PATCH for /settings and /profile writes', () async {
    final methods = <String>[];
    final repo = repository(
      MockClient((request) async {
        if (request.url.path.endsWith('/profile')) {
          if (request.method == 'PATCH') {
            methods.add('PATCH /profile');
            return http.Response('', 204);
          }
          return envelope({'business_name': 'New Co', 'address': 'Addr 2'});
        }
        if (request.url.path.endsWith('/program-settings')) {
          return http.Response('Not found', 404);
        }
        if (request.method == 'PATCH') {
          methods.add('PATCH /settings');
          return http.Response('', 204);
        }
        return envelope({'allowCreditSales': '0'});
      }),
    );

    final saved = await repo.save({
      'allowCreditSales': false,
      'companyName': 'New Co',
      'registeredAddress': 'Addr 2',
    });
    expect(methods, ['PATCH /settings', 'PATCH /profile']);
    expect(saved['allowCreditSales'], '0');
    expect(saved['companyName'], 'New Co');
    expect(saved['registeredAddress'], 'Addr 2');
  });

  test(
    'fails when a successful settings write does not persist the edit',
    () async {
      final repo = repository(
        MockClient((request) async {
          if (!request.url.path.endsWith('/settings')) return envelope({});
          return request.method == 'PATCH'
              ? http.Response('{"success":true}', 200)
              : envelope({'notifications': true});
        }),
      );

      await expectLater(
        repo.save({'notifications': false}),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('notifications'),
          ),
        ),
      );
    },
  );

  test('fails when the loyalty program does not persist a change', () async {
    final repo = repository(
      MockClient((request) async {
        if (!request.url.path.endsWith('/program-settings')) {
          return envelope({});
        }
        if (request.method == 'PATCH') return http.Response('', 204);
        return envelope({'point_value_currency': '1'});
      }),
    );

    await expectLater(
      repo.save({'pointValueCurrency': 2}),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('pointValueCurrency'),
        ),
      ),
    );
  });

  test(
    'surfaces API-level rejection on HTTP 200 without another write',
    () async {
      final repo = repository(
        MockClient((request) async {
          expect(request.method, 'PATCH');
          expect(request.url.path, '/api/v1/settings');
          return http.Response(
            '{"success":false,"message":"Invalid configuration"}',
            200,
          );
        }),
      );

      await expectLater(
        repo.save({'notifications': false, 'companyName': 'New name'}),
        throwsA(
          isA<CliksAuthException>().having(
            (error) => error.message,
            'message',
            'Invalid configuration',
          ),
        ),
      );
    },
  );

  test('surfaces the HTTP failure when the backend returns HTML', () async {
    final repo = repository(
      MockClient((request) async {
        expect(request.method, 'PATCH');
        return http.Response('<html>Bad gateway</html>', 502);
      }),
    );

    await expectLater(
      repo.save({'notifications': false}),
      throwsA(
        isA<CliksAuthException>().having(
          (error) => error.message,
          'message',
          'PATCH /settings failed (HTTP 502).',
        ),
      ),
    );
  });

  test('rejects a malformed success envelope on load', () async {
    final repo = repository(
      MockClient((request) async {
        if (!request.url.path.endsWith('/settings')) return envelope({});
        return http.Response('{"success":true,"data":[]}', 200);
      }),
    );

    await expectLater(repo.load(), throwsFormatException);
  });

  testWidgets(
    'mobile Org Profile keeps an edited address through a failed save and retry',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const updatedAddress = 'Updated address from mobile';
      final settings = <String, dynamic>{'companyName': 'Test Organization'};
      final profile = <String, dynamic>{'address': 'Original address'};
      final writes = <String>[];
      final repo = repository(
        MockClient((request) async {
          if (request.url.path.endsWith('/program-settings')) {
            return envelope({});
          }
          final isSettings = request.url.path.endsWith('/settings');
          final data = isSettings ? settings : profile;
          if (request.method == 'PATCH') {
            writes.add(request.url.path);
            final patch = jsonDecode(request.body) as Map<String, dynamic>;
            expect(patch, {'address': updatedAddress});
            if (writes.length == 1) {
              return http.Response(
                '{"message":"Profile temporarily unavailable"}',
                503,
              );
            }
            data.addAll(patch);
          }
          return envelope(data);
        }),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activeAccountProvider.overrideWithValue(
              const AccountModel(
                id: email,
                name: 'Settings Test',
                email: email,
                avatarColor: Colors.blue,
                isActive: true,
              ),
            ),
            businessSettingsRepositoryProvider.overrideWith(
              (ref, scope) => repo,
            ),
          ],
          child: const MaterialApp(home: SettingsPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Customization'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(Tab, 'FIN-PRO'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'PLD'), findsOneWidget);

      final address = find.widgetWithText(TextField, 'Original address');
      await tester.ensureVisible(address);
      await tester.enterText(address, updatedAddress);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      final deploy = find.text('Deploy Config').hitTestable();
      expect(deploy, findsOneWidget);
      await tester.tap(deploy);
      await tester.pumpAndSettle();
      expect(writes, ['/api/v1/profile']);
      expect(find.text('Profile temporarily unavailable'), findsOneWidget);
      expect(profile['address'], 'Original address');
      expect(find.widgetWithText(TextField, updatedAddress), findsOneWidget);

      await tester.tap(deploy);
      await tester.pumpAndSettle();
      expect(writes, ['/api/v1/profile', '/api/v1/profile']);
      expect(profile['address'], updatedAddress);
      expect(find.text('Configuration saved.'), findsOneWidget);
      expect(find.widgetWithText(TextField, updatedAddress), findsOneWidget);
    },
  );
}
