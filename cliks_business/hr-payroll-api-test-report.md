# HR Payroll API Integration & Test Report (`Books → HR → Payroll`)

## A. Overall Summary

| Metric | Actual Result |
|---|---|
| Documented API endpoints (`books_hr_api_documentation.md`) | 7 |
| Optional/undocumented endpoints probed cleanly (404-guarded) | 4 (`GET /payroll/loans`, `GET /payroll/advances`, `DELETE /payroll/loans/:id`, `DELETE /payroll/advances/:id`) |
| New backend APIs implemented (frontend repo only) | 0 (backend repo is external) |
| Documented Payroll APIs tested (mocked HTTP integration) | 7 / 7 |
| Automated tests passed (`hr_payroll_integration_test.dart` + `hr_staff_integration_test.dart`) | 22 / 22 (5 Payroll + 17 Staff regression) |
| Failed | 0 |
| `flutter analyze` issues | 0 |

---

## B. API-Wise Testing & Integration

| Method | Endpoint | Purpose | Integration & Test Result |
|---|---|---|---|
| `GET` | `/payroll?month=YYYY-MM` | List monthly payroll records | Integrated in `HrPayrollRepository.getPayroll` and `HrPayrollStateNotifier.loadPayroll`. Tested with `month=2026-12` and `x-branch-id`. |
| `POST` | `/payroll/process` | Process monthly payroll (`month`, `employee_ids`, `include_attendance`) | Integrated in `HrPayrollRepository.processPayroll` and `_ProcessMonthlyPayrollDialog`. Parses `processed_count` & `data`, then refreshes register. |
| `POST` | `/payroll/:id/release` | Release salary (`payment_mode`, `payment_date`, `reference_no`) | Integrated in `HrPayrollRepository.releaseSalary` and `_ReleaseSalaryDialog`. Prevents duplicate release when `status == 'paid'`. |
| `PUT` | `/payroll/:id` | Update payroll (`bonus`, `deductions`) | Integrated in `HrPayrollRepository.updatePayroll` and `_EditPayslipDialog`. Blocks editing `paid` payroll records. |
| `DELETE` | `/payroll/:id` | Delete pending payroll record | Integrated in `HrPayrollRepository.deletePayroll`. Blocks deleting `paid` payroll records. |
| `POST` | `/payroll/loans` | Allocate employee loan (`employee_id`, `amount`, `emi_months`, `interest_rate`) | Integrated in `HrPayrollRepository.createLoan` and `_GrantEmployeeLoanDialog`. |
| `POST` | `/payroll/advances` | Disburse salary advance (`employee_id`, `amount`, `reason`) | Integrated in `HrPayrollRepository.createAdvance` and `_DisburseSalaryAdvanceDialog`. |

---

## C. Workflow Coverage

1. **Monthly Payroll Register**: Dynamic month filter (`All Months (Show All)` or `YYYY-MM`), search by employee/ID/payslip ref/bank, loading indicator, error banner with `Retry`, and empty state (`No payroll records found for this selected month.`).
2. **Process Monthly Payroll**: Populates base salary, HRA, and bonus from live `HrStaffEmployeeModel` records; requires explicit employee selection; sends `month`, `employee_ids`, `include_attendance`.
3. **Salary Release / Update / Delete**: `_PayslipDetailsDialog` exposes `Release`, `Edit`, and `Delete` only for non-paid records; masks bank account numbers (`XXXX-9012`).
4. **Salary Structures & Statutory Compliance**: Derived strictly from live `HrStaffEmployeeModel` and fetched `HrPayrollRecord` entries; displays `Not provided` / `—` / `Not filed` instead of hardcoded PAN/UAN/PT values.
5. **Account & Branch Isolation**: `HrPayrollStateNotifier.updateContext` clears previous payroll, loan, and advance state synchronously on account/branch change and discards stale in-flight responses via `generation` checks.

---

## D. Backend Gaps Observed (External Backend)

The following endpoints are **not** listed in `books_hr_api_documentation.md` (lines 87–155). The Flutter client probes them with `404` fallback so the UI degrades cleanly without crashing:
- `GET /payroll/loans` & `DELETE /payroll/loans/:id` (loan listing & deletion)
- `GET /payroll/advances` & `DELETE /payroll/advances/:id` (advance listing & deletion)
- Dedicated endpoints for `GET /payroll/salary-structures`, `GET /payroll/compliance`, and PDF payslip generation (`POST /payroll/:id/payslip/generate`, `GET /payroll/:id/payslip`)

---

## E. Files Changed

- **Created**:
  - `lib/features/billing/hr_payroll/models/hr_payroll_models.dart` — Backend payroll, loan, and advance models + bank account masking.
  - `lib/features/billing/hr_payroll/repositories/hr_payroll_repository.dart` — Payroll API repository reusing `HrStaffApiService` (JWT, SSO gate, `x-branch-id`).
  - `lib/features/billing/hr_payroll/providers/hr_payroll_state_provider.dart` — Account- and branch-aware Riverpod state management for Payroll.
  - `test/hr_payroll_integration_test.dart` — Unit, API repository, isolation/business-rule, and desktop/mobile widget tests.
  - `hr-payroll-api-test-report.md` — This verification report.
- **Modified**:
  - `lib/features/billing/pages/payroll_page.dart` — Removed all hardcoded payroll/compliance/employee values, connected all 5 tabs and modals to `hrPayrollStateProvider`, added `_ReleaseSalaryDialog`, and fixed `_buildSortableHeader` flex overflow.
- **Confirmed Unmodified**:
  - `lib/features/billing/pages/staff_page.dart`, `lib/features/billing/pages/attendance_page.dart`, and all non-Payroll modules were left untouched.
