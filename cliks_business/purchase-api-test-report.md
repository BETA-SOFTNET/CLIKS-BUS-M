# Books → Purchases → Purchase Invoice API Integration & Test Report

**Module:** Books → Purchases → Purchase Invoice (`/purchases/purchases`)  
**Primary UI File:** `lib/features/purchases/pages/purchase_invoice_page.dart`  
**API Reference:** `books_API_Documentation/books_purchases_API_documentation.md`  
**Base URL:** `https://api.cliksbusiness.com/api/v1` (via `AppConstants.cliksBaseUrl` / `AuthConfig.cliksBaseUrl`)

---

## 1. Overall Summary

The **Books → Purchases → Purchase Invoice** module has been migrated from hardcoded seed data and static KPI figures to a dedicated, account- and branch-isolated Riverpod + HTTP integration layer.

- **Zero hardcoded business data:** Removed all static lists (`_purchaseBills`, `_purchaseReturns`, `_purchaseOrders`, `_incomingOrders`), hardcoded KPI values (`₹13,84,608`, `₹2,03,584.11`, `₹0`), and hardcoded badge counts (`(84)`).
- **Authentication & Context Isolation:** Every request attaches `Authorization: Bearer <JWT_TOKEN>` (with automatic BNX → Cliks SSO exchange fallback when needed) and `x-branch-id` when a specific branch/showroom is selected. Switching accounts (`activeAccountProvider`) or branches (`selectedShowroomScopeProvider`) invalidates cached state and uses a generation guard to discard stale in-flight responses.
- **Responsive & Overflow-Free:** Verified across desktop (`1200×800`) and mobile (`360×1000` / `360×780`) layouts with zero RenderFlex overflow errors.

---

## 2. 22-Endpoint Inventory & Verification Status

| # | Method | Endpoint | Purpose | Live Probe (Unauth) | Contract & Provider Verification |
|---|---|---|---|---|---|
| 1 | `GET` | `/purchases` | List purchase bills and orders | `HTTP 401` (JWT enforced) | Verified in `PurchaseRepository.fetchPurchases` + widget tests |
| 2 | `POST` | `/purchases` | Create purchase bill / PO | Protected | Verified in `PurchaseRepository.createPurchase` + contract test |
| 3 | `PUT` | `/purchases/:id` | Update purchase bill | Protected | Verified in `PurchaseRepository.updatePurchase` + contract test |
| 4 | `DELETE` | `/purchases/:id` | Delete purchase bill | Protected | Verified in `PurchaseRepository.deletePurchase` + contract test |
| 5 | `POST` | `/purchases/:id/payments` | Record purchase payment | Protected | Verified in `PurchaseRepository.recordPurchasePayment` + Pay Balance UI test |
| 6 | `POST` | `/purchases/:id/receive-goods` | Receive goods & update inventory | Protected | Verified in `PurchaseRepository.receiveGoods` + contract test |
| 7 | `POST` | `/purchases/:id/stock-update` | Update stock from purchase | Protected | Verified in `PurchaseRepository.updateStockFromPurchase` + contract test |
| 8 | `POST` | `/purchases/:id/fulfill-internal-requisition` | Fulfill internal branch requisition | Protected | Verified in `PurchaseRepository.fulfillInternalRequisition` + contract test |
| 9 | `POST` | `/purchases/:id/supplier-confirm` | Supplier confirms purchase order | Protected | Verified in `PurchaseRepository.supplierConfirmOrder` + contract test |
| 10 | `POST` | `/purchases/:id/buyer-response` | Buyer accepts/rejects order | Protected | Verified in `PurchaseRepository.submitBuyerResponse` + contract test |
| 11 | `POST` | `/purchases/:id/send-whatsapp` | Send purchase bill via WhatsApp | Protected | Verified in `PurchaseRepository.sendPurchaseWhatsApp` + contract test |
| 12 | `POST` | `/purchases/import` | Bulk import purchases | Protected | Verified in `PurchaseRepository.importPurchases` + contract test |
| 13 | `GET` | `/purchases/export` | Export purchase records (CSV) | `HTTP 401` (JWT enforced) | Verified in `PurchaseRepository.exportPurchasesCsv` + header action |
| 14 | `GET` | `/products` | Product catalog | `HTTP 401` (JWT enforced) | Verified in `PurchaseRepository.fetchProducts` + contract test |
| 15 | `GET` | `/stock` | Stock items | `HTTP 401` (JWT enforced) | Verified in `PurchaseRepository.fetchStock` + contract test |
| 16 | `GET` | `/suppliers` | Suppliers list | `HTTP 401` (JWT enforced) | Verified in `PurchaseRepository.fetchSuppliers` + contract test |
| 17 | `GET` | `/suppliers/network` | Registered network suppliers | `HTTP 401` (JWT enforced) | Verified in `PurchaseRepository.fetchNetworkSuppliers` + contract test |
| 18 | `GET` | `/suppliers/:id/chats` | Supplier chat messages | Protected | Verified in `PurchaseRepository.fetchSupplierChats` + contract test |
| 19 | `POST` | `/suppliers/:id/chats` | Send chat message to supplier | Protected | Verified in `PurchaseRepository.sendSupplierChat` + contract test |
| 20 | `GET` | `/returns` | Purchase returns list | `HTTP 401` (JWT enforced) | Verified in `PurchaseRepository.fetchReturns` + Returns tab widget test |
| 21 | `GET` | `/warehouses` | Warehouses / godowns list | `HTTP 401` (JWT enforced) | Verified in `PurchaseRepository.fetchWarehouses` + contract test |
| 22 | `GET` | `/settings` | Business settings | `HTTP 401` (JWT enforced) | Verified in `PurchaseRepository.fetchSettings` + widget tests |

