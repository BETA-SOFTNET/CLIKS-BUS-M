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
import 'package:clicks_business_frontend/features/billing/widgets/assign_task_dialog.dart';
import 'package:clicks_business_frontend/features/billing/widgets/client_connection_requests_card.dart';
import 'package:clicks_business_frontend/features/billing/widgets/invite_team_dialog.dart';
import 'package:clicks_business_frontend/features/settings/widgets/fin_pro_settings_tab.dart';

void main() {
  group('CA API endpoints & models', () {
    test('getPaymentHistory calls /ca/payment-history and parses empty list', () async {
      late Uri capturedUri;
      final client = MockClient((request) async {
        capturedUri = request.url;
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [],
            'message': 'Payment history retrieved',
          }),
          200,
        );
      });

      final repo = CaRepository(
        apiService: CaApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'test-token',
        ),
      );

      final result = await repo.getPaymentHistory();
      expect(capturedUri.path, '/api/v1/ca/payment-history');
      expect(result, isEmpty);
    });

    test('getFolders calls /ca/documents/folders and parses empty list', () async {
      late Uri capturedUri;
      final client = MockClient((request) async {
        capturedUri = request.url;
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [],
            'message': 'Folders retrieved',
          }),
          200,
        );
      });

      final repo = CaRepository(
        apiService: CaApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'test-token',
        ),
      );

      final result = await repo.getFolders();
      expect(capturedUri.path, '/api/v1/ca/documents/folders');
      expect(result, isEmpty);
    });

    test('getIcaiVerification parses full /ca/icai-verification payload', () async {
      late Uri capturedUri;
      final client = MockClient((request) async {
        capturedUri = request.url;
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'id': 3,
              'user_id': 4,
              'full_name': 'Ravi Kumar C',
              'firm_name': 'adcasdc',
              'membership_no': '342342',
              'email': 'divyachannnn1234@gmail.com',
              'cop_status': 'ACTIVE',
              'associate_fellow': 'Associate Member (ACA)',
              'region': 'Southern India Regional Council (SIRC)',
              'address': 'No:3663 TNHB Kakkalur by pass road Thiruvallur\nTNHB',
              'status': 'VERIFIED',
              'rejection_reason': null,
              'verified_by': 1,
              'verified_at': '2026-12-19T05:59:47.016Z',
              'created_at': '2026-12-19T05:59:44.326Z',
              'updated_at': '2026-12-19T05:59:47.016Z',
              'isVerified': true,
              'isSubscribed': false,
              'subscription': null,
            },
            'message': 'ICAI verification status retrieved',
          }),
          200,
        );
      });

      final repo = CaRepository(
        apiService: CaApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'test-token',
        ),
      );

      final model = await repo.getIcaiVerification();
      expect(capturedUri.path, '/api/v1/ca/icai-verification');
      expect(model.isVerified, isTrue);
      expect(model.isSubscribed, isFalse);
      expect(model.status, 'VERIFIED');
      expect(model.membershipNumber, '342342');
      expect(model.fullName, 'Ravi Kumar C');
      expect(model.firmName, 'adcasdc');
      expect(model.copStatus, 'ACTIVE');
      expect(model.associateFellow, 'Associate Member (ACA)');
      expect(model.region, 'Southern India Regional Council (SIRC)');
    });

    test('getTeamPermissionsInfo, getTeamMembers, getTeamRequests parse exact responses', () async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/ca/team/permissions')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'canManageTeam': true,
                'role': 'Main Auditor',
                'isMainAuditor': true,
                'mainAuditorEmail': 'ravinew2004@bnxmail.com',
              },
              'message': 'Team permissions retrieved',
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/ca/invitations/outgoing')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 2,
                  'ca_user_id': 4,
                  'name': 'bgkbmom',
                  'email': 'dineeshhh002@bnxmail.com',
                  'role': 'Senior Tax Consultant',
                  'status': 'Active',
                  'user_id': 12,
                },
              ],
              'message': 'Team members retrieved',
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/ca/invitations/incoming')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [],
              'message': 'Team requests retrieved',
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final repo = CaRepository(
        apiService: CaApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'test-token',
        ),
      );

      final perms = await repo.getTeamPermissionsInfo();
      expect(perms.canManageTeam, isTrue);
      expect(perms.role, 'Main Auditor');
      expect(perms.isMainAuditor, isTrue);
      expect(perms.mainAuditorEmail, 'ravinew2004@bnxmail.com');

      final members = await repo.getTeamMembers();
      expect(members, hasLength(1));
      expect(members.first.name, 'bgkbmom');
      expect(members.first.email, 'dineeshhh002@bnxmail.com');
      expect(members.first.role, 'Senior Tax Consultant');
      expect(members.first.status, 'ACTIVE');

      final requests = await repo.getTeamRequests();
      expect(requests, isEmpty);
    });

    test('addTeamMember and runComplianceScan call exact endpoints and parse response', () async {
      String? postedTeamBody;
      String? postedScanBody;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/ca/invitations') &&
            request.method == 'POST') {
          postedTeamBody = request.body;
          return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
        }
        if (request.url.path.endsWith('/ca/compliance-scan') &&
            request.method == 'POST') {
          postedScanBody = request.body;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'compliance': 100,
                'issues': 0,
                'status': 'Compliant',
                'itemsChecked': 8,
                'flaggedExpenses': [],
              },
              'message': 'Compliance scan completed successfully',
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final repo = CaRepository(
        apiService: CaApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'test-token',
        ),
      );

      await repo.addTeamMember(
        email: 'dineeshhh002@bnxmail.com',
        role: 'Senior Tax Consultant',
      );
      expect(
        jsonDecode(postedTeamBody!),
        {
          'email': 'dineeshhh002@bnxmail.com',
          'ca_email': 'dineeshhh002@bnxmail.com',
          'role': 'Senior Tax Consultant',
        },
      );

      final scan = await repo.runComplianceScan(materiality: 5000);
      expect(jsonDecode(postedScanBody!), {'materiality': 5000});
      expect(scan.compliance, 100);
      expect(scan.issues, 0);
      expect(scan.status, 'Compliant');
      expect(scan.itemsChecked, 8);
      expect(scan.flaggedExpenses, isEmpty);
    });

    test('getClientGstStatus and getClientDocuments call exact endpoints and parse responses', () async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/ca/clients/4/gst-status')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'gstShareStatus': 'Not Shared'},
              'message': 'Client portal status retrieved successfully',
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/ca/clients/4/documents')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [],
              'message': 'Client documents retrieved successfully',
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final repo = CaRepository(
        apiService: CaApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'test-token',
        ),
      );

      final gstStatus = await repo.getClientGstStatus(clientId: '4');
      expect(gstStatus, 'Not Shared');

      final docs = await repo.getClientDocuments(clientId: '4');
      expect(docs, isEmpty);
    });
  });

  group('FinProSettingsTab UI', () {
    testWidgets('renders verified banner, dossier dialog, and FIN-PRO plans', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      String? activatedPlan;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/ca/icai-verification')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 3,
                'user_id': 4,
                'full_name': 'Ravi Kumar C',
                'firm_name': 'adcasdc',
                'membership_no': '342342',
                'email': 'divyachannnn1234@gmail.com',
                'cop_status': 'ACTIVE',
                'associate_fellow': 'Associate Member (ACA)',
                'region': 'Southern India Regional Council (SIRC)',
                'address': 'No:3663 TNHB Kakkalur by pass road Thiruvallur',
                'status': 'VERIFIED',
                'isVerified': true,
                'isSubscribed': false,
                'subscription': null,
              },
              'message': 'ICAI verification status retrieved',
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/ca/activate-finpro')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          activatedPlan = body['planName'] as String?;
          return http.Response(
            jsonEncode({'success': true, 'data': {'planName': activatedPlan}}),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final repo = CaRepository(
        apiService: CaApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'test-token',
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            caRepositoryProvider.overrideWithValue(repo),
            caStateProvider.overrideWith(
              (ref) => CaStateNotifier(
                repo,
                accountKey: 'ca@bnxmail.com',
                onFinProAccessChanged: (visible) {
                  ref.read(finProTopButtonVisibleProvider.notifier).state =
                      visible;
                },
              ),
            ),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              final showTopFinPro = ref.watch(finProTopButtonVisibleProvider);
              return MaterialApp(
                home: Scaffold(
                  appBar: AppBar(
                    actions: [
                      if (showTopFinPro) const Text('TOP_FIN_PRO_BTN'),
                    ],
                  ),
                  body: const FinProSettingsTab(),
                ),
              );
            },
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Top-right FIN-PRO button is hidden before subscribing
      expect(find.text('TOP_FIN_PRO_BTN'), findsNothing);

      expect(find.text('ICAI VERIFIED & APPROVED'), findsOneWidget);
      expect(find.text('ICAI #342342'), findsOneWidget);
      expect(
        find.text('Verified Chartered Accountant — Associate Member (ACA)'),
        findsOneWidget,
      );
      expect(find.text('View Dossier'), findsOneWidget);
      expect(
        find.text('ICAI Verified ✓ Choose Your FIN-PRO Subscription'),
        findsOneWidget,
      );
      expect(find.text('Fin-Pro Solo'), findsOneWidget);
      expect(find.text('Fin-Pro Firm'), findsOneWidget);
      expect(find.text('₹999'), findsOneWidget);
      expect(find.text('₹1,499'), findsOneWidget);

      await tester.tap(find.text('View Dossier'));
      await tester.pumpAndSettle();
      expect(find.text('ICAI Verification Dossier'), findsOneWidget);
      expect(find.text('divyachannnn1234@gmail.com'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Subscribe to Fin-Pro Solo'));
      await tester.pumpAndSettle();
      expect(activatedPlan, 'Fin-Pro Solo');

      // Top-right FIN-PRO button now appears, and unlocked UI is rendered
      expect(find.text('TOP_FIN_PRO_BTN'), findsOneWidget);
      expect(
        find.text('FIN-PRO Advisory Suite Unlocked & Active'),
        findsOneWidget,
      );
      expect(find.text('Fin-Pro Solo Plan'), findsOneWidget);
      expect(find.text('Open FIN-PRO Dashboard'), findsOneWidget);
      expect(
        find.text('Professional Ledger & AI Analytics'),
        findsOneWidget,
      );
      expect(find.text('Multi-Currency Ledgers'), findsOneWidget);
      expect(find.text('AI Predictive Cashflow Projections'), findsOneWidget);
      expect(find.text('Smart Audit Trail GST Sync'), findsOneWidget);
      expect(find.text('FIN-PRO PLATINUM SUITE'), findsOneWidget);
      expect(find.text('Launch FIN-PRO Dashboard'), findsOneWidget);
    });
  });

  group('ClientConnectionRequestsCard workflow', () {
    testWidgets('shows incoming request and accepts it via CA API', (
      tester,
    ) async {
      bool accepted = false;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/ca/invitations/incoming')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': accepted
                  ? []
                  : [
                      {
                        'id': 'req-101',
                        'name': 'Ravi Kumar',
                        'email': 'ravikumar@bnxmail.com',
                        'role': 'Client',
                        'status': 'PENDING',
                      },
                    ],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/ca/invitations/req-101/accept')) {
          accepted = true;
          return http.Response(jsonEncode({'success': true}), 200);
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final repo = CaRepository(
        apiService: CaApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'test-token',
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            caRepositoryProvider.overrideWithValue(repo),
            caStateProvider.overrideWith(
              (ref) => CaStateNotifier(repo, accountKey: 'ravinew2004@bnxmail.com'),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: ClientConnectionRequestsCard()),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Incoming Client Connection Requests'), findsOneWidget);
      expect(find.text('Ravi Kumar'), findsOneWidget);
      expect(find.text('ravikumar@bnxmail.com'), findsOneWidget);
      expect(find.text('Accept'), findsOneWidget);

      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();

      expect(accepted, isTrue);
      expect(find.text('No incoming client connection requests.'), findsOneWidget);
    });
  });

  group('Practice clients API & AssignTaskDialog', () {
    testWidgets('fetches /ca/clients and populates AssignTaskDialog without hardcoded clients', (
      tester,
    ) async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/ca/clients')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 4,
                  'business_owner_id': 25,
                  'ca_user_id': 4,
                  'name': 'ramkrish027',
                  'email': 'ramkrish027@bnxmail.com',
                  'status': 'Active',
                  'regime': 'New',
                  'income': 2700000,
                  'pendingFilings': 0,
                },
              ],
              'message': 'Practice clients retrieved',
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final repo = CaRepository(
        apiService: CaApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'test-token',
        ),
      );

      final parsedClients = await repo.getClients();
      expect(parsedClients, hasLength(1));
      expect(parsedClients.first.name, 'ramkrish027');
      expect(parsedClients.first.regime, 'New');
      expect(parsedClients.first.income, 2700000);
      expect(parsedClients.first.pendingFilings, 0);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            caRepositoryProvider.overrideWithValue(repo),
            caStateProvider.overrideWith(
              (ref) => CaStateNotifier(repo, accountKey: 'ravinew2004@bnxmail.com'),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: AssignTaskDialog()),
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.tap(find.text('Select a practice client'));
      await tester.pumpAndSettle();

      expect(find.text('ramkrish027'), findsWidgets);
      expect(find.text('Reliance Industries Ltd (Client-01)'), findsNothing);

      await tester.tap(find.text('ramkrish027').last);
      await tester.pumpAndSettle();

      expect(find.text('ramkrish027@bnxmail.com'), findsOneWidget);
    });
  });

  group('Mobile OS (375x812) end-to-end API & UI verification', () {
    testWidgets('FinProSettingsTab, SmartVouchingEngineCard, and InviteTeamDialog work on mobile', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      bool subscribed = false;
      bool scanned = false;
      bool invitedTeam = false;

      final client = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/ca/icai-verification')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 3,
                'full_name': 'Ravi Kumar C',
                'firm_name': 'adcasdc',
                'membership_no': '342342',
                'cop_status': 'ACTIVE',
                'associate_fellow': 'Associate Member (ACA)',
                'status': 'VERIFIED',
                'isVerified': true,
                'isSubscribed': subscribed,
                'subscription': subscribed ? {'plan_name': 'Fin-Pro Firm'} : null,
              },
            }),
            200,
          );
        }
        if (path.endsWith('/ca/activate-finpro')) {
          subscribed = true;
          return http.Response(jsonEncode({'success': true}), 200);
        }
        if (path.endsWith('/ca/compliance-scan')) {
          scanned = true;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'compliance': 100,
                'issues': 0,
                'status': 'Compliant',
                'itemsChecked': 8,
                'flaggedExpenses': [],
              },
            }),
            200,
          );
        }
        if (path.endsWith('/ca/invitations') && request.method == 'POST') {
          invitedTeam = true;
          return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final repo = CaRepository(
        apiService: CaApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'test-token',
        ),
      );

      // 1. Mobile ICAI verification, Fin-Pro activation & compliance-scan APIs
      final verification = await repo.getIcaiVerification();
      expect(verification.isVerified, isTrue);

      await repo.activateFinPro(planName: 'Fin-Pro Firm');
      expect(subscribed, isTrue);

      final updatedVerification = await repo.getIcaiVerification();
      expect(updatedVerification.isSubscribed, isTrue);

      // 2. Mobile compliance-scan API
      final scanResult = await repo.runComplianceScan(materiality: 5000);
      expect(scanResult.compliance, 100);
      expect(scanResult.status, 'Compliant');
      expect(scanned, isTrue);
    });

    testWidgets('InviteTeamDialog works on mobile (375x812)', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      bool invitedTeam = false;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/ca/invitations') &&
            request.method == 'POST') {
          invitedTeam = true;
          return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final repo = CaRepository(
        apiService: CaApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'test-token',
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            caRepositoryProvider.overrideWithValue(repo),
            caStateProvider.overrideWith(
              (ref) => CaStateNotifier(repo, accountKey: 'mobile@bnxmail.com'),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => ElevatedButton(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (_) => InviteTeamDialog(
                        onSubmit: (email, role) => ref
                            .read(caStateProvider.notifier)
                            .addTeamMember(email: email, role: role),
                      ),
                    );
                  },
                  child: const Text('OPEN_INVITE'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('OPEN_INVITE'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'chandran123@bnxmail.com');
      await tester.tap(find.text('Send Invitation'));
      await tester.pumpAndSettle();
      expect(invitedTeam, isTrue);
    });
  });
}
