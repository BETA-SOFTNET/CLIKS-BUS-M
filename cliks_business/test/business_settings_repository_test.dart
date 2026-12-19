import 'dart:convert';

import 'package:clicks_business_frontend/core/network/cliks_auth_service.dart';
import 'package:clicks_business_frontend/core/network/token_service.dart';
import 'package:clicks_business_frontend/features/settings/data/business_settings_repository.dart';
import 'package:clicks_business_frontend/features/settings/pages/settings_page.dart';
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

  test(
    'reads nested settings and updates only edited settings and profile keys',
    () async {
      final settings = <String, dynamic>{
        'registeredAddress': 'Old address',
        'signatureUrl': 'https://example.test/signature.png',
        'deliveryChallan': true,
        'unknownField': 'preserve me',
      };
      final profile = <String, dynamic>{
        'business_name': 'Organization',
        'address': 'Old address',
        'settings': jsonEncode({'registeredAddress': 'Stale address'}),
      };
      final repo = repository(
        MockClient((request) async {
          expect(request.headers['authorization'], 'Bearer $accessToken');
          expect(request.headers['x-branch-id'], 'Main Showroom');
          final isSettings = request.url.path == '/api/v1/settings';
          expect(
            request.url.path,
            isSettings ? '/api/v1/settings' : '/api/v1/profile',
          );
          final target = isSettings ? settings : profile;
          if (request.method == 'PATCH') {
            final payload = jsonDecode(request.body) as Map<String, dynamic>;
            expect(
              payload,
              isSettings
                  ? {
                      'registeredAddress': 'Updated address',
                      'signatureUrl': null,
                    }
                  : {'address': 'Updated address'},
            );
            target.addAll(payload);
          } else {
            expect(request.method, 'GET');
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': isSettings ? {'settings': target} : target,
            }),
            200,
          );
        }),
      );

      final before = await repo.load();
      expect(before['companyName'], 'Organization');
      expect(before['registeredAddress'], 'Old address');
      expect(before.containsKey('notifications'), isFalse);

      final saved = await repo.save({
        'registeredAddress': 'Updated address',
        'signatureUrl': null,
      });
      expect(saved['registeredAddress'], 'Updated address');
      expect(saved['signatureUrl'], isNull);
      expect(saved['unknownField'], 'preserve me');
    },
  );

  test('fails when a successful PATCH does not persist the edit', () async {
    final repo = repository(
      MockClient((request) async {
        expect(request.url.path, '/api/v1/settings');
        return http.Response(
          request.method == 'PATCH'
              ? '{"success":true}'
              : '{"success":true,"data":{"notifications":true}}',
          200,
        );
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
  });

  test('surfaces API-level rejection on HTTP 200', () async {
    final repo = repository(
      MockClient((request) async {
        expect(request.method, 'PATCH');
        return http.Response(
          '{"success":false,"message":"Invalid configuration"}',
          200,
        );
      }),
    );

    await expectLater(
      repo.save({'notifications': false}),
      throwsA(
        isA<CliksAuthException>().having(
          (error) => error.message,
          'message',
          'Invalid configuration',
        ),
      ),
    );
  });

  testWidgets('mobile Org Profile deploys the edited address and reloads it', (
    tester,
  ) async {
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
        final isSettings = request.url.path.endsWith('/settings');
        final data = isSettings ? settings : profile;
        if (request.method == 'PATCH') {
          writes.add(request.url.path);
          final patch = jsonDecode(request.body) as Map<String, dynamic>;
          expect(patch, {
            isSettings ? 'registeredAddress' : 'address': updatedAddress,
          });
          data.addAll(patch);
        }
        return http.Response(jsonEncode({'success': true, 'data': data}), 200);
      }),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          businessSettingsRepositoryProvider.overrideWith((ref, scope) => repo),
        ],
        child: const MaterialApp(home: SettingsPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customization'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(Tab, 'FIN-PRO'), findsNothing);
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
    expect(writes, ['/api/v1/settings', '/api/v1/profile']);
    expect(find.widgetWithText(TextField, updatedAddress), findsOneWidget);
  });
}
