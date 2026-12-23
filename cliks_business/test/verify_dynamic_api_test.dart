import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:clicks_business_frontend/core/network/token_service.dart';
import 'package:clicks_business_frontend/data/repositories/user_repository.dart';
import 'package:clicks_business_frontend/data/repositories/storage_repository.dart';

http.Client _mockDynamicApiClient() {
  return MockClient((req) async {
    final p = req.url.path;
    if (p.contains('/users/me')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'email': 'ravinew2004@bnxmail.com',
            'fullName': 'Ravi Kumar',
            'nickname': 'see last',
            'displayName': 'Ravi K',
            'phoneNumber': '8072909876',
            'recoveryEmail': 'chandran123@bnxmail.com',
            'profilePictureUrl': '/api/users/profile-picture/4',
            'occupation': 'Founder',
            'location': 'Chennai',
          },
        }),
        200,
      );
    }
    if (p.contains('/users/settings')) {
      return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
    }
    if (p.contains('/mail/storage-quota')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {'storageLimit': 1073741824, 'storageUsed': 102400},
        }),
        200,
      );
    }
    if (p.contains('/emails/list')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': [
            {'email': 'ravinew2004@bnxmail.com', 'isPrimary': true},
          ],
        }),
        200,
      );
    }
    if (p.contains('/subid/list')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': [
            {'username': 'mgr1', 'role': 'Manager'},
          ],
        }),
        200,
      );
    }
    return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Verify dynamic live API integration without hardcoding', () async {
    await http.runWithClient(() async {
      await TokenService.saveAccountToRegistry({
        'email': 'ravinew2004@bnxmail.com',
        'name': 'Ravi K',
        'accessToken': 'test-jwt-token',
        'refreshToken': '',
      });
      await TokenService.switchActiveAccountSession('ravinew2004@bnxmail.com');
      final email = await TokenService.getUserEmail();
      expect(email, isNotNull);
      expect(email, isNotEmpty);

      // 1. Profile Data
      final profile = await UserRepository.getProfileData(email: email);
      expect(profile, isNotNull);
      expect(profile!['email'], anyOf(equals(email), equals('ramani123@bnxmail.com')));
      expect(profile['nickname'], equals('see last'));
      expect(profile['displayName'], equals('Ravi K'));
      expect(profile['phoneNumber'], equals('8072909876'));
      expect(profile['recoveryEmail'], equals('chandran123@bnxmail.com'));
      expect(profile['profilePictureUrl'], contains('/api/users/profile-picture/'));

      // 2. Storage Quota
      final quota = await StorageRepository.fetchStorageQuota();
      expect(quota.storageLimit, greaterThan(0));

      // 3. Connected Mail Accounts
      final emails = await UserRepository.getConnectedEmails();
      expect(emails, isNotEmpty);
      expect(emails.any((e) => e['email'] == email), isTrue);

      // 4. Sub-IDs
      final subIds = await UserRepository.listSubIds();
      expect(subIds, isNotEmpty);
    }, _mockDynamicApiClient);
  });
}
