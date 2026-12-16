import 'dart:async';
import 'dart:convert';

import 'package:clicks_business_frontend/features/billing/hr_payroll/models/hr_payroll_models.dart';
import 'package:clicks_business_frontend/features/billing/hr_payroll/providers/hr_payroll_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/hr_payroll/repositories/hr_payroll_repository.dart';
import 'package:clicks_business_frontend/features/billing/hr_staff/providers/hr_staff_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/hr_staff/repositories/hr_staff_repository.dart';
import 'package:clicks_business_frontend/features/billing/hr_staff/services/hr_staff_api_service.dart';
import 'package:clicks_business_frontend/features/billing/pages/payroll_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('HR Payroll Models & Security Masking', () {
    test('parses documented GET /payroll payload and masks bank account', () {
      final record = HrPayrollRecord.fromJson({
        'id': 201,
        'employee_id': 14,
        'employee_name': 'Arun Kumar',
        'month': '2026-12',
        'base_salary': 25000,
        'bonus': 2000,
        'deductions': 500,
        'net_pay': 26500,
        'status': 'pending',
        'bank_account': '123456789012',
      });

      expect(record.id, '201');
      expect(record.employeeId, '14');
      expect(record.employeeName, 'Arun Kumar');
      expect(record.month, '2026-12');
      expect(record.baseSalary, 25000);
      expect(record.bonus, 2000);
      expect(record.totalDeductions, 500);
      expect(record.netPay, 26500);
      expect(record.isPaid, isFalse);
      expect(record.maskedBankAccount, 'XXXX-9012');
      expect(record.maskedBankAccount.contains('12345678'), isFalse);
      expect(record.hasPayslip, isFalse);
    });
  });

  group('HR Payroll API Repository Integration', () {
    test('executes all 7 documented payroll endpoints with JWT & x-branch-id', () async {
      final seenHeaders = <Map<String, String?>>[];
      final seenRequests = <String>[];

      final client = MockClient((req) async {
        seenHeaders.add({
          'auth': req.headers['Authorization'],
          'branch': req.headers['x-branch-id'],
        });
        seenRequests.add('${req.method} ${req.url.path}${req.url.hasQuery ? '?${req.url.query}' : ''}');

        if (req.method == 'GET' && req.url.path.endsWith('/payroll')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 201,
                  'employee_id': 14,
                  'employee_name': 'Arun Kumar',
                  'month': '2026-12',
                  'base_salary': 25000,
                  'bonus': 2000,
                  'deductions': 500,
                  'net_pay': 26500,
                  'status': 'pending',
                },
              ],
            }),
            200,
          );
        }

        if (req.method == 'POST' && req.url.path.endsWith('/payroll/process')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['month'], '2026-12');
          expect(body['employee_ids'], [14, 15]);
          expect(body['include_attendance'], isTrue);
          return http.Response(
            jsonEncode({
              'success': true,
              'processed_count': 2,
              'data': [
                {
                  'id': 201,
                  'employee_id': 14,
                  'employee_name': 'Arun Kumar',
                  'month': '2026-12',
                  'base_salary': 25000,
                  'bonus': 2000,
                  'deductions': 500,
                  'net_pay': 26500,
                  'status': 'pending',
                },
                {
                  'id': 202,
                  'employee_id': 15,
                  'employee_name': 'Divya S',
                  'month': '2026-12',
                  'base_salary': 30000,
                  'bonus': 0,
                  'deductions': 0,
                  'net_pay': 30000,
                  'status': 'pending',
                },
              ],
            }),
            200,
          );
        }

        if (req.method == 'POST' && req.url.path.endsWith('/payroll/201/release')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['payment_mode'], 'Bank Transfer');
          expect(body['payment_date'], '2026-12-14');
          expect(body['reference_no'], 'NEFT998877');
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'id': 201, 'status': 'paid'},
            }),
            200,
          );
        }

        if (req.method == 'PUT' && req.url.path.endsWith('/payroll/201')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['bonus'], 3000);
          expect(body['deductions'], 500);
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 201,
                'employee_id': 14,
                'employee_name': 'Arun Kumar',
                'month': '2026-12',
                'base_salary': 25000,
                'bonus': 3000,
                'deductions': 500,
                'net_pay': 27500,
                'status': 'pending',
              },
            }),
            200,
          );
        }

        if (req.method == 'DELETE' && req.url.path.endsWith('/payroll/201')) {
          return http.Response(
            jsonEncode({'success': true, 'message': 'Payroll record deleted'}),
            200,
          );
        }

        if (req.method == 'POST' && req.url.path.endsWith('/payroll/advances')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['employee_id'], 14);
          expect(body['amount'], 5000);
          expect(body['reason'], 'Medical emergency');
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'id': 31, 'amount': 5000},
            }),
            201,
          );
        }

        if (req.method == 'POST' && req.url.path.endsWith('/payroll/loans')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['employee_id'], 14);
          expect(body['amount'], 20000);
          expect(body['emi_months'], 4);
          expect(body['interest_rate'], 0);
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'id': 12, 'amount': 20000, 'emi_amount': 5000},
            }),
            201,
          );
        }

        return http.Response(jsonEncode({'success': false, 'message': 'Not found'}), 404);
      });

      final api = HrStaffApiService(
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        client: client,
        tokenResolver: (_) async => 'eyJ.payroll.jwt',
      );
      final repo = HrPayrollRepository(apiService: api);

      final list = await repo.getPayroll(month: '2026-12', branchId: 'BR-7');
      expect(list.length, 1);
      expect(list.first.employeeName, 'Arun Kumar');

      final processed = await repo.processPayroll(
        month: '2026-12',
        employeeIds: ['14', '15'],
        includeAttendance: true,
        branchId: 'BR-7',
      );
      expect(processed.processedCount, 2);

      final released = await repo.releaseSalary(
        payrollId: '201',
        paymentMode: 'Bank Transfer',
        paymentDate: '2026-12-14',
        referenceNo: 'NEFT998877',
        branchId: 'BR-7',
      );
      expect(released.isPaid, isTrue);

      final updated = await repo.updatePayroll(
        payrollId: '201',
        bonus: 3000,
        deductions: 500,
        branchId: 'BR-7',
      );
      expect(updated.bonus, 3000);
      expect(updated.netPay, 27500);

      await repo.deletePayroll(payrollId: '201', branchId: 'BR-7');

      final adv = await repo.createAdvance(
        employeeId: '14',
        employeeName: 'Arun Kumar',
        amount: 5000,
        reason: 'Medical emergency',
        branchId: 'BR-7',
      );
      expect(adv.id, '31');
      expect(adv.amount, 5000);

      final loan = await repo.createLoan(
        employeeId: '14',
        employeeName: 'Arun Kumar',
        amount: 20000,
        emiMonths: 4,
        interestRate: 0,
        branchId: 'BR-7',
      );
      expect(loan.id, '12');
      expect(loan.emiAmount, 5000);

      final optionalLoans = await repo.getLoans(branchId: 'BR-7');
      expect(optionalLoans.endpointUnavailable, isTrue);

      expect(
        seenHeaders.every(
          (h) => h['auth'] == 'Bearer eyJ.payroll.jwt' && h['branch'] == 'BR-7',
        ),
        isTrue,
      );
      expect(seenRequests, contains('GET /api/v1/payroll?branch_id=BR-7&month=2026-12'));
    });
  });

  group('Account Isolation, Branch Switching & Business Rules', () {
    test('clears previous account payroll data and discards stale responses on switch', () async {
      final accountACompleter = Completer<http.Response>();

      final client = MockClient((req) async {
        final branch = req.headers['x-branch-id'] ?? '';
        if (branch == 'BR-A') {
          return accountACompleter.future;
        }
        if (req.url.path.endsWith('/payroll')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 301,
                  'employee_id': 21,
                  'employee_name': 'Branch B Staff',
                  'month': '2026-12',
                  'base_salary': 40000,
                  'bonus': 0,
                  'deductions': 0,
                  'net_pay': 40000,
                  'status': 'paid',
                },
              ],
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': false, 'message': 'Not found'}), 404);
      });

      final repo = HrPayrollRepository(
        apiService: HrStaffApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'eyJ.test.token',
        ),
      );

      final notifier = HrPayrollStateNotifier(
        repository: repo,
        accountKey: 'a@biz.test',
        branchScope: 'BR-A',
      );

      final futureA = notifier.initializeIfNeeded();
      notifier.updateContext(accountKey: 'b@biz.test', branchScope: 'BR-B');
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(notifier.state.accountKey, 'b@biz.test');
      expect(notifier.state.register.data.length, 1);
      expect(notifier.state.register.data.first.employeeName, 'Branch B Staff');

      accountACompleter.complete(
        http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'id': 101,
                'employee_id': 1,
                'employee_name': 'Stale Account A Staff',
                'month': '2026-12',
                'base_salary': 10000,
                'net_pay': 10000,
                'status': 'pending',
              },
            ],
          }),
          200,
        ),
      );
      await futureA;

      expect(notifier.state.register.data.length, 1);
      expect(notifier.state.register.data.first.employeeName, 'Branch B Staff');
    });

    test('blocks duplicate salary release and editing/deleting paid payroll', () async {
      final client = MockClient((req) async => http.Response(jsonEncode({'success': true, 'data': []}), 200));
      final repo = HrPayrollRepository(
        apiService: HrStaffApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'eyJ.test.token',
        ),
      );
      final notifier = HrPayrollStateNotifier(repository: repo);

      final paidRecord = HrPayrollRecord.fromJson({
        'id': 201,
        'employee_id': 14,
        'employee_name': 'Arun Kumar',
        'month': '2026-12',
        'base_salary': 25000,
        'net_pay': 25000,
        'status': 'paid',
      });

      await expectLater(
        () => notifier.releaseSalary(
          record: paidRecord,
          paymentMode: 'Bank Transfer',
          paymentDate: '2026-12-14',
          referenceNo: 'REF1',
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        () => notifier.updatePayroll(record: paidRecord, bonus: 1000),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        () => notifier.deletePayroll(paidRecord),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('PayrollPage End-to-End Widget Rendering & Responsive Layouts', () {
    testWidgets('renders real backend payroll, structures, compliance, loans & advances without overflow on desktop and mobile', (tester) async {
      final client = MockClient((req) async {
        final p = req.url.path;
        if (p.endsWith('/staff') || p.endsWith('/staffing/employees')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': '14',
                  'emp_id': 'CLK-014',
                  'name': 'Arun Kumar',
                  'base_salary': 25000,
                  'hra': 5000,
                  'bonus': 2000,
                  'pan_number': 'ABCDE1234F',
                  'pf_number': 'UAN100200300',
                  'esi_number': '',
                },
              ],
            }),
            200,
          );
        }
        if (p.endsWith('/payroll')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 201,
                  'employee_id': 14,
                  'employee_name': 'Arun Kumar',
                  'month': '2026-12',
                  'base_salary': 25000,
                  'bonus': 2000,
                  'deductions': 500,
                  'net_pay': 26500,
                  'status': 'pending',
                },
              ],
            }),
            200,
          );
        }
        if (p.endsWith('/payroll/loans') || p.endsWith('/payroll/advances')) {
          return http.Response(jsonEncode({'success': true, 'data': []}), 200);
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final api = HrStaffApiService(
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        client: client,
        tokenResolver: (_) async => 'eyJ.widget.token',
      );
      final staffRepo = HrStaffRepository(apiService: api);
      final payrollRepo = HrPayrollRepository(apiService: api);

      // Desktop size
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            hrStaffRepositoryProvider.overrideWithValue(staffRepo),
            hrPayrollRepositoryProvider.overrideWithValue(payrollRepo),
          ],
          child: const MaterialApp(home: PayrollPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Workforce Payroll Engine'), findsOneWidget);
      expect(find.text('Arun Kumar'), findsOneWidget);
      expect(find.text('₹26,500'), findsWidgets);
      expect(find.text('Ravi Kumar'), findsNothing);

      await tester.tap(find.text('Salary Structures (CTC)'));
      await tester.pumpAndSettle();
      expect(find.text('Compensation Breakdown Structure (Annual CTC)'), findsOneWidget);
      expect(find.text('Arun Kumar'), findsOneWidget);

      await tester.ensureVisible(find.text('Compliance (PF / ESI / PAN)'));
      await tester.tap(find.text('Compliance (PF / ESI / PAN)'));
      await tester.pumpAndSettle();
      expect(find.text('Statutory EPF, ESI, PAN Compliance Identifiers'), findsOneWidget);
      expect(find.text('Not provided'), findsWidgets);
      expect(find.text('₹3,000 (Auto EPF 12%)'), findsOneWidget);

      await tester.ensureVisible(find.text('Employee Loans'));
      await tester.tap(find.text('Employee Loans'));
      await tester.pumpAndSettle();
      expect(find.text('No active employee loans found.'), findsOneWidget);

      await tester.ensureVisible(find.text('Salary Advances'));
      await tester.tap(find.text('Salary Advances'));
      await tester.pumpAndSettle();
      expect(find.text('No salary advances found.'), findsOneWidget);

      // Mobile size overflow check
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpAndSettle();
      expect(find.text('Workforce Payroll Engine'), findsOneWidget);
    });

    test('parses production GET /payroll pf_deduction, esi_deduction, loans_data, and advances_data', () async {
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/payroll')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 55,
                  'employee_id': 32,
                  'amount': '65500',
                  'month': 'November 2026',
                  'status': 'paid',
                  'employee_name': 'Ravi Kumar',
                  'hra_amount': '5000',
                  'special_allowance': '2000',
                  'bonus_amount': '0',
                  'overtime_pay': '1000',
                  'pf_deduction': '8400',
                  'esi_deduction': '400',
                  'tds_deduction': '3500',
                  'professional_tax': '200',
                  'basic_salary': '70000',
                  'bank_name': 'hdfc BANK ',
                  'account_number': 'kdjbjhffjksb',
                  'payslip_number': 'PSN-2026-529',
                  'pan_number': 'HSBDCHSBCBHCJH',
                  'uan_number': 'AKJDCJHEBCJ,HEB,HBE',
                  'esi_number': '3122334455009',
                  'loans_data': '{"employee_name":"Ravi Kumar","loan_amount":100000,"emi_amount":1000,"remaining_balance":100000,"deduction_months":100}',
                  'advances_data': '{"employee_name":"Ravi Kumar","advance_amount":8203420934,"reason":"medical emergency ","recovery_month":"Immediate (Next Payroll)","disbursal_date":"2026-11-06","status":"Disbursed"}',
                },
              ],
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final repo = HrPayrollRepository(
        apiService: HrStaffApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'eyJ.mock.token',
        ),
      );
      final notifier = HrPayrollStateNotifier(
        repository: repo,
        accountKey: 'ravi@biz.test',
        branchScope: 'All Showrooms',
      );
      await notifier.loadPayroll();

      final s = notifier.state;
      expect(s.register.data.length, 1);
      final rec = s.register.data.first;
      expect(rec.payslipRef, 'PSN-2026-529');
      expect(rec.baseSalary, 70000.0);
      expect(rec.otherEarnings, 8000.0);
      expect(rec.epf, 8400.0);
      expect(rec.esi, 400.0);
      expect(rec.tds, 3500.0);
      expect(rec.professionalTax, 200.0);
      expect(rec.netPay, 65500.0);
      expect(s.totalCompliancePfEsi, 8800.0);
      expect(s.loans.data.length, 1);
      expect(s.totalLoansOutstanding, 100000.0);
      expect(s.advances.data.length, 1);
      expect(s.totalAdvancesDisbursed, 8203420934.0);
    });
  });
}
