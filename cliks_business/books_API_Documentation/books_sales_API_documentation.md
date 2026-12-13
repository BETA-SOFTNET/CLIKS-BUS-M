# Cliks Business — Sales Module API Documentation (with Request Body & Response)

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

## 1. `/sales/orders` (`BusinessSalesOrders.jsx`)

### 1.1 List Sales Orders

- **Endpoint**: `GET /orders?branch_id=1&status=pending&search=`
- **Response**:

```json
{
  "success": true,
  "data": [
    {
      "id": 101,
      "order_number": "SO-00101",
      "customer_id": 12,
      "customer_name": "Rama Traders",
      "order_date": "2026-12-13",
      "delivery_date": "2026-12-15",
      "status": "pending",
      "subtotal": 1000,
      "tax_total": 180,
      "grand_total": 1180,
      "items": [
        {
          "product_id": 45,
          "name": "Water Can 20L",
          "qty": 10,
          "rate": 100,
          "gst_rate": 18,
          "total": 1180
        }
      ]
    }
  ]
}
```

### 1.2 Create Sales Order

- **Endpoint**: `POST /orders`
- **Request Body**:

```json
{
  "customer_id": 12,
  "customer_name": "Rama Traders",
  "order_date": "2026-12-13",
  "delivery_date": "2026-12-15",
  "status": "pending",
  "notes": "Deliver before 5 PM",
  "subtotal": 1000,
  "tax_total": 180,
  "grand_total": 1180,
  "items": [
    {
      "product_id": 45,
      "name": "Water Can 20L",
      "qty": 10,
      "rate": 100,
      "gst_rate": 18,
      "total": 1180
    }
  ]
}
```

- **Response**:

```json
{
  "success": true,
  "data": {
    "id": 101,
    "order_number": "SO-00101",
    "status": "pending",
    "grand_total": 1180
  }
}
```

### 1.3 Update Sales Order

- **Endpoint**: `PUT /orders/:id`
- **Request Body**: Same as Create Sales Order.
- **Response**:

```json
{
  "success": true,
  "data": {
    "id": 101,
    "order_number": "SO-00101",
    "status": "confirmed",
    "grand_total": 1180
  }
}
```

### 1.4 Delete Sales Order

- **Endpoint**: `DELETE /orders/:id`
- **Response**:

```json
{
  "success": true,
  "message": "Order deleted successfully"
}
```

### 1.5 Convert Sales Order to Invoice

- **Endpoint**: `POST /orders/:id/convert-to-invoice`
- **Request Body**: `{}`
- **Response**:

```json
{
  "success": true,
  "data": {
    "invoice_id": 502,
    "invoice_number": "INV-00502",
    "order_id": 101,
    "status": "converted"
  }
}
```

---

## 2. /sales/invoice (BusinessBilling.jsx)

### 2.1 List Invoices

- *Endpoint*: GET /billing/invoices?branch_id=1&page=1&limit=50&search=
- *Response*:
json
{
  "success": true,
  "data": [
    {
      "id": 502,
      "invoice_number": "INV-00502",
      "customer_id": 12,
      "customer_name": "Rama Traders",
      "customer_gstin": "33AABCU9603R1ZM",
      "invoice_date": "2026-12-13",
      "due_date": "2026-12-20",
      "subtotal": 1000,
      "tax_total": 180,
      "grand_total": 1180,
      "amount_paid": 500,
      "balance_due": 680,
      "status": "partial"
    }
  ],
  "meta": { "total": 1 }
}

### 2.2 Get Next Invoice Number

- *Endpoint*: GET /billing/next-number?type=invoice&prefix=INV
- *Response*:
json
{
  "success": true,
  "data": {
    "next_number": "INV-00503"
  }
}

### 2.3 Create Invoice

- *Endpoint*: POST /billing/invoices
- *Request Body*:
json
{
  "invoice_number": "INV-00503",
  "customer_id": 12,
  "customer_name": "Rama Traders",
  "customer_gstin": "33AABCU9603R1ZM",
  "invoice_date": "2026-12-13",
  "due_date": "2026-12-20",
  "payment_mode": "UPI",
  "amount_paid": 1180,
  "subtotal": 1000,
  "tax_total": 180,
  "grand_total": 1180,
  "notes": "Thank you for your business",
  "items": [
    {
      "product_id": 45,
      "name": "Water Can 20L",
      "hsn_code": "2201",
      "qty": 10,
      "rate": 100,
      "discount": 0,
      "gst_rate": 18,
      "cgst": 90,
      "sgst": 90,
      "igst": 0,
      "total": 1180
    }
  ]
}

