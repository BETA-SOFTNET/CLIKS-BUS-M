# Books → Sales → Sales Orders API Integration & Verification Report

**Module Scope:** `Books → Sales → Sales Orders` (`/sales/orders`, `OrdersPage`, `NewSalesOrderPage`)  
**API Base URL:** `https://api.cliksbusiness.com/api/v1` (configurable via `CLIKS_BOOKS_API_URL`)  
**API Reference:** `books_API_Documentation/books_sales_API_documentation.md`  

---

## 1. Endpoints Tested & Integrated

| Method | Endpoint | Purpose | Auth & Branch Headers | Status |
| :--- | :--- | :--- | :--- | :--- |
| `GET` | `/orders` | List sales orders with optional `branch_id`, `status`, `search` query params | `Bearer <JWT>`, optional `x-branch-id` | Integrated & Verified |
| `POST` | `/orders` | Create new sales order with line items & GST totals | `Bearer <JWT>`, optional `x-branch-id` | Integrated & Verified |
| `PUT` | `/orders/:id` | Update existing sales order details, schedule, status & items | `Bearer <JWT>`, optional `x-branch-id` | Integrated & Verified |
| `DELETE` | `/orders/:id` | Delete an existing sales order | `Bearer <JWT>`, optional `x-branch-id` | Integrated & Verified |
| `POST` | `/orders/:id/convert-to-invoice` | Convert eligible sales order into a live sales invoice | `Bearer <JWT>`, optional `x-branch-id` | Integrated & Verified |
| `GET` | `/crm/customers` | Read-only customer dropdown population for New/Edit Sales Order | `Bearer <JWT>`, optional `x-branch-id` | Integrated & Verified |
| `GET` | `/products` (with `/inventory` 404 fallback) | Read-only product catalog dropdown population for line items | `Bearer <JWT>`, optional `x-branch-id` | Integrated & Verified |

> **Live Route Verification:** Unauthenticated probes against `https://api.cliksbusiness.com/api/v1` for `GET /orders`, `POST /orders`, `PUT /orders/101`, `DELETE /orders/101`, `POST /orders/101/convert-to-invoice`, `GET /crm/customers`, `GET /products`, `GET /inventory`, and `GET /billing/invoices` all returned `HTTP 401`, confirming active backend route registration and JWT enforcement.

---

## 2. Hardcoded Data & Broken Workflows Removed

- **`OrdersPage` (`lib/features/billing/pages/orders_page.dart`)**:
  - Removed hardcoded `'₹0'` and `'0'` KPI cards (`Pending Value`, `Active Orders`, `Confirmed`, `Completed`).
  - Replaced static empty order table / list stub with live API-backed Desktop table & Mobile card layouts connected to `salesOrdersStateProvider`.
  - Wired non-functional Search input, Date Range picker (`showDateRangePicker`), and Status filter dropdown (`All`, `Pending`, `Confirmed`, `Processing`, `Shipped`, `Delivered`, `Converted`, `Cancelled`).
  - Wired row/card actions for **Edit** (`PUT /orders/:id`), **Delete** (`DELETE /orders/:id` with confirmation), and **Convert to Invoice** (`POST /orders/:id/convert-to-invoice` with duplicate-click & already-converted protection and generated invoice badge).
  - Replaced fake static Order Reports strings (`'All orders are on schedule! No delayed delivery.'`, static `'0%'` fulfillment rate, static `'0'` counters) with live calculations derived from fetched `GET /orders` data.
- **`NewSalesOrderPage` (`lib/features/billing/pages/new_sales_order_page.dart`) & `SalesOrderFormDialog` (`lib/features/billing/sales_orders/widgets/sales_order_form_dialog.dart`)**:
  - Removed hardcoded default phone `'9876543210'`, hardcoded GSTIN `'07AAAAA1111A1Z1'`, static `'-- Select Product --'` container, static `'₹ 0.00'` totals, and no-op Save button.
  - Wired dynamic `GET /crm/customers` and `GET /products` (with `GET /inventory` 404 fallback) selectors, automatic tax/discount/subtotal/grand-total calculation, validation, and live submission to `POST /orders` / `PUT /orders/:id`.

