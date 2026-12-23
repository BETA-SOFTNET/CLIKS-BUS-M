import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:clicks_business_frontend/core/network/token_service.dart';
import 'package:clicks_business_frontend/data/repositories/storage_repository.dart';
import 'package:clicks_business_frontend/data/account_provider.dart';

http.Client _mockStorageClient() {
  return MockClient((req) async {
    final email = req.url.queryParameters['email'] ?? '';
    if (req.url.path.contains('storage-quota')) {
      if (email == 'ravinew2004@bnxmail.com') {
        return http.Response(
          jsonEncode({'success': true, 'data': {'storageLimit': 5368709120, 'storageUsed': 10276044}}),
          200,
        );
      }
      return http.Response(
        jsonEncode({'success': true, 'data': {'storageLimit': 16106127360, 'storageUsed': 0}}),
        200,
      );
    }
    return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    StorageRepository.resetInFlight();
    await TokenService.saveUserSettings('ravinew2004@bnxmail.com', {
      'storageLimit': 5368709120, // 5 GB
      'storageUsed': 10276044, // 9.80 MB
    });
    await TokenService.saveUserSettings('ramaniteam123@bnxmail.com', {
      'storageLimit': 16106127360, // 15 GB
      'storageUsed': 0, // 0 B
    });
  });

  test('StorageRepository scopes quota per account email without leaking across users', () async {
    await http.runWithClient(() async {
      final raviQuota = await StorageRepository.fetchStorageQuota('ravinew2004@bnxmail.com');
      expect(raviQuota.email, equals('ravinew2004@bnxmail.com'));
      expect(raviQuota.limitFormatted, equals('1 GB'));

      final ramaniQuota = await StorageRepository.fetchStorageQuota('ramaniteam123@bnxmail.com');
      expect(ramaniQuota.email, equals('ramaniteam123@bnxmail.com'));
      expect(ramaniQuota.storageUsed, equals(0));
      expect(ramaniQuota.usedFormatted, equals('0 B'));
      expect(ramaniQuota.limitFormatted, equals('15 GB'));
      expect(ramaniQuota.percentageFormatted, equals('0%'));

      final cachedRavi = StorageRepository.getCachedQuota('ravinew2004@bnxmail.com');
      final cachedRamani = StorageRepository.getCachedQuota('ramaniteam123@bnxmail.com');

      expect(cachedRavi, isNotNull);
      expect(cachedRavi!.email, equals('ravinew2004@bnxmail.com'));
      expect(cachedRavi.limitFormatted, equals('1 GB'));

      expect(cachedRamani, isNotNull);
      expect(cachedRamani!.email, equals('ramaniteam123@bnxmail.com'));
      expect(cachedRamani.usedFormatted, equals('0 B'));
      expect(cachedRamani.limitFormatted, equals('15 GB'));
    }, _mockStorageClient);
  });

  test('storageQuotaProvider reacts dynamically when switching accounts', () async {
    await http.runWithClient(() async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(accountsProvider.notifier).switchAccount('ravinew2004@bnxmail.com');
      var quota = await container.read(storageQuotaProvider.future);
      expect(quota.email, equals('ravinew2004@bnxmail.com'));

      await container.read(accountsProvider.notifier).switchAccount('ramaniteam123@bnxmail.com');
      quota = await container.read(storageQuotaProvider.future);
      expect(quota.email, equals('ramaniteam123@bnxmail.com'));
      expect(quota.usedFormatted, equals('0 B'));
      expect(quota.limitFormatted, equals('15 GB'));
    }, _mockStorageClient);
  });
}
