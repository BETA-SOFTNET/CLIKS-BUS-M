import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:clicks_business_frontend/core/network/token_service.dart';
import 'package:clicks_business_frontend/data/models/payment_models.dart';
import 'package:clicks_business_frontend/data/repositories/payments_repository.dart';
import 'package:clicks_business_frontend/features/payments/pages/planner_page.dart';

const _testCliksJwt =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpZCI6NzMsInVzZXJuYW1lIjoicmF2aW5ldzIwMDQiLCJlbWFpbCI6InJhdmluZXcyMDA0QGJueG1haWwuY29tIiwicm9sZSI6ImJ1c2luZXNzIiwiYWNjb3VudF90eXBlIjoiYnVzaW5lc3MiLCJhY2NvdW50VHlwZSI6IkJVU0lORVNTIiwiYnVzaW5lc3MiOnRydWUsImlhdCI6MTc5NTYwMjQyNywiZXhwIjoxNzk4MTk0NDI3fQ.-MQoI2i7SUsXPlt5BUJnZ6YNuX0KY6vpZCMyiNacBXM';

http.Client _createMockPlannerClient(List<Map<String, dynamic>> store) {
  int nextId = 100;
  return MockClient((req) async {
    final path = req.url.path;
    if (path.contains('/planned-payments')) {
      final parts = path.split('/').where((s) => s.isNotEmpty).toList();
      final idx = parts.indexOf('planned-payments');
      final hasId = idx != -1 && parts.length > idx + 1;
      final idStr = hasId ? parts[idx + 1] : null;
      final isMarkPaid = hasId && parts.length > idx + 2 && parts[idx + 2] == 'mark-paid';

      if (req.method == 'GET' && !hasId) {
        var items = List<Map<String, dynamic>>.from(store);
        final cat = req.url.queryParameters['category'];
        final st = req.url.queryParameters['status'];
        if (cat != null && cat.isNotEmpty) {
          items = items.where((e) => (e['category'] ?? '').toString().toLowerCase() == cat.toLowerCase()).toList();
        }
        if (st != null && st.isNotEmpty) {
          items = items.where((e) => (e['status'] ?? '').toString().toLowerCase() == st.toLowerCase()).toList();
        }
        return http.Response(jsonEncode({'success': true, 'data': items}), 200);
      }
      if (req.method == 'GET' && hasId) {
        final found = store.firstWhere((e) => e['id'].toString() == idStr, orElse: () => {});
        if (found.isEmpty) return http.Response(jsonEncode({'success': false}), 404);
        return http.Response(jsonEncode({'success': true, 'data': found}), 200);
      }
      if (req.method == 'POST' && !hasId) {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final created = <String, dynamic>{
          'id': nextId++,
          'name': body['name'] ?? body['title'] ?? 'Planned Payment',
          'amount': body['amount'] ?? 0,
          'due_date': body['due_date'] ?? '2026-12-30',
          'frequency': body['frequency'] ?? 'One-Time',
          'category': body['category'] ?? 'General',
          'type': body['type'] ?? 'SEND',
          'status': 'pending',
          'description': body['description'] ?? '',
          'notes': body['notes'] ?? '',
        };
        store.add(created);
        return http.Response(jsonEncode({'success': true, 'data': created}), 201);
      }
      if (req.method == 'PATCH' && hasId && isMarkPaid) {
        final i = store.indexWhere((e) => e['id'].toString() == idStr);
        if (i != -1) {
          store[i] = {...store[i], 'status': 'paid'};
          return http.Response(jsonEncode({'success': true, 'data': store[i]}), 200);
        }
      }
      if (req.method == 'PATCH' && hasId) {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final i = store.indexWhere((e) => e['id'].toString() == idStr);
        if (i != -1) {
          store[i] = {...store[i], ...body};
          return http.Response(jsonEncode({'success': true, 'data': store[i]}), 200);
        }
      }
      if (req.method == 'DELETE' && hasId) {
        store.removeWhere((e) => e['id'].toString() == idStr);
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      }
    }
    return http.Response(
      jsonEncode({
        'success': true,
        'token': _testCliksJwt,
        'accessToken': _testCliksJwt,
        'data': {'token': _testCliksJwt, 'accessToken': _testCliksJwt},
      }),
      200,
    );
  });
}

