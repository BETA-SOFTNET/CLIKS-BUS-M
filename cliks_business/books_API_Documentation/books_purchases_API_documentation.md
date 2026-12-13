# Purchase Routes API Reference (Mobile App Developer Guide)

**Base URL:** `https://api.cliksbusiness.com/api/v1` (Local: `http://localhost:3000/api/v1`)

## Required Headers

```http
Authorization: Bearer <JWT_TOKEN>
Content-Type: application/json
Accept: application/json
x-branch-id: <OPTIONAL_BRANCH_ID>
```

## Standard Response Envelope

```json
// Success
{ "success": true, "message": "...", "data": { ... } }

// Error
{ "success": false, "message": "...", "error": "ERROR_CODE" }
```

---

## 1. `/purchase/purchases` (`BusinessPurchases.jsx`)

### Endpoints Used

| Method | Endpoint | Purpose |
| :--- | :--- | :--- |
| `GET` | `/purchases` | List all purchase bills / orders |
| `POST` | `/purchases` | Create purchase bill / order |
| `PUT` | `/purchases/:id` | Update purchase bill |
| `DELETE` | `/purchases/:id` | Delete purchase bill |
| `POST` | `/purchases/:id/payments` | Record payment for a purchase bill |
| `POST` | `/purchases/:id/receive-goods` | Receive goods & update inventory |
| `POST` | `/purchases/:id/stock-update` | Update stock from purchase |
| `POST` | `/purchases/:id/fulfill-internal-requisition` | Fulfill internal branch requisition |
| `POST` | `/purchases/:id/supplier-confirm` | Supplier confirms purchase order |
| `POST` | `/purchases/:id/buyer-response` | Buyer accepts/rejects (`{ "action": "accept" \| "reject" }`) |
| `POST` | `/purchases/:id/send-whatsapp` | Send purchase bill via WhatsApp |
| `POST` | `/purchases/import` | Bulk import purchases |
| `GET` | `/purchases/export` | Export purchases |
| `GET` | `/products` | Product catalog for purchase items |
| `GET` | `/stock` | Stock items |
| `GET` | `/suppliers` | Suppliers list |
| `GET` | `/suppliers/network` | Registered network suppliers |
| `GET` | `/returns` | Purchase returns |
| `GET` | `/warehouses` | Warehouses list |
| `GET` | `/settings` | Purchase settings |
| `GET` | `/suppliers/:id/chats` | Supplier chat messages |
| `POST` | `/suppliers/:id/chats` | Send chat message to supplier |

### Key Request Bodies & Responses

**`POST /purchases` Body:**

```json
{
  "supplier_name": "Alpha Traders",
  "purchase_number": "PO-2026-001",
  "purchase_date": "2026-12-11",
  "warehouse_id": "Main Godown",
  "items": [
    { "product_id": 10, "name": "Bat", "quantity": 10, "unit_price": 50, "tax_percentage": 18 }
  ],
  "grand_total": 590,
  "paid_amount": 0,
  "payment_status": "pending"
}
```

**`POST /purchases/:id/payments` Body:**

```json
{ "amount": 590, "payment_mode": "UPI", "reference_number": "UTR123456", "notes": "Full payment" }
```

**`GET /purchases` Response:**

```json
{
  "success": true,
  "data": [
    { "id": 1, "purchase_number": "PO-2026-001", "supplier_name": "Alpha Traders", "grand_total": 590, "paid_amount": 0, "status": "Pending" }
  ]
}
```

---

## 2. `/purchase/suppliers` (`BusinessSuppliers.jsx`)

### Endpoints Used

| Method | Endpoint | Purpose |
| :--- | :--- | :--- |
| `GET` | `/suppliers` | List all suppliers |
| `POST` | `/suppliers` | Create supplier |
| `PUT` | `/suppliers/:id` | Update supplier |
| `DELETE` | `/suppliers/:id` | Delete supplier |
| `GET` | `/suppliers/:id/ledger` | Get supplier ledger & running payable |
| `POST` | `/suppliers/:id/payments` | Record payment to supplier |
| `POST` | `/suppliers/import` | Bulk import suppliers |
| `GET` | `/suppliers/export` | Export suppliers |
| `GET` | `/suppliers/:id/chats` | Get supplier chat messages |
| `POST` | `/suppliers/:id/chats` | Send chat message to supplier |
| `POST` | `/suppliers/:id/balance-alert` | Trigger balance alert for supplier |
| `POST` | `/suppliers/auto-reminders` | Auto-dispatch all supplier reminders |
| `POST` | `/suppliers/:id/send-email` | Send email reminder to supplier |
| `POST` | `/compliance/verify-gstin` | Verify supplier GSTIN |

### Key Request Bodies & Responses

**`POST /suppliers` Body:**

```json
{
  "name": "Alpha Traders",
  "company": "Alpha Traders Pvt Ltd",
  "phone": "9876543210",
  "email": "alpha@bnxmail.com",
  "gstin": "27AAAAA0000A1Z5",
  "address": "Mumbai, India"
}
```

**`POST /suppliers/:id/payments` Body:**

```json
{ "amount": 1000, "payment_mode": "Bank Transfer", "reference_number": "NEFT-9988", "notes": "Supplier settlement" }
```

**`GET /suppliers` Response:**

```json
{
  "success": true,
  "data": [
    { "id": 1, "name": "Alpha Traders", "phone": "9876543210", "email": "alpha@bnxmail.com", "outstanding_balance": 590 }
  ]
}
```
