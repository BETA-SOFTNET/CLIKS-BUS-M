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
