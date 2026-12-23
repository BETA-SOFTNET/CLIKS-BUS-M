# Cliks Business — Branch Module API Reference (Public & Private)

**Base URLs**
- **Production:** `https://api.cliksbusiness.com/api/v1`
- **Test / Sandbox:** `https://api-test.cliksbusiness.com/api/v1`

**Authentication**
- **Public APIs (`/public/branches`):** No Bearer token. Pass `email` in query params (`GET`/`DELETE`) or JSON body (`POST`/`PUT`).
- **Private APIs (`/branches`):** Requires `Authorization: Bearer <accessToken>` header.

**Standard Error Response**
```json
{
  "success": false,
  "error": {
    "code": "SERVER_ERROR",
    "message": "Human-readable error message"
  }
}
```

---

## 1. Public Branch APIs (`/public/branches`)

> **Important:** In `POST /public/branches` and `PUT /public/branches/:id`, `req.body.email` is used by `resolveUserByEmail` to look up the business owner account (`users.email`).

### 1.1 List All Branches (Public)
- **Method & Path:** `GET /api/v1/public/branches?email=owner@example.com`
- **Response (`200 OK`):**
```json
{
  "success": true,
  "message": "Branches retrieved successfully",
  "data": [
    {
      "id": 1,
      "user_id": 26,
      "name": "Main Showroom",
      "code": "BR-001",
      "invoice_prefix": "BR--",
      "address": "123 MG Road",
      "city": "Bengaluru",
      "state": "Karnataka",
      "pincode": "560001",
      "phone": "9876543210",
      "email": "owner@example.com",
      "gstin": "29ABCDE1234F1Z5",
      "is_main_branch": 1,
      "status": "active",
      "active_products_count": 12,
      "total_stock_quantity": 250,
      "is_assigned": true
    }
  ]
}
```

### 1.2 Get Branch by ID (Public)
- **Method & Path:** `GET /api/v1/public/branches/:id?email=owner@example.com`
- **Response (`200 OK`):**
```json
{
  "success": true,
  "message": "Branch details retrieved",
  "data": {
    "id": 1,
    "user_id": 26,
    "name": "Main Showroom",
    "code": "BR-001",
    "invoice_prefix": "BR--",
    "address": "123 MG Road",
    "city": "Bengaluru",
    "state": "Karnataka",
    "pincode": "560001",
    "phone": "9876543210",
    "email": "owner@example.com",
    "gstin": "29ABCDE1234F1Z5",
    "is_main_branch": 1,
    "status": "active",
    "today_sales": 0
  }
}
```

### 1.3 Create Branch (Public)
- **Method & Path:** `POST /api/v1/public/branches`
- **Body:**
```json
{
  "email": "owner@example.com",
  "name": "Chennai Branch",
  "code": "CHN-01",
  "invoice_prefix": "CHN-",
  "address": "45 Anna Salai",
  "city": "Chennai",
  "state": "Tamil Nadu",
  "pincode": "600002",
  "phone": "9876543210",
  "gstin": "33ABCDE1234F1Z5",
  "is_main_branch": false
}
```
- **Response (`201 Created`):**
```json
{
  "success": true,
  "message": "Branch created successfully",
  "data": {
    "id": 2,
    "user_id": 26,
    "name": "Chennai Branch",
    "code": "CHN-01",
    "invoice_prefix": "CHN-",
    "address": "45 Anna Salai",
    "city": "Chennai",
    "state": "Tamil Nadu",
    "pincode": "600002",
    "phone": "9876543210",
    "email": "owner@example.com",
    "gstin": "33ABCDE1234F1Z5",
    "is_main_branch": 0,
    "status": "active"
  }
}
```

### 1.4 Update Branch (Public)
- **Method & Path:** `PUT /api/v1/public/branches/:id`
- **Body:**
```json
{
  "email": "owner@example.com",
  "name": "Chennai Flagship",
  "address": "50 Anna Salai",
  "city": "Chennai",
  "state": "Tamil Nadu",
  "pincode": "600002",
  "phone": "9876543210",
  "gstin": "33ABCDE1234F1Z5",
  "is_main_branch": false
}
```
- **Response (`200 OK`):**
```json
{
  "success": true,
  "message": "Branch updated successfully",
  "data": {
    "id": 2,
    "name": "Chennai Flagship",
    "status": "active"
  }
}
```

### 1.5 Delete / Deactivate Branch (Public)
- **Method & Path:** `DELETE /api/v1/public/branches/:id?email=owner@example.com`
- **Response (`200 OK`):**
```json
{
  "success": true,
  "message": "Branch deactivated successfully",
  "data": null
}
```

---

## 2. Private Branch APIs (`/branches` — Bearer Token Required)

### 2.1 Branch CRUD
- `GET /api/v1/branches` — same response as `1.1`
- `GET /api/v1/branches/:id` — same response as `1.2`
- `POST /api/v1/branches` — same body/response as `1.3` (`email` is optional branch contact email; owner resolved from JWT)
- `PUT /api/v1/branches/:id` — same body/response as `1.4` (`email` optional)
- `DELETE /api/v1/branches/:id` — same response as `1.5`

