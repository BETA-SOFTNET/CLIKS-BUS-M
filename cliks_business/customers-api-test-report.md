# Books → Sales → Customers — End-to-End API Integration & Test Report

## 1. Scope & Architecture
- **Target Module:** Books → Sales → Customers (`/sales/customers` / `CustomersPage`)
- **Files Created:**
  - `lib/features/billing/customers/models/customer_models.dart`
  - `lib/features/billing/customers/services/customer_api_service.dart`
  - `lib/features/billing/customers/repositories/customer_repository.dart`
  - `lib/features/billing/customers/providers/customers_state_provider.dart`
  - `lib/features/billing/customers/widgets/customer_ledger_dialog.dart`
  - `lib/features/billing/customers/widgets/customer_monthly_bill_dialog.dart`
  - `lib/features/billing/customers/widgets/customer_record_payment_dialog.dart`
  - `test/customers_integration_test.dart`
- **Files Modified:**
  - `lib/features/billing/pages/customers_page.dart`
  - `lib/features/billing/widgets/customer_registration_dialog.dart`
  - `test/dashboard_accounting_pages_test.dart` (mock `customersRepositoryProvider` override)
  - `test/sales_purchase_mobile_card_test.dart` (`ProviderScope` + mock `customersRepositoryProvider` override)

## 2. API Endpoints Integrated
| Endpoint | Purpose | Verification Status |
| :--- | :--- | :--- |
| `GET /crm/customers?branch_id=&search=&page=1&limit=50` | Paginated customer directory + full-dataset KPI aggregation | Verified (MockClient multi-page + branch header/query) |
| `POST /crm/customers` | New Customer Registration modal submission | Verified |
| `PUT /crm/customers/:id` | Edit Customer Profile modal submission | Verified |
| `DELETE /crm/customers/:id` | Delete customer with confirmation dialog | Verified |
| `GET /crm/customers/:id/ledger?from_date=&to_date=` | Statement of Account, opening balance, debit/credit, running balance | Verified |
| `POST /crm/customers/:id/payments` | Record Payment In / Payment Out + refresh customer, ledger & reports | Verified |
| `POST /compliance/verify-gstin` | GSTIN verification in Customer Registration/Edit dialog (Active vs Cancelled/Inactive handling) | Verified |
| `GET /loyalty/customers` (Read-only) | Enriches loyalty points strictly by `customer_id` | Verified |
| `GET /billing/invoices` (Read-only) | Derives Monthly Consolidated Bills, Aging Buckets (`0-15`, `16-30`, `31+` days), Collection Efficiency %, and Top Customer Sales Contribution | Verified |

## 3. Hardcoded Data Removed
- Removed all 5 static `_CustomerRecord` entries (`vincent1182003`, `NIIT400`, `sanjay123`, `Varshini`, `Ravi kumar`).
- Removed hardcoded `₹0` / `0%` KPI cards and aging pills.
- Removed hardcoded `Top Customer Sales Contribution` rows (`₹5,90,06,15,376`, etc.).
- Removed local-only customer list insertion (`_customers.insert(0, ...)`).

## 4. Account & Branch Isolation
- `CustomersStateNotifier` listens to `activeAccountProvider` and `selectedShowroomScopeProvider`.
- Switching accounts or branches increments `_generation`, clears cached `customers`, `invoices`, and `ledgersByCustomer` immediately, and reloads using the active account's JWT and `CustomerApiService.sanitizeBranchId(...)`.

## 5. Automated Verification Results
- `flutter analyze` on all Customers source & test files: **0 issues**
- `test/customers_integration_test.dart`:
  - Paginated `GET /crm/customers`, strict `customer_id` Loyalty join, and full-dataset CSV export: **PASS**
  - CRUD (`POST`, `PUT`, `DELETE`), `GET /ledger` with date filters, `POST /payments`, and `POST /compliance/verify-gstin` (active & cancelled): **PASS**
  - Account & branch switching isolation: **PASS**
  - Desktop (`1280x900`) & Mobile (`360x800`) widget rendering, search/filter, Ledger modal, Monthly Bill modal, and Aging & Collection Reports with zero overflow: **PASS**
- Existing regression tests (`dashboard_accounting_pages_test.dart`, `sales_purchase_mobile_card_test.dart`, `books_section_overflow_test.dart` for `CustomersPage`): **PASS**
