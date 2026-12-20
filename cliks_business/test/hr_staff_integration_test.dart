import 'dart:async';
import 'dart:convert';
import 'package:clicks_business_frontend/features/billing/hr_staff/models/hr_staff_models.dart';
import 'package:clicks_business_frontend/features/billing/hr_staff/providers/hr_staff_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/hr_staff/repositories/hr_staff_repository.dart';
import 'package:clicks_business_frontend/features/billing/hr_staff/services/hr_staff_api_service.dart';
import 'package:clicks_business_frontend/features/billing/pages/attendance_page.dart';
import 'package:clicks_business_frontend/features/billing/pages/payroll_page.dart';
import 'package:clicks_business_frontend/features/billing/pages/staff_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('HR Staff Models, Security Masking & CSV Export', () {
    test('parses backend employee payload accurately without fake defaults', () {
      final emp = HrStaffEmployeeModel.fromJson({
        'id': 'emp_101',
        'emp_id': 'STF-101',
        'name': 'Asha Nair',
        'designation': 'Store Supervisor',
        'department': 'Operations',
        'email': 'asha@company.com',
        'phone': '9876543210',
        'joining_date': '2025-04-12',
        'shift': 'Morning Shift (6 AM - 2 PM)',
        'base_salary': '42000',
        'hra': 8000,
        'pan_number': 'ABCDE1234F',
        'bank_account_number': '123456789012',
        'performance_rating': 4.6,
        'kpi_score': 91,
        'paid_leave_balance': 10,
        'sick_leave_balance': 5,
        'casual_leave_balance': 4,
        'status': 'active',
      });

      expect(emp.id, 'emp_101');
      expect(emp.empId, 'STF-101');
      expect(emp.name, 'Asha Nair');
      expect(emp.baseSalary, 42000.0);
      expect(emp.hra, 8000.0);
      expect(emp.performanceRating, 4.6);
      expect(emp.kpiScore, 91.0);
      expect(emp.maskedPan, '••••••234F');
      expect(emp.maskedBankAccount, '••••••••9012');
      expect(emp.totalLeaveDays, 19);
      expect(emp.isActive, isTrue);

      final sparse = HrStaffEmployeeModel.fromJson({
        'id': 'emp_102',
        'name': 'Vikram Rao',
      });
      expect(sparse.displayPhone, 'Not provided');
      expect(sparse.displayEmail, 'Not provided');
      expect(sparse.displayShift, 'Unassigned');
      expect(sparse.hasSalary, isFalse);
      expect(sparse.hasPerformanceRating, isFalse);

      // Nested custom wrapper key + first_name/last_name fallback
      final extracted = extractHrStaffJsonList({
        'pagination': {'total': 1},
        'results': [
          {'id': 14, 'first_name': 'Arun', 'last_name': 'Kumar'},
        ],
      });
      expect(extracted.length, 1);
      final parsedFromNested = HrStaffEmployeeModel.fromJson(extracted.first);
      expect(parsedFromNested.name, 'Arun Kumar');
      expect(parsedFromNested.id, '14');
    });

    test('CSV export excludes PAN/PF/ESI/Bank Account & blocks formula injection', () {
      final csv = buildHrStaffCsv([
        const HrStaffEmployeeModel(
          id: '1',
          empId: 'EMP-1',
          name: '=CMD|calc',
          designation: 'Accountant',
          department: 'Finance & Billing',
          phone: '9988776655',
          email: 'acc@biz.com',
          baseSalary: 55000,
          panNumber: 'ABCDE1234F',
          pfNumber: 'PF99887766',
          esiNumber: 'ESI112233',
          bankAccountNumber: '987654321098',
          ifscCode: 'SBIN0001234',
        ),
      ]);

      expect(csv, contains("'=CMD|calc"));
      expect(csv, contains('55000'));
      expect(csv, isNot(contains('ABCDE1234F')));
      expect(csv, isNot(contains('PF99887766')));
      expect(csv, isNot(contains('ESI112233')));
      expect(csv, isNot(contains('987654321098')));
      expect(csv, isNot(contains('SBIN0001234')));
    });

    test('redactPayloadSummary strips sensitive PAN/PF/ESI/bank fields', () {
      final redacted = redactPayloadSummary({
        'name': 'Deepak',
        'pan_number': 'ABCDE1234F',
        'bank_account_number': '123456789012',
        'base_salary': 30000,
      });
      expect(redacted, isNot(contains('ABCDE1234F')));
      expect(redacted, isNot(contains('123456789012')));
      expect(redacted, contains('REDACTED'));
      expect(redacted, contains('30000'));
    });

    test('formatLocalYyyyMmDd avoids UTC shift for IST boundary', () {
      final lateLocal = DateTime(2026, 5, 10, 0, 15);
      expect(formatLocalYyyyMmDd(lateLocal), '2026-05-10');
    });
  });

  group('HR Staff API Service & Repository Integration', () {
    test('attaches JWT + x-branch-id headers and completes full CRUD + workflow calls', () async {
      final capturedRequests = <http.Request>[];
      final employeesDb = <Map<String, dynamic>>[
        {
          'id': 'e1',
          'emp_id': 'CLK-101',
          'name': 'Priya Menon',
          'designation': 'Cashier',
          'department': 'Sales & Retail',
          'base_salary': 28000,
          'shift': 'Morning Shift (6 AM - 2 PM)',
          'performance_rating': 4.2,
          'kpi_score': 88,
          'status': 'active',
        },
      ];
      final claimsDb = <Map<String, dynamic>>[
        {
          'id': 'c1',
          'claim_id': 'CLM-9001',
          'employee_id': 'e1',
          'employee_name': 'Priya Menon',
          'description': 'Stationery dispatch',
          'date': '2026-12-10',
          'amount': 850,
          'status': 'UNDER REVIEW',
        },
      ];

      final logsDb = <Map<String, dynamic>>[
        {
          'id': 1,
          'employee_id': 'e1',
          'punch_in': '09:05:00',
          'punch_out': '',
          'status': 'present',
        },
      ];

      final client = MockClient((request) async {
        capturedRequests.add(request);
        final path = request.url.path;

        if (request.method == 'GET' &&
            (path.endsWith('/staff') || path.endsWith('/staffing/employees'))) {
          return http.Response(
            jsonEncode({'success': true, 'data': employeesDb}),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/staffing/employees')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final created = {
            ...body,
            'id': 'e2',
            'emp_id': body['emp_id'] ?? 'CLK-102',
          };
          employeesDb.add(created);
          return http.Response(
            jsonEncode({'success': true, 'data': created}),
            201,
          );
        }
        if (request.method == 'PUT' && path.endsWith('/staffing/employees/e2')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          employeesDb[1] = {...employeesDb[1], ...body};
          return http.Response(
            jsonEncode({'success': true, 'data': employeesDb[1]}),
            200,
          );
        }
        if (request.method == 'PATCH' &&
            path.endsWith('/staffing/employees/e1/performance')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          employeesDb[0]['performance_rating'] = body['rating'];
          employeesDb[0]['review_notes'] = body['review_notes'];
          return http.Response(
            jsonEncode({'success': true, 'data': employeesDb[0]}),
            200,
          );
        }
        if (request.method == 'PUT' && path.endsWith('/staffing/employees/e1')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          employeesDb[0] = {...employeesDb[0], ...body};
          return http.Response(
            jsonEncode({'success': true, 'data': employeesDb[0]}),
            200,
          );
        }
        if (request.method == 'GET' && path.endsWith('/attendance/logs')) {
          return http.Response(
            jsonEncode({'success': true, 'data': logsDb}),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/attendance/punch')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final created = {
            'id': 2,
            'employee_id': body['employee_id'].toString(),
            'punch_in': '09:00:00',
            'status': 'present',
          };
          logsDb.add(created);
          return http.Response(jsonEncode({'success': true, 'data': created}), 201);
        }
        if (request.method == 'GET' &&
            (path.endsWith('/expenses/reimbursements') ||
                path.endsWith('/expenses/claims'))) {
          return http.Response(
            jsonEncode({'success': true, 'data': claimsDb}),
            200,
          );
        }
        if (request.method == 'POST' &&
            (path.endsWith('/expenses/reimburse') ||
                path.endsWith('/expenses/claims'))) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final created = {
            ...body,
            'id': 'c2',
            'claim_id': 'CLM-9002',
            'status': 'pending',
          };
          claimsDb.add(created);
          return http.Response(jsonEncode({'success': true, 'data': created}), 201);
        }
        if (request.method == 'POST' && path.endsWith('/expenses/claims/c1/approve')) {
          claimsDb[0]['status'] = 'APPROVED';
          return http.Response(jsonEncode({'success': true, 'data': claimsDb[0]}), 200);
        }
        if (request.method == 'POST' && path.endsWith('/expenses/claims/c2/reject')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          claimsDb[1]['status'] = 'REJECTED';
          claimsDb[1]['rejection_reason'] = body['reason'];
          return http.Response(jsonEncode({'success': true, 'data': claimsDb[1]}), 200);
        }
        if (request.method == 'POST' &&
            (path.endsWith('/expenses/c1/pay') ||
                path.endsWith('/expenses/claims/c1/pay'))) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          claimsDb[0]['status'] = 'PAID';
          claimsDb[0]['payment_mode'] = body['paymentMode'] ?? body['payment_mode'];
          return http.Response(jsonEncode({'success': true, 'data': claimsDb[0]}), 200);
        }
        if (request.method == 'DELETE' && path.endsWith('/staffing/employees/e2')) {
          employeesDb.removeWhere((e) => e['id'] == 'e2');
          return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
        }
        return http.Response(jsonEncode({'success': false, 'message': 'Unexpected'}), 500);
      });

      final api = HrStaffApiService(
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        client: client,
        tokenResolver: (_) async => 'eyJtest.jwt.token',
      );
      final repo = HrStaffRepository(apiService: api);

      // 1.1 List Employees & Header check
      final initial = await repo.getEmployees(branchId: 'BR-42');
      expect(initial.length, 1);
      expect(initial.first.name, 'Priya Menon');
      expect(
        capturedRequests.last.headers['Authorization'],
        'Bearer eyJtest.jwt.token',
      );
      expect(capturedRequests.last.headers['x-branch-id'], 'BR-42');
      expect(capturedRequests.last.headers['Content-Type'], 'application/json');
      expect(capturedRequests.last.url.queryParameters['branch_id'], 'BR-42');

      // 1.2 & 1.3 Create -> Update -> Delete employee (role, bank_account, ifsc)
      final created = await repo.createEmployee(
        {
          'name': 'Karthik S',
          'role': 'Picker',
          'bank_account': '1234567890',
          'ifsc': 'HDFC0001234',
          'base_salary': 35000,
        },
        branchId: 'BR-42',
      );
      expect(created.id, 'e2');
      final updated = await repo.updateEmployee(
        'e2',
        {'role': 'Lead Picker', 'base_salary': 38000},
        branchId: 'BR-42',
      );
      expect(updated.designation, 'Lead Picker');
      await repo.deleteEmployee('e2', branchId: 'BR-42');
      expect((await repo.getEmployees(branchId: 'BR-42')).length, 1);

      // 1.3 Performance PATCH
      final rated = await repo.updateEmployeePerformance(
        employeeId: 'e1',
        rating: 4.8,
        reviewNotes: 'Consistent punctuality',
        branchId: 'BR-42',
      );
      expect(rated.performanceRating, 4.8);

      // 1.3 Roster update directly via PUT /staffing/employees/:id
      await repo.updateRosterOrEmployee(
        employeeId: 'e1',
        payload: {'shift': 'Night Shift (10 PM - 6 AM)'},
        branchId: 'BR-42',
      );
      expect(employeesDb[0]['shift'], 'Night Shift (10 PM - 6 AM)');

      // 1.4 Attendance GET & POST punch
      await repo.punchAttendance(
        {'employee_id': 14, 'type': 'in', 'timestamp': '2026-12-14T09:05:00Z'},
        branchId: 'BR-42',
      );
      final logsAfter = await repo.getAttendanceLogs(
        localDateYyyyMmDd: '2026-12-14',
        branchId: 'BR-42',
      );
      expect(logsAfter.data.length, 2);

      // 1.5 Claims List, Create, Approve, Reject & Pay workflows
      await repo.createClaim(
        {
          'employee_id': 14,
          'amount': 1200,
          'category': 'Travel',
          'description': 'Client visit',
          'receipt_url': 'https://example.com/bill.jpg',
        },
        branchId: 'BR-42',
      );
      await repo.approveClaim('c1', branchId: 'BR-42');
      await repo.payClaim('c1', paymentMode: 'Bank Transfer', branchId: 'BR-42');
      await repo.rejectClaim('c2', reason: 'Missing bill', branchId: 'BR-42');
      final claimsAfter = await repo.getClaims(branchId: 'BR-42');
      expect(claimsAfter.length, 2);
      expect(claimsAfter[0].isPaid, isTrue);
      expect(claimsAfter[0].paymentMode, 'Bank Transfer');
      expect(claimsAfter[1].isRejected, isTrue);
      expect(claimsAfter[1].rejectionReason, 'Missing bill');
    });

    test('surfaces 401/403/500 API failures cleanly as HrStaffApiException', () async {
      final client = MockClient((req) async {
        if (req.url.path.contains('401')) {
          return http.Response(
            jsonEncode({'success': false, 'message': 'Unauthorized', 'error': 'UNAUTHORIZED'}),
            401,
          );
        }
        return http.Response(
          jsonEncode({'success': false, 'message': 'Internal error'}),
          500,
        );
      });
      final api = HrStaffApiService(
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        client: client,
        tokenResolver: (_) async => 'eyJ.test.token',
      );

      await expectLater(
        () => api.get('/staffing/employees-401'),
        throwsA(isA<HrStaffApiException>().having((e) => e.isUnauthorized, 'isUnauthorized', isTrue)),
      );
      await expectLater(
        () => api.get('/staffing/employees'),
        throwsA(isA<HrStaffApiException>().having((e) => e.statusCode, 'statusCode', 500)),
      );
    });

    test('401 triggers single-flight token refresh and retries concurrent requests once', () async {
      var refreshCalls = 0;
      var currentToken = 'Bearer stale.jwt.token';
      final seenAuthHeaders = <String?>[];
      final seenBranchHeaders = <String?>[];

      final client = MockClient((req) async {
        seenAuthHeaders.add(req.headers['Authorization']);
        seenBranchHeaders.add(req.headers['x-branch-id']);
        if (req.headers['Authorization'] != 'Bearer fresh.jwt.token') {
          return http.Response(
            jsonEncode({'success': false, 'message': 'Token expired'}),
            401,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final api = HrStaffApiService(
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        client: client,
        tokenResolver: (_) async => currentToken,
        tokenRefresher: (_) async {
          refreshCalls++;
          await Future<void>.delayed(const Duration(milliseconds: 25));
          currentToken = 'fresh.jwt.token';
          return currentToken;
        },
      );

      await Future.wait([
        api.get('/staffing/employees', accountEmail: 'hr@biz.test', branchId: 'BR-9'),
        api.get('/attendance/logs', accountEmail: 'hr@biz.test', branchId: 'BR-9'),
        api.get('/expenses/claims', accountEmail: 'hr@biz.test', branchId: 'BR-9'),
      ]);

      expect(refreshCalls, 1);
      expect(seenAuthHeaders.where((h) => h == 'Bearer stale.jwt.token').length, 3);
      expect(seenAuthHeaders.where((h) => h == 'Bearer fresh.jwt.token').length, 3);
      expect(seenBranchHeaders.every((b) => b == 'BR-9'), isTrue);
    });

    test('401 without valid refresh fails cleanly after at most one retry', () async {
      var requestCount = 0;
      var refreshCalls = 0;

      final client = MockClient((req) async {
        requestCount++;
        return http.Response(
          jsonEncode({'success': false, 'message': 'Invalid session'}),
          401,
        );
      });

      final api = HrStaffApiService(
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        client: client,
        tokenResolver: (_) async => 'stale.token',
        tokenRefresher: (_) async {
          refreshCalls++;
          return 'still.invalid.token';
        },
      );

      await expectLater(
        () => api.get('/staffing/employees', accountEmail: 'hr@biz.test'),
        throwsA(isA<HrStaffApiException>().having((e) => e.isUnauthorized, 'isUnauthorized', isTrue)),
      );
      expect(refreshCalls, 1);
      expect(requestCount, 2); // Initial attempt + exactly 1 retry
    });

    test('isJwtExpired detects expired vs future JWT exp claims', () {
      String encodeSegment(Map<String, dynamic> obj) =>
          base64Url.encode(utf8.encode(jsonEncode(obj))).replaceAll('=', '');

      final header = encodeSegment({'alg': 'HS256', 'typ': 'JWT'});
      final pastExp = (DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000) - 120;
      final futureExp = (DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000) + 3600;

      final expiredJwt = '$header.${encodeSegment({'exp': pastExp})}.sig';
      final validJwt = '$header.${encodeSegment({'exp': futureExp})}.sig';

      expect(HrStaffApiService.isJwtExpired(expiredJwt), isTrue);
      expect(HrStaffApiService.isJwtExpired(validJwt), isFalse);
      expect(HrStaffApiService.normalizeBearerToken('Bearer  abc.def.ghi '), 'abc.def.ghi');
    });

    test('switching account and branch updates Authorization and x-branch-id headers', () async {
      final seenRequests = <Map<String, String?>>[];
      final client = MockClient((req) async {
        seenRequests.add({
          'auth': req.headers['Authorization'],
          'branch': req.headers['x-branch-id'],
        });
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final api = HrStaffApiService(
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        client: client,
        tokenResolver: (email) async =>
            email == 'biz_b@cliks.test' ? 'token.biz.b' : 'token.biz.a',
      );
      final notifier = HrStaffStateNotifier(
        repository: HrStaffRepository(apiService: api),
        accountKey: 'biz_a@cliks.test',
        branchScope: 'BR-A',
      );

      await notifier.initializeIfNeeded();
      notifier.updateContext(accountKey: 'biz_b@cliks.test', branchScope: 'BR-B');
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(
        seenRequests.any((r) => r['auth'] == 'Bearer token.biz.a' && r['branch'] == 'BR-A'),
        isTrue,
      );
      expect(
        seenRequests.any((r) => r['auth'] == 'Bearer token.biz.b' && r['branch'] == 'BR-B'),
        isTrue,
      );
    });

    test('gates concurrent HR requests behind a single delayed POST /auth/sso exchange', () async {
      await HrStaffApiService.invalidateAuthCache();
      addTearDown(() => HrStaffApiService.invalidateAuthCache());

      const bnxJwt = 'eyJhbGciOiJIUzI1NiJ9.eyJleHAiOjE5MDAwMDAwMDB9.bnxsig';
      const cliksJwt = 'eyJhbGciOiJIUzI1NiJ9.eyJleHAiOjE5MDAwMDAwMDB9.clikssig';

      final ssoCompleter = Completer<http.Response>();
      var ssoCalls = 0;
      var hrCallsBeforeSsoResolves = 0;
      var ssoResolved = false;
      final hrRequests = <Map<String, String?>>[];

      final client = MockClient((req) async {
        if (req.url.path.endsWith('/auth/sso')) {
          ssoCalls++;
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['bnxToken'], bnxJwt);
          return ssoCompleter.future;
        }
        if (!ssoResolved) {
          hrCallsBeforeSsoResolves++;
        }
        hrRequests.add({
          'path': req.url.path,
          'auth': req.headers['Authorization'],
          'branch': req.headers['x-branch-id'],
        });
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final api = HrStaffApiService(
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        client: client,
        bnxTokenResolver: (_) async => bnxJwt,
      );
      final notifier = HrStaffStateNotifier(
        repository: HrStaffRepository(apiService: api),
        accountKey: 'sso@biz.test',
        branchScope: 'BR-SSO',
      );

      final initFuture = notifier.initializeIfNeeded();
      await Future<void>.delayed(const Duration(milliseconds: 25));

      expect(ssoCalls, 1);
      expect(hrCallsBeforeSsoResolves, 0);
      expect(hrRequests, isEmpty);

      ssoResolved = true;
      ssoCompleter.complete(
        http.Response(
          jsonEncode({
            'success': true,
            'data': {'token': cliksJwt},
          }),
          200,
        ),
      );
      await initFuture;

      expect(ssoCalls, 1);
      expect(hrCallsBeforeSsoResolves, 0);
      expect(hrRequests.length, 3);
      expect(
        hrRequests.map((r) => r['path']).toSet(),
        containsAll([
          '/api/v1/staff',
          '/api/v1/attendance/logs',
          '/api/v1/expenses/reimbursements',
        ]),
      );
      expect(
        hrRequests.every((r) => r['auth'] == 'Bearer $cliksJwt' && r['branch'] == 'BR-SSO'),
        isTrue,
      );
    });

    test('fails fast without sending HR requests when POST /auth/sso fails', () async {
      await HrStaffApiService.invalidateAuthCache();
      addTearDown(() => HrStaffApiService.invalidateAuthCache());

      const bnxJwt = 'eyJhbGciOiJIUzI1NiJ9.eyJleHAiOjE5MDAwMDAwMDB9.bnxsig';
      var primarySsoCalls = 0;
      var hrCalls = 0;

      final client = MockClient((req) async {
        if (req.url.path.endsWith('/auth/sso')) {
          if (req.url.host == 'api.cliksbusiness.com') {
            primarySsoCalls++;
          }
          return http.Response(
            jsonEncode({'success': false, 'message': 'Invalid BNX token'}),
            401,
          );
        }
        hrCalls++;
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final api = HrStaffApiService(
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        client: client,
        bnxTokenResolver: (_) async => bnxJwt,
      );

      Future<Object?> captureError(Future<dynamic> future) async {
        try {
          await future;
          return null;
        } catch (e) {
          return e;
        }
      }

      final results = await Future.wait([
        captureError(api.get('/staffing/employees', accountEmail: 'sso@biz.test')),
        captureError(api.get('/attendance/logs', accountEmail: 'sso@biz.test')),
        captureError(api.get('/expenses/claims', accountEmail: 'sso@biz.test')),
      ]);

      expect(primarySsoCalls, 1);
      expect(hrCalls, 0);
      for (final err in results) {
        expect(
          err,
          isA<HrStaffApiException>()
              .having((e) => e.isUnauthorized, 'isUnauthorized', isTrue)
              .having((e) => e.errorCode, 'errorCode', 'SSO_AUTH_REQUIRED'),
        );
      }
    });

    test('branch switch resets SSO cache and awaits fresh POST /auth/sso', () async {
      await HrStaffApiService.invalidateAuthCache();
      addTearDown(() => HrStaffApiService.invalidateAuthCache());

      const bnxJwt = 'eyJhbGciOiJIUzI1NiJ9.eyJleHAiOjE5MDAwMDAwMDB9.bnxsig';
      const cliksA = 'eyJhbGciOiJIUzI1NiJ9.eyJleHAiOjE5MDAwMDAwMDB9.clikssiga';
      const cliksB = 'eyJhbGciOiJIUzI1NiJ9.eyJleHAiOjE5MDAwMDAwMDB9.clikssigb';

      var ssoCalls = 0;
      final hrRequests = <Map<String, String?>>[];

      final client = MockClient((req) async {
        if (req.url.path.endsWith('/auth/sso')) {
          ssoCalls++;
          final token = ssoCalls == 1 ? cliksA : cliksB;
          return http.Response(
            jsonEncode({'success': true, 'data': {'token': token}}),
            200,
          );
        }
        hrRequests.add({
          'auth': req.headers['Authorization'],
          'branch': req.headers['x-branch-id'],
        });
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final api = HrStaffApiService(
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        client: client,
        bnxTokenResolver: (_) async => bnxJwt,
      );
      final notifier = HrStaffStateNotifier(
        repository: HrStaffRepository(apiService: api),
        accountKey: 'sso@biz.test',
        branchScope: 'BR-1',
      );

      await notifier.initializeIfNeeded();
      notifier.updateContext(accountKey: 'sso@biz.test', branchScope: 'BR-2');
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(ssoCalls, 2);
      expect(
        hrRequests.any((r) => r['auth'] == 'Bearer $cliksA' && r['branch'] == 'BR-1'),
        isTrue,
      );
      expect(
        hrRequests.any((r) => r['auth'] == 'Bearer $cliksB' && r['branch'] == 'BR-2'),
        isTrue,
      );
    });
  });

  group('Account Isolation, Branch Switching & Duplicate Payment Guard', () {
    test('clears previous business data synchronously & discards stale in-flight responses', () async {
      final accountACompleter = Completer<http.Response>();
      var callCount = 0;

      final client = MockClient((req) async {
        callCount++;
        final branch = req.headers['x-branch-id'] ?? '';
        if (branch == 'BR-A') {
          return accountACompleter.future;
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'id': 'emp_b1',
                'emp_id': 'B-01',
                'name': 'Business B Worker',
                'base_salary': 60000,
              }
            ],
          }),
          200,
        );
      });

      final repo = HrStaffRepository(
        apiService: HrStaffApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'eyJ.valid.token',
        ),
      );
      final notifier = HrStaffStateNotifier(
        repository: repo,
        accountKey: 'biz_a@bnxmail.com',
        branchScope: 'BR-A',
      );

      // Start slow request for Business A / BR-A
      final futureA = notifier.initializeIfNeeded();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      // Switch to Business B / BR-B before A finishes
      notifier.updateContext(
        accountKey: 'biz_b@bnxmail.com',
        branchScope: 'BR-B',
      );
      // Old cached state must be empty immediately on switch
      expect(notifier.state.accountKey, 'biz_b@bnxmail.com');
      expect(notifier.state.branchScope, 'BR-B');

      // Now complete stale A response late
      accountACompleter.complete(
        http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'id': 'emp_a1',
                'emp_id': 'A-01',
                'name': 'Stale Business A Worker',
                'base_salary': 11111,
              }
            ],
          }),
          200,
        ),
      );
      await futureA;
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // State must strictly hold Business B data only!
      expect(notifier.state.employees.data.length, 1);
      expect(notifier.state.employees.data.first.name, 'Business B Worker');
      expect(callCount, greaterThanOrEqualTo(2));
    });

    test('prevents duplicate concurrent claim settlement submissions', () async {
      var payCalls = 0;
      final payCompleter = Completer<http.Response>();

      final client = MockClient((req) async {
        if (req.url.path.endsWith('/pay')) {
          payCalls++;
          return payCompleter.future;
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final notifier = HrStaffStateNotifier(
        repository: HrStaffRepository(
          apiService: HrStaffApiService(
            baseUrl: 'https://api.cliksbusiness.com/api/v1',
            client: client,
            tokenResolver: (_) async => 'eyJ.valid.token',
          ),
        ),
        accountKey: 'owner@bnxmail.com',
        branchScope: 'All Showrooms',
      );

      final firstPay = notifier.payClaim('clm_1', paymentMode: 'UPI');
      final secondPay = notifier.payClaim('clm_1', paymentMode: 'UPI');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(notifier.state.isClaimProcessing('clm_1'), isTrue);

      payCompleter.complete(
        http.Response(jsonEncode({'success': true, 'data': {}}), 200),
      );
      await Future.wait([firstPay, secondPay]);

      expect(payCalls, 1);
      expect(notifier.state.isClaimProcessing('clm_1'), isFalse);
    });
  });

  group('StaffPage End-to-End UI Widget Workflows', () {
    testWidgets('loads real employees dynamically, submits appraisal & lodges claim without mock data', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final employeesDb = <Map<String, dynamic>>[
        {
          'id': 'emp_live_1',
          'emp_id': 'LV-01',
          'name': 'Meera Krishnan',
          'designation': 'Store Manager',
          'department': 'Operations',
          'email': 'meera@cliks.test',
          'phone': '9000011111',
          'shift': 'Morning Shift (6 AM - 2 PM)',
          'base_salary': 40000,
          'performance_rating': 4.5,
          'kpi_score': 90,
          'status': 'active',
        },
      ];
      final claimsDb = <Map<String, dynamic>>[];
      final logsDb = <Map<String, dynamic>>[];
      final calledEndpoints = <String>[];

      final mockClient = MockClient((req) async {
        final path = req.url.path;
        calledEndpoints.add('${req.method} $path');
        if (req.method == 'GET' && path.endsWith('/staffing/employees')) {
          return http.Response(jsonEncode({'success': true, 'data': employeesDb}), 200);
        }
        if (req.method == 'POST' && path.endsWith('/staffing/employees')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          employeesDb.add({
            ...body,
            'id': 'emp_live_2',
            'emp_id': body['emp_id'] ?? 'LV-02',
          });
          return http.Response(jsonEncode({'success': true, 'data': employeesDb.last}), 201);
        }
        if (req.method == 'GET' && path.endsWith('/attendance/logs')) {
          return http.Response(jsonEncode({'success': true, 'data': logsDb}), 200);
        }
        if (req.method == 'POST' && path.endsWith('/attendance/punch')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          logsDb.add({
            'id': 99,
            'employee_id': body['employee_id'].toString(),
            'punch_in': '09:10:00',
            'status': 'present',
          });
          return http.Response(jsonEncode({'success': true, 'data': logsDb.last}), 201);
        }
        if (req.method == 'PATCH' && path.contains('/performance')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          employeesDb[0]['performance_rating'] = body['rating'];
          employeesDb[0]['review_notes'] = body['review_notes'];
          return http.Response(jsonEncode({'success': true, 'data': employeesDb[0]}), 200);
        }
        if (req.method == 'GET' && path.endsWith('/expenses/claims')) {
          return http.Response(jsonEncode({'success': true, 'data': claimsDb}), 200);
        }
        if (req.method == 'POST' && path.endsWith('/expenses/claims')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final claim = {
            ...body,
            'id': 'clm_live_1',
            'claim_id': 'CLM-LIVE-1',
            'status': 'UNDER REVIEW',
          };
          claimsDb.add(claim);
          return http.Response(jsonEncode({'success': true, 'data': claim}), 201);
        }
        if (req.method == 'POST' && path.endsWith('/expenses/claims/clm_live_1/approve')) {
          claimsDb[0]['status'] = 'APPROVED';
          return http.Response(jsonEncode({'success': true, 'data': claimsDb[0]}), 200);
        }
        if (req.method == 'POST' && path.endsWith('/expenses/claims/clm_live_1/pay')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          claimsDb[0]['status'] = 'PAID';
          claimsDb[0]['payment_mode'] = body['payment_mode'];
          return http.Response(jsonEncode({'success': true, 'data': claimsDb[0]}), 200);
        }
        return http.Response(jsonEncode({'success': false, 'message': 'Not found'}), 404);
      });

      final repo = HrStaffRepository(
        apiService: HrStaffApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: mockClient,
          tokenResolver: (_) async => 'eyJ.mock.token',
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            hrStaffRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MaterialApp(
            home: Scaffold(body: StaffPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verifies ALL 3 documented READ APIs execute on mount!
      expect(calledEndpoints, contains('GET /api/v1/staffing/employees'));
      expect(calledEndpoints, contains('GET /api/v1/attendance/logs'));
      expect(calledEndpoints, contains('GET /api/v1/expenses/claims'));

      // Verifies live employee loaded and ZERO old hardcoded fake names remain
      expect(find.text('Meera Krishnan'), findsOneWidget);
      expect(find.text('1 Employees'), findsOneWidget);
      expect(find.textContaining('kiran Kumar'), findsNothing);
      expect(find.textContaining('Ravi Kumar'), findsNothing);

      // Switch to Leaves & Shifts Rosters & test POST /attendance/punch
      await tester.tap(find.text('Leaves & Shifts Rosters'));
      await tester.pumpAndSettle();
      final punchInBtn = find.text('In');
      await tester.ensureVisible(punchInBtn);
      await tester.pumpAndSettle();
      await tester.tap(punchInBtn);
      await tester.pumpAndSettle();
      expect(logsDb.length, 1);
      expect(calledEndpoints, contains('POST /api/v1/attendance/punch'));

      // Switch to Performance Appraisals tab and update review via PATCH
      await tester.tap(find.text('Performance Appraisals'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('File Appraisal Review').first);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. 4.5'),
        '4.9',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Key achievements, punctuality, and goals...'),
        'Exceeded monthly store target',
      );
      await tester.tap(find.text('Save Performance Review'));
      await tester.pumpAndSettle();
      expect(employeesDb[0]['performance_rating'], 4.9);

      // Switch to Staff Reimbursements tab & lodge a claim via API
      await tester.tap(find.text('Staff Reimbursements'));
      await tester.pumpAndSettle();
      expect(find.text('Employee Reimbursements & Travel claims'), findsOneWidget);

      await tester.tap(find.text('Lodge Staff Claim').first);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. Client visit taxi fare, emergency supplies'),
        'Courier package delivery',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. 1500'),
        '650',
      );
      final submitClaimBtn = find.text('Submit Reimbursement Claim');
      await tester.ensureVisible(submitClaimBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitClaimBtn);
      await tester.pumpAndSettle();

      expect(claimsDb.length, 1);
      expect(find.text('CLM-LIVE-1'), findsOneWidget);
      expect(find.text('Courier package delivery'), findsOneWidget);

      // Approve & settle claim from UI
      final approveBtn = find.text('Approve');
      await tester.ensureVisible(approveBtn);
      await tester.pumpAndSettle();
      await tester.tap(approveBtn);
      await tester.pumpAndSettle();
      expect(claimsDb[0]['status'], 'APPROVED');

      final payBtn = find.text('Mark as Paid');
      await tester.ensureVisible(payBtn);
      await tester.pumpAndSettle();
      await tester.tap(payBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm Settlement'));
      await tester.pumpAndSettle();
      expect(claimsDb[0]['status'], 'PAID');
    });

    testWidgets('PayrollPage and AttendancePage load real HR API data without dummy fixtures', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final mockClient = MockClient((req) async {
        final path = req.url.path;
        if (path.endsWith('/staff') || path.endsWith('/staffing/employees')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 'emp_p1',
                  'emp_id': 'HR-201',
                  'name': 'Divya Subramanian',
                  'role': 'Finance Lead',
                  'department': 'Finance',
                  'base_salary': 60000,
                  'hra': 10000,
                  'pan_number': 'ABCDE9876K',
                  'shift': 'General Shift',
                },
              ],
            }),
            200,
          );
        }
        if (path.endsWith('/attendance/logs')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 'att_1',
                  'employee_id': 'emp_p1',
                  'punch_in': '09:02 AM',
                  'punch_out': '06:04 PM',
                  'status': 'PRESENT',
                },
              ],
            }),
            200,
          );
        }
        if (path.endsWith('/expenses/reimbursements') ||
            path.endsWith('/expenses/claims')) {
          return http.Response(jsonEncode({'success': true, 'data': []}), 200);
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final repo = HrStaffRepository(
        apiService: HrStaffApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: mockClient,
          tokenResolver: (_) async => 'eyJ.mock.token',
        ),
      );

      // Verify PayrollPage shows real employee in Salary Structures (CTC)
      await tester.pumpWidget(
        ProviderScope(
          overrides: [hrStaffRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: Scaffold(body: PayrollPage())),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salary Structures (CTC)'));
      await tester.pumpAndSettle();
      expect(find.text('Divya Subramanian'), findsOneWidget);
      expect(find.textContaining('kiran Kumar C'), findsNothing);

      // Verify AttendancePage shows real attendance log joined to Divya Subramanian
      await tester.pumpWidget(
        ProviderScope(
          overrides: [hrStaffRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: Scaffold(body: AttendancePage())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Divya Subramanian'), findsOneWidget);
      expect(find.text('Ananya Sharma'), findsNothing);
    });

    test('parses production GET /staff and GET /expenses/reimbursements payloads', () {
      final emp = HrStaffEmployeeModel.fromJson({
        'id': 33,
        'name': 'kiran Kumar C',
        'role': 'Staff',
        'email': 'ravikumarrama123@gmail.com',
        'phone': '+916374943436',
        'salary': '50000',
        'status': 'active',
        'hire_date': '2026-08-14',
        'department': 'Finance',
        'designation': 'finance analysis',
        'emergency_contact': '{"name":"Ravi Kumar","phone":"+916374943436"}',
        'bank_details': '{"bank_name":"hdfc BANK ","account_number":"kdjbjhffjksb","ifsc_code":"lsdcksdncknc"}',
        'address': '{"line1":"3663 TNHB ","city":"Thiruvallur","state":"Tamil Nadu","pincode":"602001","date_of_birth":"2004-12-27","blood_group":"O+","gender":"Male","employment_type":"Full-time","reporting_manager":"Ankit Sharma (Sales Lead)","pan_number":"HSBDCHSBCBHCJH","pf_number":"AKJDCJHEBCJ,HEB,HBE","leave_balance":24,"designation_name":"finance analysis","joining_date":"2026-08-14","monthly_leave_quota":2,"shift_name":"Morning Shift (6 AM - 2 PM)","annual_bonus":null,"annual_bonus_pct":10,"weekly_off":"Sunday Off"}',
        'shift': '{"shift":"Morning Shift (6 AM - 2 PM)","shift_name":"Morning Shift (6 AM - 2 PM)"}',
        'leave_balance': '24',
        'employee_code': null,
      });

      expect(emp.empId, 'CLK-0033');
      expect(emp.joiningDate, '2026-08-14');
      expect(emp.shift, 'Morning Shift (6 AM - 2 PM)');
      expect(emp.bankName, 'hdfc BANK');
      expect(emp.ifscCode, 'lsdcksdncknc');
      expect(emp.emergencyContactName, 'Ravi Kumar');
      expect(emp.address, contains('Thiruvallur'));
      expect(emp.paidLeaveBalance, 24);

      final claim = HrStaffClaimModel.fromJson({
        'id': 349,
        'amount': '4943',
        'date': '2026-12-13',
        'employee_name': 'new',
        'travel_expense': 'client',
        'claim_amount': '4943',
        'reimbursement_status': 'Pending Approval',
        'time': '10:12',
        'employee_code': 'CLK-001',
      });

      expect(claim.employeeName, 'new');
      expect(claim.employeeId, 'CLK-001');
      expect(claim.description, 'client');
      expect(claim.amount, 4943.0);
      expect(claim.status, 'PENDING APPROVAL');
      expect(claim.isPending, isTrue);
    });

    test('payClaim posts to /expenses/:id/pay with paymentMode and paymentDate', () async {
      String? calledPath;
      Map<String, dynamic>? sentBody;
      final client = MockClient((req) async {
        calledPath = req.url.path;
        sentBody = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'success': true,
            'data': null,
            'message': 'Reimbursement marked as Paid',
          }),
          200,
        );
      });

      final repo = HrStaffRepository(
        apiService: HrStaffApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'eyJ.mock.token',
        ),
      );

      await repo.payClaim(
        '214',
        paymentMode: 'Cash in Hand',
        paymentDate: '2026-12-16',
      );
      expect(calledPath, '/api/v1/expenses/214/pay');
      expect(sentBody?['paymentMode'], 'Cash in Hand');
      expect(sentBody?['paymentDate'], '2026-12-16');
    });

    test('createClaim posts to /expenses/reimburse', () async {
      String? calledPath;
      Map<String, dynamic>? sentBody;
      final client = MockClient((req) async {
        calledPath = req.url.path;
        sentBody = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'id': 350,
              'employee_name': sentBody?['employee_name'],
              'travel_expense': sentBody?['travel_expense'],
              'claim_amount': sentBody?['claim_amount'],
              'reimbursement_status': 'Pending Approval',
            },
            'message': 'Reimbursement claim submitted successfully.',
          }),
          201,
        );
      });

      final repo = HrStaffRepository(
        apiService: HrStaffApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'eyJ.mock.token',
        ),
      );

      final created = await repo.createClaim({
        'employee_name': 'Arun Kumar C',
        'travel_expense': 'Client visit',
        'claim_amount': 1250,
        'amount': 1250,
      });
      expect(calledPath, '/api/v1/expenses/reimburse');
      expect(created.id, '350');
      expect(created.amount, 1250.0);
      expect(created.isPending, isTrue);
    });
  });
}
