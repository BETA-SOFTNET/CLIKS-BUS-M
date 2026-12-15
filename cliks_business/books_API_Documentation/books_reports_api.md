# Cliks Business — Reports API Documentation

> **Base URL**: `https://api.cliksbusiness.com/api/v1`  
> **Required Headers**:
>
> ```json
> {
>   "Authorization": "Bearer <access_token>",
>   "x-branch-id": "<branch_id>",
>   "Content-Type": "application/json"
> }
> ```

---

## 3. `/reports` (`BusinessReports.jsx`)

### 3.1 Dashboard Summary

- **Endpoint**: `GET /reports/dashboard-summary?branch_id=1&period=financial_year`
- **Response**:

```json
{
  "success": true,
  "data": {
    "total_sales": 1129432,
    "total_purchases": 491116,
    "total_expenses": 52562
  }
}
```

### 3.2 Sales Reports

- **Sales Summary / Transactions**: `GET /reports/sales?from_date=2026-12-01&to_date=2026-12-15` → `{ "success": true, "data": [...] }`
- **Party-Wise Sales**: `GET /reports/sales-by-customer?from_date=...&to_date=...` → `{ "success": true, "data": [{ "customer_name": "Rama Traders", "total_sales": 12000 }] }`
- **Item-Wise Sales**: `GET /reports/sales-by-product?from_date=...&to_date=...` → `{ "success": true, "data": [{ "product_name": "Water Can 20L", "qty_sold": 120, "total_sales": 12000 }] }`
- **Invoices (Bill-Wise Profit & Aging)**: `GET /billing/invoices?limit=1000` → `{ "success": true, "data": [...] }`

### 3.3 Financial Statements

- **Profit & Loss**: `GET /reports/profit-loss?from_date=...&to_date=...` → `{ "success": true, "data": { "revenue": 1129432, "cogs": 650000, "gross_profit": 479432, "expenses": 52562, "net_profit": 426870 } }`
- **Balance Sheet**: `GET /accounting/balance-sheet` → `{ "success": true, "data": { "assets": { "cash_in_hand": 50000, "receivables": 120000 }, "liabilities": { "payables": 45000 }, "equity": 125000 } }`

### 3.4 Inventory, Warehouse & Purchase Reports

- **Stock Movement**: `GET /reports/stock-movement` → `{ "success": true, "data": [...] }`
- **Stock Summary**: `GET /stocks` & `GET /products?limit=500`
- **Warehouse Capacity**: `GET /warehouses` & `GET /products?limit=500`
- **Purchase & Supplier Reports**: `GET /purchases`, `GET /purchases/reports/pending`, `GET /purchases/reports/suppliers`
- **GST & Payment Reports**: `GET /gst/invoices`, `GET /gst/reconciliations`, `GET /payments/reports`