---

## 3. Workflow Verification Summary

- **Purchases Hub KPIs & Badges:** Dynamically computed from `PurchaseState` (`totalOutwardProcurement`, `activePoCycles`, `totalClaimableItc`, `totalRefundAdjustments`, and live tab counts).
- **Purchase Orders (PO) & Purchase Bills & Invoices:** Driven by `GET /purchases` and `POST /purchases` (`_showNewPODialog`, `_showNewPurchaseBillDialog`), with live search, status filtering, pagination, and `Pay Balance` (`POST /purchases/:id/payments`).
- **Receive Goods & Warehouse Assignment:** `_openReceiveGoodsModal` populates warehouses from `GET /warehouses`, validates receiving quantity against remaining receivable quantity, and submits `POST /purchases/:id/receive-goods`.
- **Incoming Orders (Supplier / Buyer Response):** `_openSupplierOrderConfirmationModal` submits `POST /purchases/:id/buyer-response` (`accept` / `reject`) and refreshes state from backend.
- **Purchase Returns (Suppliers):** Displays live return records from `GET /returns` without placeholder `₹0` or `COMPLETED` defaults when backend fields differ.
- **Stock Requisition & CSV Export:** `_openStockRequisitionModal` and `Download Purchases (CSV)` (`GET /purchases/export`) wired to `PurchaseStateNotifier`.

---

## 4. Bugs Fixed During Audit & Testing

1. **Removed Static Seed Data & Hardcoded KPIs:** Eliminated hardcoded lists, static INR totals, and `(84)` badge text from `purchase_invoice_page.dart`.
2. **Account/Branch Data Isolation:** Added `activeAccountProvider` and `selectedShowroomScopeProvider` scoping with a monotonic load-generation guard in `PurchaseStateNotifier` so stale responses cannot overwrite a newly selected account/branch.
3. **Mobile Card Overflows Fixed:**
   - Fixed a `15px` horizontal `RenderFlex` overflow in `_buildMobilePoCardList` header `Row`.
   - Fixed a `0.750px` horizontal `RenderFlex` overflow in `_buildMobileReturnsCardList` refund `Row` (`Credit Note Applied` label wrapped in `Flexible` with `TextOverflow.ellipsis`).

---

## 5. Documented Backend API Gaps

- **Purchase Return Creation (`POST /returns`):** `books_API_Documentation/books_purchases_API_documentation.md` documents `GET /returns` for listing purchase returns, but does not document a `POST /returns` creation endpoint. `_showPurchaseReturnDialog` explicitly surfaces this API gap rather than mutating local state without backend persistence.

---

## 6. Files Changed & Verification Commands

### Files Created
- `lib/features/purchases/purchase_invoice/models/purchase_models.dart`
- `lib/features/purchases/purchase_invoice/services/purchase_api_service.dart`
- `lib/features/purchases/purchase_invoice/repositories/purchase_repository.dart`
- `lib/features/purchases/purchase_invoice/providers/purchase_state_provider.dart`
- `test/purchase_invoice_integration_test.dart`
- `purchase-api-test-report.md`

### Files Updated
- `lib/features/purchases/pages/purchase_invoice_page.dart`
- `test/dashboard_accounting_pages_test.dart`
- `test/sales_purchase_mobile_card_test.dart`

### Verified Checks
- `flutter analyze lib/features/purchases/` → `No issues found!`
- `flutter test test/purchase_invoice_integration_test.dart test/dashboard_accounting_pages_test.dart` → All 14 tests passed.
- `flutter test test/sales_purchase_mobile_card_test.dart --name "PurchaseInvoicePage"` → All 2 tests passed (Android `360×1000` & macOS `1200×800`, zero overflow).