---

### 2.2 Branch Stock & Inter-Branch Transfers

#### Get Branch Stock
- **Method & Path:** `GET /api/v1/branches/:id/stock`
- **Response (`200 OK`):**
```json
{
  "success": true,
  "message": "Branch stock fetched successfully",
  "data": [
    {
      "product_id": 10,
      "name": "Cotton Shirt - L",
      "sku": "SHIRT-L",
      "quantity": 25,
      "low_stock_threshold": 5,
      "rack_location": "A1"
    }
  ]
}
```

#### Get Branch Low-Stock Items
- **Method & Path:** `GET /api/v1/branches/:id/low-stock`
- **Response (`200 OK`):** `{ "success": true, "data": [ ... ], "message": "..." }`

#### Adjust Branch Stock
- **Method & Path:** `POST /api/v1/branches/stock/adjust`
- **Body:**
```json
{
  "branch_id": 2,
  "product_id": 10,
  "quantity": 40,
  "low_stock_threshold": 5,
  "rack_location": "B2"
}
```
- **Response (`200 OK`):**
```json
{
  "success": true,
  "message": "Stock updated successfully",
  "data": {
    "branch_id": 2,
    "product_id": 10,
    "quantity": 40
  }
}
```

#### Create Stock Transfer
- **Method & Path:** `POST /api/v1/branches/transfers`
- **Body:**
```json
{
  "from_branch_id": 1,
  "to_branch_id": 2,
  "transfer_type": "FORWARD",
  "notes": "Weekly replenishment",
  "items": [
    { "product_id": 10, "quantity": 5 }
  ]
}
```
- **Response (`200 OK`):** `{ "success": true, "data": { "id": 15, ... }, "message": "..." }`

#### Return Stock to Main Branch
- **Method & Path:** `POST /api/v1/branches/transfers/return-to-main`
- **Body:**
```json
{
  "from_branch_id": 2,
  "to_branch_id": 1,
  "return_reason": "Damaged / Dead Stock",
  "notes": "2 damaged pieces",
  "items": [
    { "product_id": 10, "quantity": 2 }
  ]
}
```
- **Response (`200 OK`):** `{ "success": true, "data": { ... }, "message": "..." }`

#### List Transfer History
- **Method & Path:** `GET /api/v1/branches/transfers`
- **Response (`200 OK`):**
```json
{
  "success": true,
  "message": "Transfer history retrieved",
  "data": [ ... ]
}
```

#### Auto-Requisition Low Stock
- **Method & Path:** `POST /api/v1/branches/:id/auto-requisition`
- **Body (optional `items`):**
```json
{
  "items": [
    { "product_id": 10, "quantity": 10 }
  ]
}
```
- **Response (`200 OK`):** `{ "success": true, "data": { ... }, "message": "..." }`

---

### 2.3 Showroom Promotions

#### Request Promotion
- **Method & Path:** `POST /api/v1/branches/promotions/request`
- **Body:** `{ "branch_id": 2, "title": "Weekend Sale", "discount_percentage": 10, ... }`
- **Response (`200 OK`):** `{ "success": true, "data": { ... }, "message": "..." }`

#### List Promotions / Active Promotions
- `GET /api/v1/branches/promotions` → `"Showroom promotions retrieved successfully"`
- `GET /api/v1/branches/:id/active-promotions` → `"Active showroom promotions retrieved"`

#### Update Promotion Status
- **Method & Path:** `PUT /api/v1/branches/promotions/:id/status`
- **Body:**
```json
{
  "status": "APPROVED",
  "rejection_reason": ""
}
```
- **Response (`200 OK`):** `{ "success": true, "data": { ... }, "message": "..." }`

#### Delete Promotion
- **Method & Path:** `DELETE /api/v1/branches/promotions/:id`
- **Response (`200 OK`):**
```json
{
  "success": true,
  "message": "Promotion deleted successfully",
  "data": { "id": "1" }
}
```

---

### 2.4 Cross-Branch Customers & Store Credit

#### List Cross-Branch Customers
- **Method & Path:** `GET /api/v1/branches/customers/cross-branch`
- **Response (`200 OK`):** `{ "success": true, "data": [ ... ], "message": "..." }`

#### Issue Cross-Branch Store Credit
- **Method & Path:** `POST /api/v1/branches/customers/:id/store-credit`
- **Body:** `{ "amount": 500, "branch_id": 2, "notes": "Exchange credit" }`
- **Response (`200 OK`):** `{ "success": true, "data": { ... }, "message": "..." }`

#### Get Customer Cross-Branch History
- **Method & Path:** `GET /api/v1/branches/customers/:id/history`
- **Response (`200 OK`):** `{ "success": true, "data": { ... }, "message": "..." }`
