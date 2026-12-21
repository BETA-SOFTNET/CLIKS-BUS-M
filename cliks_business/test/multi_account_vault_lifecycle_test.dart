import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:clicks_business_frontend/core/network/account_vault.dart';
import 'package:clicks_business_frontend/core/network/cliks_auth_service.dart';
import 'package:clicks_business_frontend/core/network/token_service.dart';
import 'package:clicks_business_frontend/features/auth/notifiers/auth_notifier.dart';

class _InMemorySecureStorage extends FlutterSecureStorage {
  final Map<String, String> _store = {};

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      _store.remove(key);
    } else {
      _store[key] = value;
    }
  }

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    return _store[key];
  }

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _store.remove(key);
  }

  @override
  Future<Map<String, String>> readAll({
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    return Map<String, String>.from(_store);
  }

  @override
  Future<void> deleteAll({
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _store.clear();
  }
}

String _makeJwt({
  required String email,
  required int expOffsetSeconds,
}) {
  final header = base64Url.encode(utf8.encode(jsonEncode({'alg': 'HS256', 'typ': 'JWT'})));
  final exp = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000 + expOffsetSeconds;
  final payload = base64Url.encode(utf8.encode(jsonEncode({
    'email': email,
    'exp': exp,
  })));
  return '$header.$payload.sig';
}

void main() {
  late _InMemorySecureStorage secureStorage;

  setUp(() async {
    secureStorage = _InMemorySecureStorage();
    TokenService.setSecureStorageForTest(secureStorage);
    MultiAccountVault.setSecureStorageForTest(secureStorage);
    await TokenService.resetForTest();
    await MultiAccountVault.resetForTest();
  });

  test('1. 5 concurrent 401s -> exactly 1 POST /auth/refresh -> all 5 succeed', () async {
    const email = 'alice@bnxmail.com';
    final oldJwt = _makeJwt(email: email, expOffsetSeconds: 3600);
    final newJwt = _makeJwt(email: email, expOffsetSeconds: 7200);

    await TokenService.saveUserInfo(email: email, name: 'Alice');
    await TokenService.saveCliksSession(
      accessToken: oldJwt,
      refreshToken: 'refresh-old-1',
      email: email,
    );

    int refreshCalls = 0;
    final mockClient = MockClient((req) async {
      if (req.url.path.endsWith('/auth/refresh')) {
        refreshCalls++;
        await Future.delayed(const Duration(milliseconds: 30));
        return http.Response(
          jsonEncode({
            'accessToken': newJwt,
            'refreshToken': 'refresh-new-2',
          }),
          200,
        );
      }

      final authHeader = req.headers['Authorization'] ?? '';
      if (authHeader == 'Bearer $oldJwt') {
        return http.Response(jsonEncode({'message': 'Expired'}), 401);
      }
      if (authHeader == 'Bearer $newJwt') {
        return http.Response(jsonEncode({'ok': true}), 200);
      }
      return http.Response('Unauthorized', 401);
    });

    final authService = CliksAuthService(client: mockClient);

    final responses = await Future.wait([
      authService.sendAuthorized(method: 'GET', endpoint: '/products', accountEmail: email),
      authService.sendAuthorized(method: 'GET', endpoint: '/orders', accountEmail: email),
      authService.sendAuthorized(method: 'GET', endpoint: '/customers', accountEmail: email),
      authService.sendAuthorized(method: 'GET', endpoint: '/invoices', accountEmail: email),
      authService.sendAuthorized(method: 'GET', endpoint: '/reports', accountEmail: email),
    ]);

    expect(refreshCalls, 1);
    for (final r in responses) {
      expect(r.statusCode, 200);
    }
  });

  test('2. Refresh 503 / timeout -> user stays signed in (degradedOffline, tokens preserved)', () async {
    const email = 'bob@bnxmail.com';
    final expiredJwt = _makeJwt(email: email, expOffsetSeconds: -600);

    await TokenService.saveUserInfo(email: email, name: 'Bob');
    await TokenService.saveCliksSession(
      accessToken: expiredJwt,
      refreshToken: 'refresh-bob-1',
      email: email,
    );
    await MultiAccountVault.saveAccount(
      VaultAccountRecord(
        key: AccountKey.fromEmail(email),
        accessToken: expiredJwt,
        refreshToken: 'refresh-bob-1',
        deviceId: 'dev-1',
        summary: const AccountSummary(email: email, name: 'Bob'),
      ),
      setAsActive: true,
    );

    final mockClient = MockClient((req) async {
      if (req.url.path.endsWith('/auth/refresh')) {
        return http.Response(jsonEncode({'message': 'Service Unavailable'}), 503);
      }
      return http.Response('Server Error', 503);
    });

    final authService = CliksAuthService(client: mockClient);
    final notifier = AuthNotifier(cliksAuth: authService, checkInitialOnCreate: false);
    final outcome = await authService.restoreOrEstablishSessionDetailed(accountEmail: email);

    expect(outcome.status, SessionRestoreStatus.degradedOffline);
    expect(outcome.canEnterApp, isTrue);

    // Refresh token must still be preserved in storage
    final preservedRefresh = await TokenService.getCliksRefreshToken(email);
    expect(preservedRefresh, 'refresh-bob-1');

    // Also verify AuthNotifier stays logged in under degradedOffline
    await notifier.syncFromVault();
    expect(notifier.state.isLoggedIn, isTrue);
    notifier.dispose();
  });

  test('3. Add Account B -> switch to A -> switch to B -> zero data bleed', () async {
    const emailA = 'acc_a@bnxmail.com';
    const emailB = 'acc_b@bnxmail.com';
    final jwtA = _makeJwt(email: emailA, expOffsetSeconds: 3600);
    final jwtB = _makeJwt(email: emailB, expOffsetSeconds: 3600);

    await MultiAccountVault.saveAccount(
      VaultAccountRecord(
        key: AccountKey.fromEmail(emailA),
        accessToken: jwtA,
        refreshToken: 'ref-a',
        deviceId: 'dev-1',
        summary: const AccountSummary(email: emailA, name: 'Account A'),
      ),
      setAsActive: true,
    );
    await TokenService.saveCliksSession(accessToken: jwtA, refreshToken: 'ref-a', email: emailA);

    // Add Account B
    await MultiAccountVault.saveAccount(
      VaultAccountRecord(
        key: AccountKey.fromEmail(emailB),
        accessToken: jwtB,
        refreshToken: 'ref-b',
        deviceId: 'dev-1',
        summary: const AccountSummary(email: emailB, name: 'Account B'),
      ),
      setAsActive: true,
    );
    await TokenService.saveCliksSession(accessToken: jwtB, refreshToken: 'ref-b', email: emailB);

    // Switch to A
    await MultiAccountVault.setActiveAccountKey(AccountKey.fromEmail(emailA));
    await TokenService.switchActiveAccountSession(emailA);
    expect((await MultiAccountVault.getActiveAccountKey())?.email, emailA);
    expect(await TokenService.getCliksAccessToken(emailA), jwtA);
    expect(await TokenService.getCliksAccessToken(emailB), jwtB);

    // Switch back to B
    await MultiAccountVault.setActiveAccountKey(AccountKey.fromEmail(emailB));
    await TokenService.switchActiveAccountSession(emailB);
    expect((await MultiAccountVault.getActiveAccountKey())?.email, emailB);
    expect(await TokenService.getCliksAccessToken(), jwtB);
    expect(await TokenService.getCliksAccessToken(emailA), jwtA);
  });

  test('4. Sign out of Account B -> Account A remains signed in', () async {
    const emailA = 'acc_a@bnxmail.com';
    const emailB = 'acc_b@bnxmail.com';
    final jwtA = _makeJwt(email: emailA, expOffsetSeconds: 3600);
    final jwtB = _makeJwt(email: emailB, expOffsetSeconds: 3600);

    await MultiAccountVault.saveAccount(
      VaultAccountRecord(
        key: AccountKey.fromEmail(emailA),
        accessToken: jwtA,
        refreshToken: 'ref-a',
        deviceId: 'dev-1',
        summary: const AccountSummary(email: emailA, name: 'Account A'),
      ),
      setAsActive: true,
    );
    await MultiAccountVault.saveAccount(
      VaultAccountRecord(
        key: AccountKey.fromEmail(emailB),
        accessToken: jwtB,
        refreshToken: 'ref-b',
        deviceId: 'dev-1',
        summary: const AccountSummary(email: emailB, name: 'Account B'),
      ),
      setAsActive: true,
    );

    // Remove Account B only
    await MultiAccountVault.removeAccount(AccountKey.fromEmail(emailB));

    final remaining = await MultiAccountVault.getAllAccounts();
    expect(remaining.length, 1);
    expect(remaining.first.key.email, emailA);
    expect((await MultiAccountVault.getActiveAccountKey())?.email, emailA);
    expect(remaining.first.accessToken, jwtA);
  });

  test('5. Sign out of All Accounts -> vault empty, AuthState unauthenticated', () async {
    const emailA = 'acc_a@bnxmail.com';
    const emailB = 'acc_b@bnxmail.com';

    await MultiAccountVault.saveAccount(
      VaultAccountRecord(
        key: AccountKey.fromEmail(emailA),
        accessToken: _makeJwt(email: emailA, expOffsetSeconds: 3600),
        refreshToken: 'ref-a',
        deviceId: 'dev-1',
        summary: const AccountSummary(email: emailA, name: 'Account A'),
      ),
      setAsActive: true,
    );
    await MultiAccountVault.saveAccount(
      VaultAccountRecord(
        key: AccountKey.fromEmail(emailB),
        accessToken: _makeJwt(email: emailB, expOffsetSeconds: 3600),
        refreshToken: 'ref-b',
        deviceId: 'dev-1',
        summary: const AccountSummary(email: emailB, name: 'Account B'),
      ),
      setAsActive: true,
    );

    final mockClient = MockClient((req) async => http.Response('{}', 200));
    final authService = CliksAuthService(client: mockClient);
    final notifier = AuthNotifier(cliksAuth: authService, checkInitialOnCreate: false);

    await notifier.logout();

    expect(await MultiAccountVault.getAllAccounts(), isEmpty);
    expect(await MultiAccountVault.getActiveAccountKey(), isNull);
    expect(notifier.state.phase, AuthPhase.unauthenticated);
    expect(notifier.state.isLoggedIn, isFalse);
    expect(notifier.state.savedAccounts, isEmpty);
    notifier.dispose();
  });
}
