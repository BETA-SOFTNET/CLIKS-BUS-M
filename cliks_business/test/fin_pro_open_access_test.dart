import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:clicks_business_frontend/core/navigation/navigation_provider.dart';
import 'package:clicks_business_frontend/features/billing/audit_center/providers/ca_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/audit_center/repositories/ca_repository.dart';
import 'package:clicks_business_frontend/features/billing/audit_center/services/ca_api_service.dart';
import 'package:clicks_business_frontend/features/billing/widgets/verify_icai_dialog.dart';
import 'package:clicks_business_frontend/features/settings/widgets/fin_pro_settings_tab.dart';
import 'package:clicks_business_frontend/features/subscription/models/route_access.dart';

CaRepository _unverifiedCaRepo() {
  return CaRepository(
    apiService: CaApiService(
      baseUrl: 'https://api.cliksbusiness.com/api/v1',
      tokenResolver: (_) async => 'test-token',
      client: MockClient((req) async {
        if (req.url.path.endsWith('/ca/icai-verification')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'is_verified': false,
                'is_subscribed': false,
                'status': 'UNVERIFIED',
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

void main() {
  group('FIN-PRO Open Access & No Hardcoded Email', () {
    testWidgets(
      'FinProSettingsTab is unlocked for unverified users with Launch FIN-PRO Dashboard',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              caStateProvider.overrideWith(
                (ref) => CaStateNotifier(_unverifiedCaRepo(), accountKey: 'user@example.com'),
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(body: FinProSettingsTab()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('FIN-PRO Dashboard & Subscription Locked'), findsNothing);
        expect(find.text('Chartered Accountant (ICAI) Credential Gate'), findsNothing);
        expect(find.text('Open FIN-PRO Dashboard'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Launch FIN-PRO Dashboard'),
          200,
          scrollable: find.byType(Scrollable),
        );
        expect(find.text('Launch FIN-PRO Dashboard'), findsOneWidget);
      },
    );

    testWidgets(
      'VerifyIcaiDialog has no hardcoded ravinew2004@bnxmail.com in Professional Email',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: Scaffold(body: VerifyIcaiDialog()),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        expect(find.textContaining('ravinew2004@bnxmail.com'), findsNothing);
        expect(
          find.textContaining('Professional Email', findRichText: true),
          findsOneWidget,
        );
      },
    );

    test('AppRoute.auditHub has no subscription tier restriction', () {
      expect(minimumTierForRoute(AppRoute.auditHub), isNull);
    });
  });
}
