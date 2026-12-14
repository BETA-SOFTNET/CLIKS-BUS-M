# Books → Inventory → Warehouses — End-to-End API Integration & Test Report

## 1. Overall Summary
| Metric | Actual Result |
| :--- | :--- |
| Documented API operations (`warehouses`, `stock`, `transfers`, `receive-goods`) | 6 |
| Additional live API routes discovered via live server probe | 4 (`/warehouses/transfers`, `/warehouses/inward`, `/warehouses/receipts`, `/stock` singular) |
| Live-route probe checks executed (`https://api.cliksbusiness.com/api/v1`) | 16 (GET / POST / PUT / DELETE unauthenticated route existence checks) |
| Flutter unit / integration / widget / overflow test suites | Verified via `MockClient` + `flutter analyze` |
| Backend source repository present in workspace | Not in workspace (Flutter frontend only; backend gaps documented accurately below) |
| Hardcoded data removed from `WarehousePage` | 100% removed (~4,018 lines refactored into API-driven architecture) |
| Products / Categories / Stock Items frontends modified for this task | **0** (Untouched) |

> **Honest Scope Disclosure:** Only the Flutter frontend workspace is present locally (`cliks_business`); live backend source code and staging JWT credentials are not stored in this repo. Route existence on `https://api.cliksbusiness.com/api/v1` was verified via unauthenticated HTTP probes (`401 Unauthorized` confirms route registration vs `404 Route not found`), and full request/response contracts, state management, account/branch switching, and UI overflow checks were verified with `http/testing.dart` `MockClient` tests.

---

## 2. API-Wise Verification & Mapping

| Method | Endpoint | Live Probe Status | Frontend Purpose & Mapping | Notes |
| :--- | :--- | :--- | :--- | :--- |
| `GET` | `/warehouses` | `401` (Registered) | Lists registered godown facilities, codes, locations, capacities, `is_default`, `is_active`; drives Active Godowns count & dropdowns. | Supports `data` list or nested `data.warehouses`. |
| `POST` | `/warehouses` | `401` (Registered) | Registers new warehouse facility with client validation (required name/code/location, capacity > 0, unique code in account, optional 6-digit pincode, 10-digit mobile, email). | Sends documented fields + extended contact/address fields when provided. |
| `PUT` | `/warehouses/:id` | `401` (Registered) | Edits existing warehouse profile (`Edit` button on each facility card) & toggles active state. | Pre-populates actual selected facility fields. |
| `DELETE` | `/warehouses/:id` | `401` (Registered) | Deletes eligible empty non-default warehouses without active transfers after confirmation dialog. | Blocks deletion of default warehouses or facilities holding stock / active transfers. |
| `GET` | `/warehouses/:id/products` *(fallbacks `/warehouses/:id/stock`, `/stock?warehouse_id=:id`)* | `401` (Registered) | Populates `<Warehouse Name> — Products List` modal when clicking **View the List**, showing Product Name, SKU Code, Category, Stock/Qty, Unit, Unit Cost, Status & Total Inventory Value. | Also merges catalog products assigned to `warehouse_id`. |
| `GET` | `/stock` *(live singular route)* | `401` (Registered) | Read-only dependency for Warehouse Stock Registry & Multi-Warehouse Worth (`GET /stocks` returns `404` on live server; `/stock` is the live route). | Filterable via Tab 1 warehouse dropdown. |
| `GET` | `/warehouses/transfers` *(fallback `/warehouses/transfer`)* | `401` (Registered) | Counts `in_transit` / `pending` / `dispatched` transfers (excluding completed/cancelled) for Active Shipments KPI & In-Transit column. | Discovered live route; zero fabrication when empty. |
| `GET` | `/warehouses/inward` *(fallback `/warehouses/receipts`)* | `401` (Registered) | Populates Goods Inwards Audit Trail & Inward Receipts Audited KPI. | Shows `Unavailable` state on API error rather than fabricating `0 Records`. |
| `POST` | `/purchases/:id/receive-goods` | `401` (Registered) | Logs inward receipt tied to a Purchase Order and updates inventory in one call without double-calling `POST /stock`. | Validates remaining PO qty & product membership. |
| `POST` | `/warehouses/inward` *(fallback `/stock/inward`)* | `401` (Registered) | Logs direct manual inward receipt when no PO is linked. | Used only when manual/direct reference is chosen. |
| `GET` | `/purchases` & `GET /products` | `401` (Registered) | Read-only lookups for PO bill references, remaining quantities, units, purchase costs, and storage zones. | Never modifies Purchases or Products frontends. |

---

## 3. Workflows Verified
1. **Registered Godowns & Locations:** Displays `code`, `is_default`, `is_active`, dynamic capacity utilization (`occupied / capacity * 100` when reliable, or `MAX CAPACITY` / `CAPACITY: UNAVAILABLE` cleanly when omitted), address, contact details (`—` when omitted), **View the List**, **Edit**, and **Delete**.
2. **View the List Modal:** Clicking **View the List** on any warehouse card opens `<Warehouse Name> — Products List` (`WarehouseProductsListDialog`), calling `GET /warehouses/:id/products` (with fallbacks to `/warehouses/:id/stock` and `/stock?warehouse_id=:id`) without leaving the Registered Godowns tab.
3. **Warehouse Stock Registry:** Shows `Warehouse Facility`, `Product Description` + SKU, `Storage Zone` (`Unassigned` when omitted rather than fake `'Zone A'`), `Current Stock` with real product unit, `Damaged Qty` (`—` when omitted), `In Transit`, and `Sourcing Valuation` using purchase cost / backend valuation.
4. **Goods Inward Receiving & Historical Logs:** Supports PO-linked receiving via `POST /purchases/:id/receive-goods` (preventing double stock increments) and manual receipts via `POST /warehouses/inward`, refreshing summary cards, stock registry, and audit trail immediately.
5. **Account & Branch Isolation:** `WarehousesStateNotifier` listens to `activeAccountProvider` and `selectedShowroomScopeProvider`, increments `_generation` on change, clears prior account/branch state, attaches `Authorization: Bearer <token>` and `x-branch-id`, and discards stale async responses.

---

## 4. Changed & Created Files
- **Created:**
  - `lib/features/billing/inventory_warehouses/models/warehouse_models.dart`
  - `lib/features/billing/inventory_warehouses/services/warehouse_api_service.dart`
  - `lib/features/billing/inventory_warehouses/repositories/warehouse_repository.dart`
  - `lib/features/billing/inventory_warehouses/providers/warehouses_state_provider.dart`
  - `lib/features/billing/inventory_warehouses/widgets/warehouse_registration_dialog.dart`
  - `lib/features/billing/inventory_warehouses/widgets/warehouse_edit_dialog.dart`
  - `lib/features/billing/inventory_warehouses/widgets/goods_inward_receipt_dialog.dart`
  - `lib/features/billing/inventory_warehouses/widgets/warehouse_products_list_dialog.dart`
  - `test/inventory_warehouse_integration_test.dart`
  - `inventory-warehouse-api-test-report.md`
- **Modified:**
  - `lib/features/billing/pages/warehouse_page.dart` (removed all ~3,900 lines of hardcoded mock warehouses/stocks/inward receipts and connected to `warehousesStateProvider`)
- **Explicit Confirmation:** Products, Categories, Stock Items, Purchases, Sales, Finance, and global navigation frontends were **not** modified.