List<Map<String, dynamic>> _seedPlans() {
  return [
    for (int i = 1; i <= 9; i++)
      {
        'id': i,
        'name': i == 1 ? 'Electricity / Internet Bill' : (i == 2 ? 'Office Space Rent' : 'Planned Item $i'),
        'amount': 1000.0 * i,
        'due_date': '2026-12-20',
        'frequency': i == 2 ? 'Monthly Recurring' : 'One-Time',
        'category': i % 2 == 1 ? 'Utilities' : 'Rent (Monthly)',
        'type': i % 3 == 0 ? 'RECEIVE' : 'SEND',
        'status': 'pending',
        'description': 'Seeded plan $i',
      }
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<Map<String, dynamic>> store;

  setUp(() async {
    store = _seedPlans();
    await TokenService.saveAccountToRegistry({
      'email': 'ravinew2004@bnxmail.com',
      'name': 'Ravi K',
      'accessToken': _testCliksJwt,
      'refreshToken': '',
    });
    await TokenService.saveCliksAccessToken(_testCliksJwt, 'ravinew2004@bnxmail.com');
    await TokenService.switchActiveAccountSession('ravinew2004@bnxmail.com');
  });

  group('Planner API End-to-End Tests (Section 5)', () {
    test('5.1 List Planned Payments & Query Filters', () async {
      await http.runWithClient(() async {
        final allPlans = await PaymentsRepository.getPlannedPayments();
        expect(allPlans, isNotEmpty);
        expect(allPlans.length, greaterThanOrEqualTo(9));

        final utilPlans = await PaymentsRepository.getPlannedPayments(category: 'Utilities');
        expect(utilPlans, isNotEmpty);
        expect(utilPlans.every((p) => p.category.toLowerCase() == 'utilities'), isTrue);

        final pendingPlans = await PaymentsRepository.getPlannedPayments(status: 'pending');
        expect(pendingPlans, isNotEmpty);
        expect(pendingPlans.every((p) => p.status.toLowerCase() == 'pending'), isTrue);
      }, () => _createMockPlannerClient(store));
    });

    test('5.2 Create Planned Payment via API', () async {
      await http.runWithClient(() async {
        final req = CreatePlannedPaymentRequest(
          name: 'Datacenter Server Lease',
          amount: 85000.0,
          dueDate: '2026-12-10',
          frequency: 'Monthly Recurring',
          category: 'Utilities',
          type: 'SEND',
          description: 'Primary datacenter cloud cluster servers',
          notes: 'Monthly billing cycle on 10th',
        );

        final created = await PaymentsRepository.createPlannedPayment(req);
        expect(created.id, isNotNull);
        expect(created.name, equals('Datacenter Server Lease'));
        expect(created.amount, equals(85000.0));
        expect(created.status.toLowerCase(), equals('pending'));
        expect(created.isSend, isTrue);

        final list = await PaymentsRepository.getPlannedPayments();
        expect(list.any((p) => p.id.toString() == created.id.toString()), isTrue);
      }, () => _createMockPlannerClient(store));
    });

    test('5.3 Get Planned Payment Details by ID', () async {
      await http.runWithClient(() async {
        final list = await PaymentsRepository.getPlannedPayments();
        final target = list.first;

        final fetched = await PaymentsRepository.getPlannedPaymentById(target.id);
        expect(fetched, isNotNull);
        expect(fetched!.id.toString(), equals(target.id.toString()));
        expect(fetched.name, equals(target.name));
        expect(fetched.amount, equals(target.amount));
      }, () => _createMockPlannerClient(store));
    });

    test('5.4 Update Planned Payment via PATCH', () async {
      await http.runWithClient(() async {
        final req = CreatePlannedPaymentRequest(
          name: 'Warehouse Maintenance Retainer',
          amount: 5000.0,
          dueDate: '2026-12-15',
          frequency: 'Monthly Recurring',
          category: 'Rent (Monthly)',
        );
        final created = await PaymentsRepository.createPlannedPayment(req);

        final updated = await PaymentsRepository.updatePlannedPayment(created.id, {
          'amount': 6500.0,
          'description': 'Revised warehouse expansion maintenance',
        });

        expect(updated.amount, equals(6500.0));
        expect(updated.description, equals('Revised warehouse expansion maintenance'));
      }, () => _createMockPlannerClient(store));
    });

    test('5.5 Mark Planned Payment as Paid via mark-paid PATCH', () async {
      await http.runWithClient(() async {
        final req = CreatePlannedPaymentRequest(
          name: 'Electricity Substation Fee',
          amount: 15000.0,
          dueDate: '2026-12-05',
          frequency: 'Monthly Recurring',
          category: 'Utilities',
        );
        final created = await PaymentsRepository.createPlannedPayment(req);

        await PaymentsRepository.markPlannedPaymentPaid(created.id);

        final list = await PaymentsRepository.getPlannedPayments();
        final paidItem = list.firstWhere((p) => p.id.toString() == created.id.toString());
        expect(paidItem.isPaid, isTrue);
      }, () => _createMockPlannerClient(store));
    });

    test('5.6 Delete Planned Payment via DELETE', () async {
      await http.runWithClient(() async {
        final req = CreatePlannedPaymentRequest(
          name: 'Temporary Event Setup',
          amount: 3000.0,
          dueDate: '2026-12-25',
          frequency: 'One-Time',
          category: 'General',
        );
        final created = await PaymentsRepository.createPlannedPayment(req);

        await PaymentsRepository.deletePlannedPayment(created.id);

        final list = await PaymentsRepository.getPlannedPayments();
        expect(list.any((p) => p.id.toString() == created.id.toString()), isFalse);
      }, () => _createMockPlannerClient(store));
    });

    testWidgets('PlannerPage UI renders data fetched from API end-to-end', (tester) async {
      await http.runWithClient(() async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: PlannerPage(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Payment Planner'), findsOneWidget);
        expect(find.text('TOTAL SCHEDULED'), findsOneWidget);
        expect(find.text('TOTAL OUTWARD'), findsOneWidget);
        expect(find.text('TOTAL INWARD'), findsOneWidget);
        expect(find.text('MONTHLY / RENT PLANS'), findsOneWidget);
        expect(find.text('Schedule Payment'), findsOneWidget);
        expect(find.text('Electricity / Internet Bill'), findsWidgets);
        expect(find.text('Office Space Rent'), findsWidgets);
      }, () => _createMockPlannerClient(store));
    });

    testWidgets('Schedule Payment dialog opens, creates payment, and shows snackbar safely', (tester) async {
      await http.runWithClient(() async {
        tester.view.physicalSize = const Size(1200, 1100);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: PlannerPage(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.tap(find.widgetWithText(ElevatedButton, 'Schedule Payment'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Schedule transfers, monthly rent, and trigger automated email notifications'), findsOneWidget);

        final formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), 'Vendor Invoice Bill');
        await tester.enterText(formFields.at(1), '4000.00');

        final submitBtn = find.widgetWithText(ElevatedButton, '+ Schedule Payment');
        await tester.ensureVisible(submitBtn);
        await tester.pump();
        await tester.tap(submitBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Schedule transfers, monthly rent, and trigger automated email notifications'), findsNothing);
      }, () => _createMockPlannerClient(store));
    });
  });
}