- *Response*:
json
{
  "success": true,
  "data": {
    "id": 503,
    "invoice_number": "INV-00503",
    "grand_total": 1180,
    "status": "paid"
  }
}

### 2.4 Update / Delete Invoice

- *Update*: PUT /billing/invoices/:id (same body as Create Invoice) → { "success": true, "data": { ... } }
- *Delete*: DELETE /billing/invoices/:id → { "success": true, "message": "Invoice deleted" }

### 2.5 Invoice Payments

- *Get Payments*: GET /billing/invoices/:id/payments → { "success": true, "data": [{ "id": 1, "amount": 500, "payment_mode": "Cash", "payment_date": "2026-12-13" }] }
- *Add Payment*: POST /billing/invoices/:id/payments
- *Request Body*:
json
{
  "amount": 680,
  "payment_mode": "UPI",
  "payment_date": "2026-12-13",
  "reference_no": "UPI123456789",
  "notes": "Final settlement"
}

- *Response*:
json
{
  "success": true,
  "data": {
    "id": 2,
    "invoice_id": 502,
    "amount": 680,
    "balance_due": 0
  }
}

### 2.6 Sales Returns (Credit Notes)

- *List*: GET /returns?type=sales → { "success": true, "data": [...] }
- *Create*: POST /returns
- *Request Body*:
json
{
  "invoice_id": 502,
  "customer_id": 12,
  "return_date": "2026-12-13",
  "reason": "Damaged goods",
  "total_amount": 118,
  "items": [
    { "product_id": 45, "qty": 1, "rate": 100, "gst_rate": 18, "total": 118 }
  ]
}

- *Response*: { "success": true, "data": { "id": 10, "return_number": "CN-0010", "total_amount": 118 } }

### 2.7 E-Invoice (IRN), E-Way Bill & Delivery Challan

- *Generate IRN*: POST /compliance/einvoice/generate
  - Body: { "invoice_id": 503 }
  - Response: { "success": true, "data": { "irn": "a1b2c3...", "ack_no": "11223344", "ack_date": "2026-12-13", "qr_code": "data:image/png;base64,..." } }
- *Generate E-Way Bill*: POST /compliance/eway-bill/generate
  - Body: { "invoice_id": 503, "transporter_id": "33AA...", "vehicle_no": "TN01AB1234", "distance_km": 45, "transport_mode": "Road" }
  - Response: { "success": true, "data": { "eway_bill_no": "341000123456", "valid_upto": "2026-12-14 23:59:00" } }
- *Create Delivery Challan*: POST /compliance/delivery-challans
  - Body: { "challan_no": "DC-001", "customer_id": 12, "challan_date": "2026-12-13", "vehicle_no": "TN01AB1234", "items": [{ "product_id": 45, "qty": 10 }] }
  - Response: { "success": true, "data": { "id": 1, "challan_no": "DC-001", "status": "draft" } }

---

## 3. /sales/loyalty (BusinessLoyalty.jsx)

### 3.1 Get Loyalty Program Settings

- *Endpoint*: GET /loyalty/program-settings
- *Response*:
json
{
  "loyaltyEnabled": true,
  "customProgramName": "ClikZ Rewards",
  "loyaltyRsPer1Point": 100,
  "pointValueCurrency": 1,
  "minPointsToRedeem": 50,
  "maxPointsPerOrder": 500,
  "loyaltyMaxClaimPercent": 20,
  "enableTiers": true,
  "excludeTaxFromPoints": true,
  "birthdayBonusPoints": 100
}

### 3.2 Update Loyalty Program Settings

- *Endpoint*: PATCH /loyalty/program-settings
- *Request Body*:
json
{
  "loyaltyEnabled": true,
  "customProgramName": "ClikZ VIP Rewards",
  "loyaltyRsPer1Point": 50,
  "pointValueCurrency": 1
}

- *Response*:
json
{
  "success": true,
  "data": {
    "loyaltyEnabled": true,
    "customProgramName": "ClikZ VIP Rewards",
    "loyaltyRsPer1Point": 50,
    "pointValueCurrency": 1
  }
}

### 3.3 Get Loyalty Stats

- *Endpoint*: GET /loyalty/stats
- *Response*:
json
{
  "total_members": 145,
  "total_points_issued": 12500,
  "total_points_redeemed": 3200,
  "active_tiers": 3
}

