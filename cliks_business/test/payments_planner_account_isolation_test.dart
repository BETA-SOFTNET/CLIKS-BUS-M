import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:clicks_business_frontend/core/network/api_client.dart';
import 'package:clicks_business_frontend/core/network/token_service.dart';
import 'package:clicks_business_frontend/data/repositories/payments_repository.dart';

http.Client _mockIsolationClient() {
  return MockClient((req) async {
    final auth = req.headers['authorization'] ?? req.headers['Authorization'] ?? '';
    final activeEmail = await TokenService.getUserEmail();
    if (req.url.path.contains('planned-payments') || req.url.path.contains('planner')) {
      if (auth.contains('eyJ') && activeEmail == 'ravinew2004@bnxmail.com') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'id': 'pp-1',
                'title': 'Vendor Payout',
                'amount': 5000,
                'due_date': '2026-12-30',
                'status': 'pending',
                'type': 'payable',
              }
            ],
          }),
          200,
        );
      }
      return http.Response(jsonEncode({'success': true, 'data': []}), 200);
    }
    const validCliksJwt =
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpZCI6NzMsInVzZXJuYW1lIjoicmF2aW5ldzIwMDQiLCJlbWFpbCI6InJhdmluZXcyMDA0QGJueG1haWwuY29tIiwicm9sZSI6ImJ1c2luZXNzIiwiYWNjb3VudF90eXBlIjoiYnVzaW5lc3MiLCJhY2NvdW50VHlwZSI6IkJVU0lORVNTIiwiYnVzaW5lc3MiOnRydWUsImlhdCI6MTc5NTYwMjQyNywiZXhwIjoxNzk4MTk0NDI3fQ.-MQoI2i7SUsXPlt5BUJnZ6YNuX0KY6vpZCMyiNacBXM';
    return http.Response(
      jsonEncode({
        'success': true,
        'token': validCliksJwt,
        'accessToken': validCliksJwt,
        'data': {'token': validCliksJwt, 'accessToken': validCliksJwt},
      }),
      200,
    );
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Multi-Account Payments Isolation - dynamic fetching without hardcoded leaks', () async {
    await http.runWithClient(() async {
      const raviEmail = 'ravinew2004@bnxmail.com';
      const raviBnxToken =
          'eyJhbGciOiJIUzI1NiJ9.eyJhcHBfbmFtZSI6IkJOWCBNYWlsIiwic3ViIjoicmF2aW5ldzIwMDRAYm54bWFpbC5jb20iLCJpYXQiOjE3OTMwODM2MTEsImV4cCI6MTc5NTY3NTYxMX0.neyvYkB7aY5zXgI-ehOp36vlaAeuI5BPR0Ho_X1OlV4';
      const raviCliksToken =
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpZCI6NzMsInVzZXJuYW1lIjoicmF2aW5ldzIwMDQiLCJlbWFpbCI6InJhdmluZXcyMDA0QGJueG1haWwuY29tIiwicm9sZSI6ImJ1c2luZXNzIiwiYWNjb3VudF90eXBlIjoiYnVzaW5lc3MiLCJhY2NvdW50VHlwZSI6IkJVU0lORVNTIiwiYnVzaW5lc3MiOnRydWUsImlhdCI6MTc5NTYwMjQyNywiZXhwIjoxNzk4MTk0NDI3fQ.-MQoI2i7SUsXPlt5BUJnZ6YNuX0KY6vpZCMyiNacBXM';

      await TokenService.saveAccountToRegistry({
        'email': raviEmail,
        'name': 'Ravi K',
        'accessToken': raviBnxToken,
        'refreshToken': '',
      });
      await TokenService.saveCliksAccessToken(raviCliksToken, raviEmail);

      const ramaniEmail = 'ramaniteam123@bnxmail.com';
      await TokenService.saveAccountToRegistry({
        'email': ramaniEmail,
        'name': 'Ramani Team',
        'accessToken': '',
        'refreshToken': '',
      });

      // STEP A: Fetch for ravinew2004
      await TokenService.switchActiveAccountSession(raviEmail);
      ApiClient.clearCliksToken();

      final raviPayments = await PaymentsRepository.getPlannedPayments(email: raviEmail);
      expect(raviPayments, isNotEmpty);
      expect(raviPayments.length, greaterThanOrEqualTo(1));

      // STEP B: Switch to ramaniteam123
      await TokenService.switchActiveAccountSession(ramaniEmail);
      ApiClient.clearCliksToken();

      final ramaniPayments = await PaymentsRepository.getPlannedPayments(email: ramaniEmail);
      expect(ramaniPayments.length, equals(0));

      final targetCliksToken = await TokenService.getCliksAccessToken(ramaniEmail);
      expect(targetCliksToken, isNull);

      // STEP C: Switch back to ravinew2004
      await TokenService.switchActiveAccountSession(raviEmail);
      ApiClient.clearCliksToken();

      final raviReloaded = await PaymentsRepository.getPlannedPayments(email: raviEmail);
      expect(raviReloaded, isNotEmpty);
      expect(raviReloaded.length, greaterThanOrEqualTo(1));
    }, _mockIsolationClient);
  });
}
