# Books → Inventory → Stock Items — End-to-End API Integration & Test Report

## 1. Scope & Architecture
- **Target Module:** Books → Inventory → Stock Items (`/inventory/stock` / `StockPage`)
- **Files Created:**
  - `lib/features/billing/inventory_stock/models/stock_models.dart`
  - `lib/features/billing/inventory_stock/services/stock_api_service.dart`
  - `lib/features/billing/inventory_stock/repositories/stock_repository.dart`
  - `lib/features/billing/inventory_stock/providers/stocks_state_provider.dart`
  - `lib/features/billing/inventory_stock/widgets/adjust_stock_counts_dialog.dart`
  - `lib/features/billing/inventory_stock/widgets/stock_warehouse_transfer_dialog.dart`
  - `lib/features/billing/inventory_stock/widgets/stock_movement_history_dialog.dart`
  - `lib/features/billing/inventory_stock/widgets/customer_purchase_records_dialog.dart`
  - `test/inventory_stock_integration_test.dart`
- **Files Modified:**
  - `lib/features/billing/pages/stock_page.dart`

## 2. Documented vs Live API Endpoints Integrated
> **Root Cause Fixed:** `books_Inventory_API_Documentation.md` documented plural `/stocks` routes, whereas the live backend (`https://api.cliksbusiness.com/api/v1`) mounts these endpoints under singular `/stock` (`GET /stock`, `POST /stock/:id/adjust`, `POST /stock/adjust`, `GET /stock/history` all return `401 Unauthorized` when unauthenticated, confirming route registration, whereas `/stocks*` returned `404 Route not found`).

| Method | Endpoint | Purpose | Verification Status |
| :--- | :--- | :--- | :--- |
| `GET` | `/stock?branch_id=&warehouse_id=` | Real-time stock registry per product & warehouse | Live-Route Verified (`401` unauth) & Mock-Tested |
| `POST` | `/stock/:id/adjust` (fallback `/stock/adjust` on 404) | Stock increase/decrease adjustments with reason & validation | Live-Route Verified (`401` unauth) & Mock-Tested |
| `POST` | `/warehouses/transfer` | Multi-warehouse stock transfers with source stock validation | Live-Route Verified (`401` unauth) & Mock-Tested |
| `GET` | `/stock/history?product_id=&warehouse_id=` | Stock movement history & transfer audit log | Live-Route Verified (`401` unauth) & Mock-Tested |
| `GET` | `/warehouses` (Read-only) | Active warehouse count & dropdown options | Live-Route Verified (`401` unauth) & Mock-Tested |
| `GET` | `/products` (Read-only) | Unit, purchase cost valuation enrichment, unlimited flag & `meta.total` | Live-Route Verified & Mock-Tested |
| `GET` | `/billing/invoices` (Read-only) | Daily/interval product sales & Customer Purchase Records (excluding cancelled/draft) | Live-Route Verified (`401` unauth) & Mock-Tested |

## 3. Hardcoded Data Removed
- Removed all hardcoded `StockItem`, `WarehouseTransferItem`, and `BatchItem` seed lists.
- Removed hardcoded `WarehouseTransferDialog` seed products/warehouses (`a new digit product`, `Chennai godown`, `Tiruvallur godown`).
- Removed local-only `Adjust Stock Counts` and `Warehouse Transfer` mutations.

## 4. Documented Backend Gaps & Disclosures
- **Batches & Expiries (FIFO):** `books_Inventory_API_Documentation.md` does not specify batch/expiry listing or FIFO consumption endpoints; Tab 3 renders real date-aware filtering (`<= 120` days) and displays `No tracked batches found.` cleanly without fabricating batches.
- **Dedicated Transfer Listing / In-Transit Lifecycle:** Only `POST /warehouses/transfer` is documented; transfer history is surfaced from `GET /stock/history` where `type` contains `transfer`.
- **Damaged / Expired Stock Columns:** Shown as `—` when omitted by `GET /stock` rather than fabricating zeroes.

## 5. Automated Verification Results
- `flutter analyze` on all Inventory Stock source & test files: **0 issues**
- `test/inventory_stock_integration_test.dart`: **PASS** (all 4 endpoints, account & branch isolation, Desktop `1280x900` & Mobile `360x800` across all 4 tabs with zero overflow)
- `test/inventory_hr_mobile_card_test.dart` (`StockPage`) & `test/books_section_overflow_test.dart` (`StockPage`): **PASS**