### 3.4 List Loyalty Customers

- *Endpoint*: GET /loyalty/customers?search=&tier=&page=1&limit=50
- *Response*:
json
{
  "success": true,
  "data": [
    {
      "customer_id": 12,
      "name": "Rama Traders",
      "phone": "9876543210",
      "tier": "Gold",
      "points_balance": 450,
      "lifetime_points": 1200
    }
  ]
}

### 3.5 Adjust Customer Points

- *Endpoint*: POST /loyalty/customers/:customerId/adjust
- *Request Body*:
json
{
  "points": 100,
  "type": "credit",
  "reason": "Festival bonus"
}

- *Response*:
json
{
  "success": true,
  "data": {
    "customer_id": 12,
    "points_balance": 550
  }
}

### 3.6 List Loyalty Transactions

- *Endpoint*: GET /loyalty/transactions?customer_id=&page=1&limit=50
- *Response*:
json
{
  "success": true,
  "data": [
    {
      "id": 88,
      "customer_id": 12,
      "customer_name": "Rama Traders",
      "type": "credit",
      "points": 100,
      "reason": "Festival bonus",
      "created_at": "2026-12-13T10:00:00.000Z"
    }
  ]
}

---

## 4. /sales/customers (BusinessCRM.jsx)

### 4.1 List Customers

- *Endpoint*: GET /crm/customers?branch_id=1&search=&page=1&limit=50
- *Response*:
json
{
  "success": true,
  "data": [
    {
      "id": 12,
      "name": "Rama Traders",
      "phone": "9876543210",
      "email": "rama@example.com",
      "bnxmail": "rama@bnx.in",
      "gstin": "33AABCU9603R1ZM",
      "address": "123 Anna Salai",
      "city": "Chennai",
      "state": "Tamil Nadu",
      "pincode": "600002",
      "balance_due": 680,
      "credit_limit": 50000
    }
  ]
}

### 4.2 Create Customer

- *Endpoint*: POST /crm/customers
- *Request Body*:
json
{
  "name": "Rama Traders",
  "phone": "9876543210",
  "email": "<rama@example.com>",
  "bnxmail": "<rama@bnx.in>",
  "gstin": "33AABCU9603R1ZM",
  "address": "123 Anna Salai",
  "city": "Chennai",
  "state": "Tamil Nadu",
  "pincode": "600002",
  "opening_balance": 0,
  "credit_limit": 50000
}

- *Response*:
json
{
  "success": true,
  "data": {
    "id": 12,
    "name": "Rama Traders",
    "phone": "9876543210"
  }
}

### 4.3 Update / Delete Customer

- *Update*: PUT /crm/customers/:id (same body as Create Customer) → { "success": true, "data": { ... } }
- *Delete*: DELETE /crm/customers/:id → { "success": true, "message": "Customer deleted" }

### 4.4 Get Customer Ledger

- *Endpoint*: GET /crm/customers/:id/ledger?from_date=2026-12-01&to_date=2026-12-13
- *Response*:
json
{
  "success": true,
  "data": {
    "closing_balance": 680,
    "entries": [
      {
        "date": "2026-12-13",
        "type": "invoice",
        "reference": "INV-00502",
        "debit": 1180,
        "credit": 0,
        "balance": 1180
      },
      {
        "date": "2026-12-13",
        "type": "payment",
        "reference": "PAY-001",
        "debit": 0,
        "credit": 500,
        "balance": 680
      }
    ]
  }
}

### 4.5 Record Customer Payment

- *Endpoint*: POST /crm/customers/:id/payments
- *Request Body*:
json
{
  "amount": 680,
  "payment_mode": "Cash",
  "payment_date": "2026-12-13",
  "reference_no": "RCPT-001",
  "notes": "Cleared pending balance"
}

- *Response*:
json
{
  "success": true,
  "data": {
    "id": 15,
    "customer_id": 12,
    "amount": 680,
    "balance_due": 0
  }
}

### 4.6 Verify GSTIN

- *Endpoint*: POST /compliance/verify-gstin
- *Request Body*:
json
{
  "gstin": "33AABCU9603R1ZM"
}

- *Response*:
json
{
  "success": true,
  "data": {
    "gstin": "33AABCU9603R1ZM",
    "legal_name": "RAMA TRADERS PRIVATE LIMITED",
    "trade_name": "Rama Traders",
    "status": "Active",
    "address": "123 Anna Salai, Chennai, Tamil Nadu - 600002"
  }
}
