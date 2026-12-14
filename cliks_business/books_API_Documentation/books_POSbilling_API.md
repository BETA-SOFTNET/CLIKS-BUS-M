# Cliks Business — POS Module API Documentation (with Request Body & Response)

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

## `/pos` (`BusinessPOS.jsx`)

### 1. Catalog, Categories & Stock

- **Paginated Products**: `GET /products?page=1&limit=500&search=&category=`
  - Response: `{ "success": true, "data": [{ "id": 45, "name": "Water Can 20L", "sku": "WC-20L", "barcode": "8901234567890", "selling_price": 100, "gst_rate": 18, "stock_quantity": 120, "image_url": "https://..." }], "meta": { "total": 736963 } }`
- **Categories**: `GET /products/categories`
  - Response: `{ "success": true, "data": { "categories": [{ "id": 3, "category_name": "Beverages", "image_url": "https://..." }] } }`
- **Quick Register Product**: `POST /products`
  - Body: `{ "name": "Biscuit Pack", "barcode": "8909876543210", "category": "Snacks", "selling_price": 20, "purchase_price": 15, "gst_rate": 5, "stock_quantity": 50, "image_url": "https://..." }`
  - Response: `{ "success": true, "data": { "id": 736964, "name": "Biscuit Pack" } }`
- **Adjust Stock**: `POST /stocks/:id/adjust`
  - Body: `{ "product_id": 45, "adjustment_type": "decrease", "quantity": 2, "reason": "Damaged" }`
  - Response: `{ "success": true, "data": { "new_quantity": 118 } }`

### 2. POS Checkout (Create Order / Bill)

- **Endpoint**: `POST /pos/checkout`
- **Request Body**:

```json
{
  "customer_id": 12,
  "customer_name": "Rama Traders",
  "payment_mode": "Split",
  "payment_splits": [
    { "mode": "Cash", "amount": 100 },
    { "mode": "UPI", "amount": 136 }
  ],
  "subtotal": 200,
  "discount_amount": 0,
  "tax_total": 36,
  "grand_total": 236,
  "amount_paid": 236,
  "loyalty_points_redeemed": 0,
  "items": [
    {
      "product_id": 45,
      "name": "Water Can 20L",
      "qty": 2,
      "rate": 100,
      "gst_rate": 18,
      "total": 236
    }
  ]
}
```

- **Response**:

```json
{
  "success": true,
  "data": {
    "id": 9001,
    "order_number": "POS-960462",
    "grand_total": 236,
    "status": "completed",
    "created_at": "2026-12-14T10:25:00.000Z"
  }
}
```

### 3. POS Orders & Today's Summary

- **List POS Orders**: `GET /pos/orders?page=1&limit=50`
  - Response: `{ "success": true, "data": [{ "id": 9001, "order_number": "POS-960462", "grand_total": 236, "payment_mode": "UPI" }] }`
- **Today's Summary**: `GET /pos/today-summary`
  - Response: `{ "success": true, "data": { "total_sales": 1516, "order_count": 12, "cash_sales": 600, "upi_sales": 916 } }`
- **Product Analytics**: `GET /pos/product-analytics/:productId?range=30d`
  - Response: `{ "success": true, "data": { "units_sold": 45, "revenue": 4500 } }`

### 4. POS Session & Held Carts

- **Get Active / Held Session**: `GET /pos/session` → `{ "success": true, "data": { "cart": [...], "held_carts": [...] } }`
- **Save Session / Hold Cart**: `POST /pos/session`
  - Body: `{ "cart": [...], "customer_id": 12, "label": "Counter 1 Hold" }`
  - Response: `{ "success": true, "data": { "id": 5 } }`
- **Delete Held Cart**: `DELETE /pos/session/held/:id` → `{ "success": true }`
- **Clear POS Session**: `DELETE /pos/session` → `{ "success": true }`

### 5. Customers & Loyalty in POS

- **List / Create Customer**: `GET /crm/customers` | `POST /crm/customers`
- **Lookup by BNXMail**: `GET /crm/customers/lookup?email=rama@bnx.in`
- **Loyalty Settings**: `GET /loyalty/program-settings` | `PATCH /loyalty/program-settings`
