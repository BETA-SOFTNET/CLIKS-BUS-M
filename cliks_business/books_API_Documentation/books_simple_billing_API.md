# Cliks Business — Simple Billing API Documentation (with Request Body & Response)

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

## `/billing/simple` (`SimpleBilling.jsx`)

### 1. Search Products & Customers

- **Search Products**: `GET /products?page=1&limit=50&search=water`
  - Response: `{ "success": true, "data": [{ "id": 45, "name": "Water Can 20L", "selling_price": 100, "gst_rate": 18, "stock_quantity": 120 }] }`
- **List Customers**: `GET /customers`
  - Response: `{ "success": true, "data": [{ "id": 12, "name": "Rama Traders", "phone": "9876543210" }] }`

### 2. List Simple Billing Records

- **Endpoint**: `GET /billing/simple/records`
- **Response**:

```json
{
  "success": true,
  "data": [
    {
      "id": 301,
      "bill_no": "SB-00301",
      "customer_id": 12,
      "customer_name": "Rama Traders",
      "bill_date": "2026-12-14",
      "payment_mode": "Cash",
      "subtotal": 200,
      "tax_total": 36,
      "grand_total": 236,
      "items": [
        { "product_id": 45, "name": "Water Can 20L", "qty": 2, "rate": 100, "gst_rate": 18, "total": 236 }
      ]
    }
  ]
}
```

### 3. Save & Print Simple Bill

- **Endpoint**: `POST /billing/simple/records`
- **Request Body**:

```json
{
  "bill_no": "SB-00302",
  "customer_id": 12,
  "customer_name": "Rama Traders",
  "bill_date": "2026-12-14",
  "payment_mode": "UPI",
  "subtotal": 100,
  "tax_total": 18,
  "grand_total": 118,
  "items": [
    {
      "product_id": 45,
      "name": "Water Can 20L",
      "qty": 1,
      "rate": 100,
      "gst_rate": 18,
      "total": 118
    }
  ]
}
```

- **Response**:

```json
{
  "success": true,
  "data": {
    "id": 302,
    "bill_no": "SB-00302",
    "grand_total": 118
  }
}
```

### 4. Simple Cart Session & Held Carts

- **Get Active Cart Session**: `GET /billing/simple/session` → `{ "success": true, "data": { "items": [...] } }`
- **Save Active Cart Session**: `POST /billing/simple/session`
  - Body: `{ "items": [...], "customer_id": 12 }`
  - Response: `{ "success": true }`
- **Clear Active Cart Session**: `DELETE /billing/simple/session` → `{ "success": true }`
- **Get Held Carts**: `GET /billing/simple/held-carts` → `{ "success": true, "data": [{ "id": 1, "label": "Hold #1", "items": [...] }] }`
- **Save Held Cart**: `POST /billing/simple/held-carts`
  - Body: `{ "label": "Hold #1", "customer_id": 12, "items": [...] }`
  - Response: `{ "success": true, "data": { "id": 1 } }`
- **Delete Held Cart**: `DELETE /billing/simple/held-carts/:id` → `{ "success": true }`
- **Clear All Held Carts**: `DELETE /billing/simple/held-carts` → `{ "success": true }`
