import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:clicks_business_frontend/core/network/cliks_auth_service.dart';
import 'package:clicks_business_frontend/core/network/token_service.dart';
import 'package:clicks_business_frontend/features/auth/notifiers/auth_notifier.dart';
import 'package:clicks_business_frontend/features/auth/notifiers/login_notifier.dart';

String _makeJwt({
  required String email,
  required Duration expiresIn,
  String tag = 'tok',
}) {
  final exp = DateTime.now().toUtc().add(expiresIn).millisecondsSinceEpoch ~/ 1000;
  final header = base64Url
      .encode(utf8.encode(jsonEncode({'alg': 'HS256', 'typ': 'JWT'})))
      .replaceAll('=', '');
  final payload = base64Url
      .encode(
        utf8.encode(
          jsonEncode({
            'email': email,
            'sub': email,
            'tag': tag,
            'exp': exp,
          }),
        ),
      )
      .replaceAll('=', '');
  return '$header.$payload.sig_$tag';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    TokenService.setSecureStorageForTest(const FlutterSecureStorage());
    await TokenService.resetForTest();
  });

  group('BNX Mail SSO -> Cliks Business Auth Lifecycle', () {
    test('Test 1: Fresh SSO login exchanges BNX token with appType=BUSINESS and persists session securely', () async {
      final bnxJwt = _makeJwt(
        email: 'sridhar@bnxmail.com',
        expiresIn: const Duration(hours: 2),
        tag: 'bnx1',
      );
      final cliksJwt = _makeJwt(
        email: 'sridhar@bnxmail.com',
        expiresIn: const Duration(hours: 1),
        tag: 'cliks1',
      );
      const cliksRefresh = 'cliks_refresh_opaque_token_v1';

      Map<String, dynamic>? capturedSsoBody;
      final client = MockClient((req) async {
        if (req.url.toString() == 'https://api.cliksbusiness.com/api/v1/auth/sso') {
          capturedSsoBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'accessToken': cliksJwt,
                'refreshToken': cliksRefresh,
                'user': {
                  'id': 28,
                  'name': 'sridharan br',
                  'email': 'sridhar@bnxmail.com',
                  'role': 'ORG_ADMIN',
                  'is_primary': false,
                },
              },
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final cliksAuth = CliksAuthService(client: client);
      final loginNotifier = LoginNotifier(
        cliksAuth: cliksAuth,
        bnxLoginHandler: (email, password) async => bnxJwt,
      );

      final ok = await loginNotifier.signIn('sridhar@bnxmail.com', 'Secret#123');
      expect(ok, isTrue);
      expect(capturedSsoBody, isNotNull);
      expect(capturedSsoBody!['bnxToken'], bnxJwt);
      expect(capturedSsoBody!['appType'], 'BUSINESS');

      expect(loginNotifier.value.cliksUser?.id, 28);
      expect(loginNotifier.value.cliksUser?.role, 'ORG_ADMIN');
      expect(loginNotifier.value.cliksUser?.isPrimary, isFalse);

      // Verify separate secure token storage
      expect(await TokenService.getBnxToken('sridhar@bnxmail.com'), bnxJwt);
      expect(await TokenService.getCliksAccessToken('sridhar@bnxmail.com'), cliksJwt);
      expect(await TokenService.getCliksRefreshToken('sridhar@bnxmail.com'), cliksRefresh);

      // Verify tokens are NEVER written to plain-text .bnx_local_store.json
      final testStore = File('${Directory.systemTemp.path}/bnx_test_local_store.json');
      if (testStore.existsSync()) {
        final rawFile = testStore.readAsStringSync();
        expect(rawFile.contains(bnxJwt), isFalse);
        expect(rawFile.contains(cliksJwt), isFalse);
        expect(rawFile.contains(cliksRefresh), isFalse);
      }
    });

    test('Test 1b: Login fails cleanly and blocks dashboard if SSO fails or returns incomplete tokens', () async {
      final bnxJwt = _makeJwt(
        email: 'fail@bnxmail.com',
        expiresIn: const Duration(hours: 2),
        tag: 'bnxfail',
      );
      final client = MockClient((req) async {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'accessToken': _makeJwt(
                email: 'fail@bnxmail.com',
                expiresIn: const Duration(hours: 1),
                tag: 'partial',
              ),
              'refreshToken': '', // Missing refresh token must be rejected
            },
          }),
          200,
        );
      });

      final cliksAuth = CliksAuthService(client: client);
      final loginNotifier = LoginNotifier(
        cliksAuth: cliksAuth,
        bnxLoginHandler: (_, _) async => bnxJwt,
      );

      final ok = await loginNotifier.signIn('fail@bnxmail.com', 'Secret#123');
      expect(ok, isFalse);
      expect(loginNotifier.value.generalError, isNotNull);
      expect(await TokenService.getCliksAccessToken('fail@bnxmail.com'), isNull);
    });

    test('Test 2: GET /auth/me and protected Books/Sales/Inventory calls include Cliks Bearer token & x-branch-id', () async {
      final cliksJwt = _makeJwt(
        email: 'me@bnxmail.com',
        expiresIn: const Duration(hours: 1),
        tag: 'mejwt',
      );
      await TokenService.saveUserInfo(email: 'me@bnxmail.com');
      await TokenService.saveCliksSession(
        accessToken: cliksJwt,
        refreshToken: 'refresh_me_v1',
        email: 'me@bnxmail.com',
      );

      final seenRequests = <Map<String, String?>>[];
      final client = MockClient((req) async {
        seenRequests.add({
          'path': req.url.path,
          'auth': req.headers['Authorization'],
          'branch': req.headers['x-branch-id'],
        });
        if (req.url.path.endsWith('/auth/me')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 28,
                'name': 'sridharan br',
                'email': 'me@bnxmail.com',
                'role': 'ORG_ADMIN',
                'is_primary': false,
              },
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final cliksAuth = CliksAuthService(client: client);
      cliksAuth.setCurrentBranchId('BR-101');

      final user = await cliksAuth.fetchCurrentUser(accountEmail: 'me@bnxmail.com');
      expect(user?.name, 'sridharan br');
      expect(user?.role, 'ORG_ADMIN');

      final salesRes = await cliksAuth.sendAuthorized(
        method: 'GET',
        endpoint: '/sales/orders',
        accountEmail: 'me@bnxmail.com',
      );
      expect(salesRes.statusCode, 200);

      final invRes = await cliksAuth.sendAuthorized(
        method: 'GET',
        endpoint: '/products',
        branchId: 'BR-202',
        accountEmail: 'me@bnxmail.com',
      );
      expect(invRes.statusCode, 200);

      expect(seenRequests.length, 3);
      for (final req in seenRequests) {
        expect(req['auth'], 'Bearer $cliksJwt');
      }
      expect(seenRequests[1]['branch'], 'BR-101');
      expect(seenRequests[2]['branch'], 'BR-202');
    });

    test('Test 3: Expired/rejected access token triggers single POST /auth/refresh and retries once', () async {
      final expiredJwt = _makeJwt(
        email: 'exp@bnxmail.com',
        expiresIn: const Duration(hours: 1),
        tag: 'old_cliks',
      );
      final freshJwt = _makeJwt(
        email: 'exp@bnxmail.com',
        expiresIn: const Duration(hours: 1),
        tag: 'new_cliks',
      );
      await TokenService.saveUserInfo(email: 'exp@bnxmail.com');
      await TokenService.saveCliksSession(
        accessToken: expiredJwt,
        refreshToken: 'refresh_old_1',
        email: 'exp@bnxmail.com',
      );

      var refreshCalls = 0;
      var dataCalls = 0;
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/auth/refresh')) {
          refreshCalls++;
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['refreshToken'], 'refresh_old_1');
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'accessToken': freshJwt,
                'refreshToken': 'refresh_new_2',
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/accounting/summary')) {
          dataCalls++;
          if (req.headers['Authorization'] == 'Bearer $expiredJwt') {
            return http.Response(jsonEncode({'message': 'Expired'}), 401);
          }
          if (req.headers['Authorization'] == 'Bearer $freshJwt') {
            return http.Response(jsonEncode({'success': true, 'data': {'ok': true}}), 200);
          }
        }
        return http.Response('Bad request', 400);
      });

      final cliksAuth = CliksAuthService(client: client);
      final res = await cliksAuth.sendAuthorized(
        method: 'GET',
        endpoint: '/accounting/summary',
        accountEmail: 'exp@bnxmail.com',
      );

      expect(res.statusCode, 200);
      expect(refreshCalls, 1);
      expect(dataCalls, 2); // Initial 401 + exactly 1 retry
      expect(await TokenService.getCliksAccessToken('exp@bnxmail.com'), freshJwt);
      expect(await TokenService.getCliksRefreshToken('exp@bnxmail.com'), 'refresh_new_2');
    });

    test('Test 4: Concurrent 401 responses share a single-flight POST /auth/refresh', () async {
      final staleJwt = _makeJwt(
        email: 'conc@bnxmail.com',
        expiresIn: const Duration(hours: 1),
        tag: 'stale_c',
      );
      final freshJwt = _makeJwt(
        email: 'conc@bnxmail.com',
        expiresIn: const Duration(hours: 1),
        tag: 'fresh_c',
      );
      await TokenService.saveUserInfo(email: 'conc@bnxmail.com');
      await TokenService.saveCliksSession(
        accessToken: staleJwt,
        refreshToken: 'refresh_conc_1',
        email: 'conc@bnxmail.com',
      );

      var refreshCalls = 0;
      final refreshGate = Completer<void>();

      final client = MockClient((req) async {
        if (req.url.path.endsWith('/auth/refresh')) {
          refreshCalls++;
          await refreshGate.future;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'accessToken': freshJwt,
                'refreshToken': 'refresh_conc_2',
              },
            }),
            200,
          );
        }
        if (req.headers['Authorization'] == 'Bearer $staleJwt') {
          return http.Response(jsonEncode({'message': 'Expired'}), 401);
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final cliksAuth = CliksAuthService(client: client);
      final futures = [
        cliksAuth.sendAuthorized(method: 'GET', endpoint: '/products', accountEmail: 'conc@bnxmail.com'),
        cliksAuth.sendAuthorized(method: 'GET', endpoint: '/sales/orders', accountEmail: 'conc@bnxmail.com'),
        cliksAuth.sendAuthorized(method: 'GET', endpoint: '/crm/customers', accountEmail: 'conc@bnxmail.com'),
        cliksAuth.sendAuthorized(method: 'GET', endpoint: '/staffing/employees', accountEmail: 'conc@bnxmail.com'),
      ];

      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(refreshCalls, 1);
      refreshGate.complete();

      final responses = await Future.wait(futures);
      expect(responses.every((r) => r.statusCode == 200), isTrue);
      expect(refreshCalls, 1);
    });

    test('Test 5: Rejected refresh token clears Cliks session, updates AuthNotifier, keeps BNX token, and does not loop', () async {
      final bnxJwt = _makeJwt(
        email: 'revoked@bnxmail.com',
        expiresIn: const Duration(hours: 2),
        tag: 'bnx_keep',
      );
      final oldCliksJwt = _makeJwt(
        email: 'revoked@bnxmail.com',
        expiresIn: const Duration(hours: 1),
        tag: 'cliks_rev',
      );
      await TokenService.saveUserInfo(email: 'revoked@bnxmail.com');
      await TokenService.saveBnxToken(bnxJwt, email: 'revoked@bnxmail.com');
      await TokenService.saveCliksSession(
        accessToken: oldCliksJwt,
        refreshToken: 'revoked_refresh',
        email: 'revoked@bnxmail.com',
      );

      var refreshCalls = 0;
      var protectedCalls = 0;
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/auth/refresh')) {
          refreshCalls++;
          return http.Response(jsonEncode({'message': 'Refresh token expired'}), 401);
        }
        protectedCalls++;
        return http.Response(jsonEncode({'message': 'Unauthorized'}), 401);
      });

      final cliksAuth = CliksAuthService(client: client);
      final authNotifier = AuthNotifier(
        cliksAuth: cliksAuth,
        checkInitialOnCreate: false,
      );
      authNotifier.login();
      expect(authNotifier.state.isLoggedIn, isTrue);

      await expectLater(
        cliksAuth.sendAuthorized(
          method: 'GET',
          endpoint: '/accounting/summary',
          accountEmail: 'revoked@bnxmail.com',
        ),
        throwsA(isA<CliksAuthException>()),
      );

      expect(refreshCalls, 1);
      expect(protectedCalls, 1); // No retry loop when refresh fails
      expect(authNotifier.state.isLoggedIn, isFalse);
      expect(authNotifier.state.isCliksAuthenticated, isFalse);
      expect(authNotifier.state.sessionExpiredMessage, isNotEmpty);

      // Cliks session cleared, BNX token preserved separately
      expect(await TokenService.getCliksAccessToken('revoked@bnxmail.com'), isNull);
      expect(await TokenService.getCliksRefreshToken('revoked@bnxmail.com'), isNull);
      expect(await TokenService.getBnxToken('revoked@bnxmail.com'), bnxJwt);
    });

    test('Test 6: App restart restores session and proactively refreshes expired accessToken before dashboard loads', () async {
      final bnxJwt = _makeJwt(
        email: 'restart@bnxmail.com',
        expiresIn: const Duration(hours: 3),
        tag: 'bnx_r',
      );
      final expiredCliksJwt = _makeJwt(
        email: 'restart@bnxmail.com',
        expiresIn: const Duration(minutes: -10),
        tag: 'exp_r',
      );
      final freshCliksJwt = _makeJwt(
        email: 'restart@bnxmail.com',
        expiresIn: const Duration(hours: 2),
        tag: 'fresh_r',
      );

      await TokenService.saveUserInfo(email: 'restart@bnxmail.com');
      await TokenService.saveBnxToken(bnxJwt, email: 'restart@bnxmail.com');
      await TokenService.saveCliksSession(
        accessToken: expiredCliksJwt,
        refreshToken: 'refresh_restart_1',
        email: 'restart@bnxmail.com',
      );

      // Simulate cold app restart (clear in-memory caches while keeping secure storage)
      TokenService.simulateAppRestartForTest();

      final calls = <String>[];
      final client = MockClient((req) async {
        calls.add(req.url.path);
        if (req.url.path.endsWith('/auth/refresh')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'accessToken': freshCliksJwt,
                'refreshToken': 'refresh_restart_2',
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/auth/me')) {
          expect(req.headers['Authorization'], 'Bearer $freshCliksJwt');
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 9,
                'name': 'Restart User',
                'email': 'restart@bnxmail.com',
                'role': 'ORG_ADMIN',
                'is_primary': true,
              },
            }),
            200,
          );
        }
        return http.Response('Unexpected', 400);
      });

      final cliksAuth = CliksAuthService(client: client);
      final restored = await cliksAuth.restoreOrEstablishSession(
        accountEmail: 'restart@bnxmail.com',
      );

      expect(restored, isTrue);
      expect(calls, ['/api/v1/auth/refresh', '/api/v1/auth/me']);
      expect(await TokenService.getCliksAccessToken('restart@bnxmail.com'), freshCliksJwt);
      expect(await TokenService.getCliksRefreshToken('restart@bnxmail.com'), 'refresh_restart_2');
    });

    test('Test 7: Logout calls POST /auth/logout with refreshToken and clears Cliks tokens even if offline', () async {
      final cliksJwt = _makeJwt(
        email: 'logout@bnxmail.com',
        expiresIn: const Duration(hours: 1),
        tag: 'lo1',
      );
      await TokenService.saveUserInfo(email: 'logout@bnxmail.com');
      await TokenService.saveCliksSession(
        accessToken: cliksJwt,
        refreshToken: 'refresh_logout_1',
        email: 'logout@bnxmail.com',
      );

      String? capturedLogoutRefresh;
      final onlineClient = MockClient((req) async {
        if (req.url.path.endsWith('/auth/logout')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          capturedLogoutRefresh = body['refreshToken']?.toString();
          return http.Response(jsonEncode({'success': true}), 200);
        }
        return http.Response('Not found', 404);
      });

      final cliksAuth = CliksAuthService(client: onlineClient);
      await cliksAuth.logout(accountEmail: 'logout@bnxmail.com');
      expect(capturedLogoutRefresh, 'refresh_logout_1');
      expect(await TokenService.getCliksAccessToken('logout@bnxmail.com'), isNull);
      expect(await TokenService.getCliksRefreshToken('logout@bnxmail.com'), isNull);

      // Now test offline logout still clears local Cliks session cleanly
      await TokenService.saveCliksSession(
        accessToken: cliksJwt,
        refreshToken: 'refresh_logout_2',
        email: 'logout@bnxmail.com',
      );
      final offlineClient = MockClient((_) async => throw const SocketException('Offline'));
      final offlineAuth = CliksAuthService(client: offlineClient);
      await offlineAuth.logout(accountEmail: 'logout@bnxmail.com');
      expect(await TokenService.getCliksAccessToken('logout@bnxmail.com'), isNull);
      expect(await TokenService.getCliksRefreshToken('logout@bnxmail.com'), isNull);
    });

    test('Test 8 & 9: Token separation, zero secret leakage in logs, and multi-account switching', () async {
      final bnxA = _makeJwt(email: 'a@bnxmail.com', expiresIn: const Duration(hours: 2), tag: 'bnxA');
      final cliksA = _makeJwt(email: 'a@bnxmail.com', expiresIn: const Duration(hours: 1), tag: 'cliksA');
      final bnxB = _makeJwt(email: 'b@bnxmail.com', expiresIn: const Duration(hours: 2), tag: 'bnxB');
      final cliksB = _makeJwt(email: 'b@bnxmail.com', expiresIn: const Duration(hours: 1), tag: 'cliksB');

      await TokenService.saveBnxToken(bnxA, email: 'a@bnxmail.com');
      await TokenService.saveAccountToRegistry({'email': 'a@bnxmail.com', 'name': 'User A'});
      await TokenService.saveCliksSession(
        accessToken: cliksA,
        refreshToken: 'ref_secret_A',
        email: 'a@bnxmail.com',
      );

      await TokenService.saveBnxToken(bnxB, email: 'b@bnxmail.com');
      await TokenService.saveAccountToRegistry({'email': 'b@bnxmail.com', 'name': 'User B'});
      await TokenService.saveCliksSession(
        accessToken: cliksB,
        refreshToken: 'ref_secret_B',
        email: 'b@bnxmail.com',
      );

      final capturedLogs = <String>[];
      final originalDebugPrint = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null) capturedLogs.add(message);
      };
      addTearDown(() => debugPrint = originalDebugPrint);

      final sentHeaders = <Map<String, String?>>[];
      final client = MockClient((req) async {
        sentHeaders.add({
          'auth': req.headers['Authorization'],
          'branch': req.headers['x-branch-id'],
        });
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final cliksAuth = CliksAuthService(client: client);
      await TokenService.switchActiveAccountSession('a@bnxmail.com');
      expect(await TokenService.getBnxToken(), bnxA);
      await cliksAuth.sendAuthorized(
        method: 'GET',
        endpoint: '/products',
        branchId: 'BR-A1',
      );

      await TokenService.switchActiveAccountSession('b@bnxmail.com');
      await cliksAuth.invalidateCache();
      expect(await TokenService.getBnxToken(), bnxB);
      await cliksAuth.sendAuthorized(
        method: 'GET',
        endpoint: '/products',
        branchId: 'BR-B2',
      );

      expect(sentHeaders[0]['auth'], 'Bearer $cliksA');
      expect(sentHeaders[0]['branch'], 'BR-A1');
      expect(sentHeaders[1]['auth'], 'Bearer $cliksB');
      expect(sentHeaders[1]['branch'], 'BR-B2');

      // Verify zero raw JWTs or refresh tokens appear in logs
      final joinedLogs = capturedLogs.join('\n');
      expect(joinedLogs.contains(bnxA), isFalse);
      expect(joinedLogs.contains(bnxB), isFalse);
      expect(joinedLogs.contains(cliksA), isFalse);
      expect(joinedLogs.contains(cliksB), isFalse);
      expect(joinedLogs.contains('ref_secret_A'), isFalse);
      expect(joinedLogs.contains('ref_secret_B'), isFalse);
    });
  });
}
