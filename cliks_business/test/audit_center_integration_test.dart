import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/features/billing/audit_center/providers/ca_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/audit_center/repositories/ca_repository.dart';
import 'package:clicks_business_frontend/features/billing/audit_center/services/ca_api_service.dart';
import 'package:clicks_business_frontend/features/billing/pages/fintech_page.dart';
import 'package:clicks_business_frontend/features/navigation/widgets/macos_showroom_menu_card.dart';
import 'package:clicks_business_frontend/models/account_model.dart';

final _testCaAccountProvider = StateProvider<AccountModel>(
  (ref) => const AccountModel(
    id: 'ca-a',
    name: 'Audit Biz A',
    email: 'caA@cliks.test',
    avatarColor: Color(0xFF195BAC),
    isActive: true,
  ),
);

Map<String, dynamic> _ok(dynamic data, [String message = 'OK']) => {
      'success': true,
      'message': message,
      'data': data,
    };

void main() {
  group('CaApiService & CaRepository', () {
    test('calls all documented /ca/* endpoints with auth and x-branch-id headers',
        () async {
      final calls = <String>[];
      final capturedHeaders = <Map<String, String>>[];

      final client = MockClient((request) async {
        calls.add('${request.method} ${request.url.path}');
        capturedHeaders.add(Map<String, String>.from(request.headers));
        final path = request.url.path;

        if (path.endsWith('/ca/earnings')) {
          return http.Response(
            jsonEncode(_ok({
              'totalEarnings': 120000,
              'pendingInvoices': 25000,
              'completedAudits': 14,
            })),
            200,
          );
        }
        if (path.endsWith('/ca/owner/gst-credentials')) {
          return http.Response(
            jsonEncode(_ok({
              'gstUsername': 'gst@cliks.test',
              'gstPassword': 'secret',
              'gstShareStatus': 'Shared',
              'portals': {
                'gst': {
                  'username': 'gst@cliks.test',
                  'password': 'secret',
                  'sharedStatus': 'Shared',
                  'isShared': true,
                },
                'incometax': {
                  'username': '',
                  'password': '',
                  'sharedStatus': 'Not Shared',
                  'isShared': false,
                },
              },
            })),
            200,
          );
        }
        if (path.endsWith('/ca/requests')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 25,
                'caUserId': 107,
                'clientName': 'adithya birla',
                'title': 'form 18',
                'description': 'qwertyui',
                'status': 'Under Review',
                'dueDate': '2026-11-20',
                'priority': 'Medium',
                'docType': 'Form 16',
                'attachedFile': 'simulated_upload_form_16_3280.pdf',
              }
            ])),
            200,
          );
        }
        if (path.endsWith('/ca/icai-verification')) {
          return http.Response(
            jsonEncode(_ok({'status': 'VERIFIED', 'membership_number': '123456'})),
            200,
          );
        }
        if (path.endsWith('/ca/tasks')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 'T-1',
                'title': 'File GSTR-3B',
                'due_date': '2026-12-20',
                'priority': 'High',
                'status': 'In Progress',
              }
            ])),
            200,
          );
        }
        if (path.endsWith('/ca/clients')) {
          return http.Response(
            jsonEncode(_ok([
              {'id': '12', 'email': 'partner@ca.test', 'name': 'CA Partner'}
            ])),
            200,
          );
        }
        if (path.endsWith('/ca/team/permissions')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'key': 'gst_read',
                'title': 'Check GST & Tax Records',
                'granted': true,
              }
            ])),
            200,
          );
        }
        if (path.endsWith('/ca/invoices')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 'INV-1',
                'invoice_number': 'CA-2026-01',
                'title': 'GST Audit Fee',
                'amount': 15000,
                'grand_total': 17700,
                'status': 'PENDING',
              }
            ])),
            200,
          );
        }
        return http.Response(jsonEncode(_ok([])), 200);
      });

      final service = CaApiService(
        client: client,
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'ca-jwt-token',
      );
      final repo = CaRepository(apiService: service);
      const email = 'audit@cliks.test';
      const branch = 'BR-3';

      final ver = await repo.getIcaiVerification(accountEmail: email, branchId: branch);
      expect(ver.isVerified, isTrue);
      await repo.submitIcaiVerification(payload: {'membership_number': '123456'}, accountEmail: email, branchId: branch);
      await repo.activateFinPro(planName: 'FIN-PRO FIRM', accountEmail: email, branchId: branch);
      final perms = await repo.getTeamPermissions(accountEmail: email, branchId: branch);
      expect(perms.first.granted, isTrue);
      await repo.getTeamMembers(accountEmail: email, branchId: branch);
      await repo.getTeamRequests(accountEmail: email, branchId: branch);
      await repo.inviteTeamMember(email: 'ca@firm.test', role: 'Accountant', accountEmail: email, branchId: branch);
      await repo.acceptTeamRequest(requestId: 'R-1', accountEmail: email, branchId: branch);
      await repo.rejectTeamRequest(requestId: 'R-2', accountEmail: email, branchId: branch);
      await repo.removeTeamMember(memberId: 'M-1', accountEmail: email, branchId: branch);
      final clients = await repo.getClients(accountEmail: email, branchId: branch);
      expect(clients.first.email, 'partner@ca.test');
      final reqs = await repo.getClientRequests(accountEmail: email, branchId: branch);
      expect(reqs.length, 1);
      expect(reqs.first.clientName, 'adithya birla');
      expect(reqs.first.title, 'form 18');
      expect(reqs.first.docType, 'Form 16');
      await repo.getOutgoingInvitations(accountEmail: email, branchId: branch);
      await repo.getIncomingInvitations(accountEmail: email, branchId: branch);
      final tasks = await repo.getTasks(accountEmail: email, branchId: branch);
      expect(tasks.first.title, 'File GSTR-3B');
      await repo.getAuditSessions(accountEmail: email, branchId: branch);
      await repo.createAuditSession(payload: {'client_id': 12}, accountEmail: email, branchId: branch);
      final invs = await repo.getInvoices(accountEmail: email, branchId: branch);
      expect(invs.first.invoiceNumber, 'CA-2026-01');
      await repo.createInvoice(payload: {'client_id': 5, 'title': 'GST Audit Fee', 'amount': 15000, 'due_date': '2026-12-20'}, accountEmail: email, branchId: branch);
      await repo.payInvoice(invoiceId: 'INV-1', paymentMethod: 'UPI', accountEmail: email, branchId: branch);
      final earn = await repo.getEarnings(accountEmail: email, branchId: branch);
      expect(earn.totalEarnings, 120000.0);
      await repo.getPaymentHistory(accountEmail: email, branchId: branch);
      await repo.getTimesheets(accountEmail: email, branchId: branch);
      await repo.getFolders(accountEmail: email, branchId: branch);
      await repo.getFiles(accountEmail: email, branchId: branch);
      await repo.getClientDocuments(clientId: '12', accountEmail: email, branchId: branch);
      await repo.getTdsHistory(accountEmail: email, branchId: branch);
      await repo.createTdsRecord(payload: {'section': '194J', 'amount': 50000, 'tds_rate': 10, 'tds_amount': 5000, 'net_payable': 45000}, accountEmail: email, branchId: branch);
      await repo.updateTdsRecord(id: '1', payload: {'amount': 60000}, accountEmail: email, branchId: branch);
      await repo.deleteTdsRecord(id: '1', accountEmail: email, branchId: branch);
      await repo.getRule11Logs(accountEmail: email, branchId: branch);
      final unread = await repo.getUnreadChatCount(accountEmail: email, branchId: branch);
      expect(unread, 0);
      final creds = await repo.getOwnerGstCredentials(accountEmail: email, branchId: branch);
      expect(creds.forPortalKey('gst').username, 'gst@cliks.test');
      expect(creds.forPortalKey('gst').isShared, isTrue);
      await repo.saveOwnerGstCredentials(
        payload: {'portal': 'gst', 'username': 'gst@cliks.test', 'password': 'secret'},
        accountEmail: email,
        branchId: branch,
      );
      await repo.getChatMessages(partnerId: '12', accountEmail: email, branchId: branch);
      await repo.sendChatMessage(receiverId: 12, message: 'Hello CA', accountEmail: email, branchId: branch);

      expect(calls.any((c) => c.contains('/ca/chat/unread-count')), isFalse);
      expect(calls.length, 35);
      for (final headers in capturedHeaders) {
        expect(headers['Authorization'], 'Bearer ca-jwt-token');
        expect(headers['Accept'], 'application/json');
        expect(headers['x-branch-id'], 'BR-3');
      }
    });

    test('handles HTTP and network errors cleanly', () async {
      for (final statusCode in [400, 401, 403, 404, 422, 500]) {
        final service = CaApiService(
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({'success': false, 'message': 'Error $statusCode'}),
              statusCode,
            ),
          ),
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'token',
        );
        expect(
          () => service.get('/ca/tasks', accountEmail: 'a@b.com'),
          throwsA(
            isA<CaApiException>().having((e) => e.statusCode, 'statusCode', statusCode),
          ),
        );
      }

      final failingService = CaApiService(
        client: MockClient((_) async => throw const SocketException('No internet')),
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'token',
      );
      expect(
        () => failingService.get('/ca/tasks', accountEmail: 'a@b.com'),
        throwsA(isA<CaApiException>()),
      );
    });
  });

  group('CaStateNotifier account & branch isolation', () {
    test('clears previous account CA data and discards stale responses', () async {
      final accountACompleter = Completer<http.Response>();
      var isAccountB = false;

      final client = MockClient((request) async {
        if (!isAccountB && request.url.path.endsWith('/ca/tasks')) {
          return accountACompleter.future;
        }
        if (isAccountB && request.url.path.endsWith('/ca/tasks')) {
          return http.Response(
            jsonEncode(_ok([
              {'id': 'B-1', 'title': 'Account B Audit Task', 'priority': 'High', 'status': 'Pending'}
            ])),
            200,
          );
        }
        return http.Response(jsonEncode(_ok([])), 200);
      });

      final service = CaApiService(
        client: client,
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'jwt',
      );
      final container = ProviderContainer(
        overrides: [
          activeAccountProvider.overrideWith((ref) => ref.watch(_testCaAccountProvider)),
          caRepositoryProvider.overrideWithValue(CaRepository(apiService: service)),
        ],
      );
      addTearDown(container.dispose);

      final loadA = container.read(caStateProvider.notifier).fetchTasks();
      isAccountB = true;
      container.read(_testCaAccountProvider.notifier).state = const AccountModel(
        id: 'ca-b',
        name: 'Audit Biz B',
        email: 'caB@cliks.test',
        avatarColor: Color(0xFF166534),
        isActive: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      accountACompleter.complete(
        http.Response(
          jsonEncode(_ok([
            {'id': 'A-1', 'title': 'Stale Account A Task', 'priority': 'Low', 'status': 'Done'}
          ])),
          200,
        ),
      );
      await loadA;
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final state = container.read(caStateProvider);
      expect(state.accountKey, 'cab@cliks.test');
      expect(state.tasks.data.length, 1);
      expect(state.tasks.data.first.title, 'Account B Audit Task');

      container.read(selectedShowroomScopeProvider.notifier).state = 'Branch 9';
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(container.read(caStateProvider).branchScope, 'Branch 9');
    });
  });

  group('FintechPage Widget Integration', () {
    Widget buildTestApp(ProviderContainer container) {
      return UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: FintechPage()),
      );
    }

    ProviderContainer createMockContainer() {
      final client = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/ca/tasks')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 'T-LIVE',
                'title': 'Reconcile Q3 ITC',
                'due_date': '2026-12-22',
                'priority': 'High',
                'status': 'In Progress',
              }
            ])),
            200,
          );
        }
        if (path.endsWith('/ca/clients')) {
          return http.Response(
            jsonEncode(_ok([
              {'id': '10', 'email': 'liveca@bnxmail.com', 'name': 'Live CA'}
            ])),
            200,
          );
        }
        if (path.endsWith('/ca/team/permissions')) {
          return http.Response(
            jsonEncode(_ok([
              {'key': 'gst_audit', 'title': 'GST Audit Access', 'granted': true}
            ])),
            200,
          );
        }
        if (path.endsWith('/ca/invoices')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 'INV-99',
                'invoice_number': 'CA-LIVE-99',
                'title': 'Q3 Filing',
                'amount': 5000,
                'grand_total': 5900,
                'status': 'PENDING',
              }
            ])),
            200,
          );
        }
        return http.Response(jsonEncode(_ok([])), 200);
      });

      final service = CaApiService(
        client: client,
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'jwt',
      );
      return ProviderContainer(
        overrides: [
          activeAccountProvider.overrideWithValue(
            const AccountModel(
              id: 'live-ca',
              name: 'Live Audit Biz',
              email: 'liveaudit@cliks.test',
              avatarColor: Color(0xFF195BAC),
              isActive: true,
            ),
          ),
          caRepositoryProvider.overrideWithValue(CaRepository(apiService: service)),
        ],
      );
    }

    testWidgets('renders real backend Audit Center data without hardcoded values on desktop',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = createMockContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(buildTestApp(container));
      await tester.pumpAndSettle();

      expect(find.text('Reconcile Q3 ITC'), findsOneWidget);
      expect(find.text('liveca@bnxmail.com'), findsOneWidget);
      expect(find.text('Check GST & Tax Records'), findsOneWidget);
      expect(find.text('CA-LIVE-99'), findsOneWidget);
      expect(find.text('View Invoice'), findsOneWidget);
      expect(find.text('Download PDF'), findsOneWidget);
      expect(find.text('Pay Now'), findsOneWidget);
      expect(find.text('Payment Pending'), findsOneWidget);
      expect(find.text('ghhj'), findsNothing);
      expect(find.text('beta@beta-softnet.com'), findsNothing);
      expect(find.text('connectwithravi2004@gmail.com'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders mobile layout (360x800) without overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = createMockContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(buildTestApp(container));
      await tester.pumpAndSettle();

      expect(find.text('Reconcile Q3 ITC'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'renders Not Connected & No Active Tasks state and handles Invite FIN-PRO + Pay Now + Chat end-to-end',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      Map<String, dynamic>? sentInvite;
      Map<String, dynamic>? sentPayment;
      Map<String, dynamic>? sentChat;

      // Phase 1: Empty / Not Connected state matching reference UI
      final emptyClient = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/ca/invitations/outgoing')) {
          sentInvite = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(jsonEncode(_ok({'id': 'REQ-1'})), 201);
        }
        return http.Response(jsonEncode(_ok([])), 200);
      });

      final emptyService = CaApiService(
        client: emptyClient,
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'jwt',
      );
      final emptyContainer = ProviderContainer(
        overrides: [
          activeAccountProvider.overrideWithValue(
            const AccountModel(
              id: 'empty-ca',
              name: 'New Biz',
              email: 'newbiz@cliks.test',
              avatarColor: Color(0xFF195BAC),
              isActive: true,
            ),
          ),
          caRepositoryProvider.overrideWithValue(
            CaRepository(apiService: emptyService),
          ),
        ],
      );
      addTearDown(emptyContainer.dispose);

      await tester.pumpWidget(buildTestApp(emptyContainer));
      await tester.pumpAndSettle();

      expect(find.text('No Active Tasks'), findsOneWidget);
      expect(
        find.text("Your FIN-PRO Advisor hasn't assigned any compliance checklists to your email yet."),
        findsOneWidget,
      );
      expect(find.text('Not Connected'), findsOneWidget);
      expect(find.text('What you will share with your FIN-PRO:'), findsOneWidget);
      expect(find.text('No payment history recorded yet.'), findsOneWidget);

      // Non-bnxmail addresses (e.g. gmail.com) must be rejected
      await tester.enterText(
        find.widgetWithText(TextField, "Enter your FIN-PRO's professional email..."),
        'user@gmail.com',
      );
      await tester.tap(find.text('Invite FIN-PRO'));
      await tester.pumpAndSettle();
      expect(sentInvite, isNull);

      await tester.enterText(
        find.widgetWithText(TextField, "Enter your FIN-PRO's professional email..."),
        'advisor@bnxmail.com',
      );
      await tester.tap(find.text('Invite FIN-PRO'));
      await tester.pumpAndSettle();

      expect(sentInvite, {
        'email': 'advisor@bnxmail.com',
        'ca_email': 'advisor@bnxmail.com',
        'role': 'Accountant',
      });
      expect(tester.takeException(), isNull);

      // Phase 2: Connected state Pay Now + Chat
      final connectedClient = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/ca/clients')) {
          return http.Response(
            jsonEncode(_ok([
              {'id': '12', 'email': 'advisor@bnxmail.com', 'name': 'CA Advisor'}
            ])),
            200,
          );
        }
        if (path.endsWith('/ca/invoices')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 'INV-55',
                'invoice_number': 'CA-INV-55',
                'title': 'Annual Audit',
                'amount': 2000,
                'grand_total': 2360,
                'status': 'PENDING',
              }
            ])),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/ca/invoices/INV-55/pay')) {
          sentPayment = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(jsonEncode(_ok({'status': 'PAID'})), 200);
        }
        if (request.method == 'POST' && path.endsWith('/ca/chat')) {
          sentChat = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode(_ok({'id': 'MSG-1', 'message': 'Hi CA'})),
            201,
          );
        }
        return http.Response(jsonEncode(_ok([])), 200);
      });

      final connectedService = CaApiService(
        client: connectedClient,
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'jwt',
      );
      final connectedContainer = ProviderContainer(
        overrides: [
          activeAccountProvider.overrideWithValue(
            const AccountModel(
              id: 'conn-ca',
              name: 'Connected Biz',
              email: 'connbiz@cliks.test',
              avatarColor: Color(0xFF195BAC),
              isActive: true,
            ),
          ),
          caRepositoryProvider.overrideWithValue(
            CaRepository(apiService: connectedService),
          ),
        ],
      );
      addTearDown(connectedContainer.dispose);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pumpWidget(buildTestApp(connectedContainer));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pay Now'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm Payment'));
      await tester.pumpAndSettle();
      expect(sentPayment, {'paymentMethod': 'UPI'});

      await tester.tap(find.byIcon(LucideIcons.messageSquare));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Type your message to your FIN-PRO partner...'),
        'Please review Q3 GST',
      );
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(sentChat, {'receiverId': 12, 'message': 'Please review Q3 GST'});
      expect(tester.takeException(), isNull);
    });
  });
}