---

## 3. Architecture & Implemented Files

1. `lib/features/billing/sales_orders/models/sales_order_models.dart`
   - `SalesOrderModel`, `SalesOrderItemModel`, `SalesOrderCustomerModel`, `SalesOrderProductModel`, `SalesOrderConversionResult`, `SalesOrderReportSummary`, `TopCustomerOrderContribution`, `extractSalesOrderJsonList`.
2. `lib/features/billing/sales_orders/services/sales_orders_api_service.dart`
   - `SalesOrdersApiService` & `SalesOrdersApiException` supporting JWT + SSO token exchange, `x-branch-id` header injection, `"All Showrooms"` sentinel filtering, `{success: false}` envelope parsing, HTTP status handling, and sanitized debug logging.
3. `lib/features/billing/sales_orders/repositories/sales_orders_repository.dart`
   - `SalesOrdersRepository` implementing all 5 `/orders*` endpoints + read-only `/crm/customers` and `/products` (`/inventory` fallback).
4. `lib/features/billing/sales_orders/providers/sales_orders_state_provider.dart`
   - `SalesOrdersStateNotifier` (`salesOrdersStateProvider`) listening to `activeAccountProvider` and `selectedShowroomScopeProvider` with `_generation` race-condition protection, `mounted` disposal guards, duplicate-submission/conversion locks, and client-side search/status/date filtering.
5. `lib/features/billing/sales_orders/widgets/sales_order_form_dialog.dart`
   - Shared Create/Edit Sales Order form modal/widget used by both `OrdersPage` and `NewSalesOrderPage`.
6. `lib/features/billing/pages/orders_page.dart` & `lib/features/billing/pages/new_sales_order_page.dart`
   - Responsive Desktop + Mobile Sales Orders hub with live KPIs, CRUD actions, Convert-to-Invoice flow, and live derived Order Reports.

---

## 4. Documented API Gaps & Handling Notes

- **No dedicated `/orders/reports` endpoint:** `SalesOrderReportSummary.fromOrders` derives `Pending Customer Orders`, `Delayed Deliveries`, `Fulfillment Efficiency Rate`, `Cancelled Orders Log`, and `Top Customers Contribution` directly from the authoritative `GET /orders` list.
- **`advance_amount` not documented in `POST /orders` request sample:** `toApiPayload` omits `advance_amount` and `shipping_charge` unless non-zero (`> 0`) and maps both defensively if returned in responses.
- **No dedicated `/orders/:id/dispatch` or `/orders/:id/cancel` endpoints:** Status transitions (`confirmed`, `processing`, `shipped`, `delivered`, `cancelled`) execute via `PUT /orders/:id`.

---

## 5. Verification Results

- **Static Analysis:**
  - `flutter analyze lib/features/billing/sales_orders/ lib/features/billing/pages/orders_page.dart lib/features/billing/pages/new_sales_order_page.dart test/sales_orders_integration_test.dart`
  - Result: **No issues found** (`exit code 0`).
- **Automated Unit, State, API Contract & Widget Overflow Tests:**
  - `flutter test test/sales_orders_integration_test.dart`: **10 passed, 0 failed** (`+10: All tests passed!`) — tested `GET /orders` headers & query params, sentinel branch filtering & `/products` -> `/inventory` 404 fallback, `POST`/`PUT`/`DELETE`/convert-to-invoice flows, missing/error envelope exceptions, GST & `SalesOrderReportSummary` calculations, `activeAccountProvider` stale-response race guard, duplicate conversion block, Desktop (`1440x900`) and Mobile (`360x780`) rendering with zero overflow, and removal of hardcoded defaults in `NewSalesOrderPage`.
  - `flutter test test/books_section_overflow_test.dart --plain-name "OrdersPage renders on 360px without overflow"`: **1 passed, 0 failed** (`+1: All tests passed!`).
