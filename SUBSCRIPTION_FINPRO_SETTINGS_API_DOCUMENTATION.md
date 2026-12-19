# Cliks Business — Subscription, Fin-Pro & Settings API Documentation

> **Base URL**: `https://api.cliksbusiness.com/api/v1`  
> **Required Headers**:
> ```json
> {
>   "Authorization": "Bearer <access_token>",
>   "x-branch-id": "<branch_id>",
>   "Content-Type": "application/json"
> }
> ```

---

## 1. Subscription (`/subscription` — `BusinessSubscription.jsx`)

### 1.1 Get Trial Config
- **Endpoint**: `GET /public/trial-config`
- **Response**:
```json
{
  "success": true,
  "data": {
    "default_trial_days": 14,
    "trial_enabled": true
  }
}
```

### 1.2 Activate Trial Period
- **Endpoint**: `POST /profile/start-trial`
- **Request Body**: `{}`
- **Response**:
```json
{
  "success": true,
  "data": {
    "tier": "Trial Plan",
    "trial_days": 14,
    "expires_at": "2027-01-01T00:00:00.000Z"
  }
}
```

### 1.3 Create a Cashfree order

The Flutter app uses the Cliks API at `https://cliksbusiness.com/api/v1`. The site root serves the web app. Monthly and yearly pricing buy a fixed access period through [Cashfree standard checkout](https://www.cashfree.com/devstudio/preview/pg/mobile/hybrid).

- **Endpoint**: `POST /payments/create-order`
- **Request Body**:
```json
{
  "amount": 10788,
  "planName": "Standard Plan",
  "billingCycle": "yearly",
  "customerName": "Sridharan",
  "customerEmail": "user@bnxmail.com",
  "customerPhone": "9876543210"
}
```
- **Response**:
```json
{
  "success": true,
  "data": {
    "order_id": "order_123456",
    "payment_session_id": "session_abc123...",
    "mode": "production",
    "cf_environment": "production"
  }
}
```

### 1.4 Verify the order and activate the plan

- **Endpoint**: `POST /payments/verify`
- **Request Body**:
```json
{
  "order_id": "order_123456",
  "planName": "Standard Plan"
}
```
- **Response**:
```json
{
  "success": true,
  "data": {
    "status": "PAID",
    "tier": "Standard Plan",
    "expires_at": "2027-12-18T00:00:00.000Z"
  }
}
```


Flutter passes the backend's order ID and payment session ID to Cashfree. The SDK callback prompts verification of that order. Access is updated only after Cliks returns `PAID` with a tier and expiry. Pending orders and unresolved verification errors retain their references for retry or support.

---

## 2. Fin-Pro (`/ca` — `BusinessCA.jsx`)

### 2.1 ICAI Verification & Fin-Pro Subscription
- **Get Verification Status**: `GET /ca/icai-verification` → `{ "success": true, "data": { "status": "VERIFIED", "membershipNo": "123456", "fullName": "CA Name" } }`
- **Submit ICAI Verification**: `POST /ca/icai-verification`
  - Request Body: `{ "membershipNo": "123456", "fullName": "CA Name", "firmName": "ABC & Co", "copNumber": "COP9988" }`
  - Response: `{ "success": true, "data": { "status": "PENDING" } }`
- **Activate Fin-Pro Subscription**: `POST /ca/activate-finpro`
  - Request Body: `{ "plan": "Fin-Pro Solo" }`
  - Response: `{ "success": true, "data": { "active": true, "plan": "Fin-Pro Solo" } }`

### 2.2 Clients, Invitations & Audit Sessions
- **List Clients**: `GET /ca/clients` → `{ "success": true, "data": [{ "id": 1, "name": "Rama Traders", "email": "rama@bnxmail.com", "gstin": "33AABCU9603R1ZM" }] }`
- **Add Client**: `POST /ca/clients`
  - Request Body: `{ "name": "Rama Traders", "email": "rama@bnxmail.com", "gstin": "33AABCU9603R1ZM" }`
  - Response: `{ "success": true, "data": { "id": 1 } }`
- **Send / Accept / Revoke Invitation**:
  - `POST /ca/invitations` (Body: `{ "email": "finpro@firm.com", "role": "auditor" }`) → `{ "success": true }`
  - `GET /ca/invitations/incoming` | `GET /ca/invitations/outgoing`
  - `POST /ca/invitations/:id/accept` | `DELETE /ca/invitations/:id`
- **Tasks & Document Requests**:
  - `GET /ca/tasks` | `POST /ca/tasks` (Body: `{ "title": "GSTR-3B Review", "client_id": 1, "due_date": "2026-12-20" }`) | `PUT /ca/tasks/:id`
  - `GET /ca/requests` | `POST /ca/requests` (Body: `{ "client_id": 1, "document_name": "Bank Statement", "due_date": "2026-12-22", "priority": "high" }`)
- **Compliance Scan & TDS**:
  - `POST /ca/compliance-scan` (Body: `{ "client_id": 1 }`) → `{ "success": true, "data": { "score": 92, "issues": [] } }`
  - `GET /ca/tds` | `POST /ca/tds` | `PUT /ca/tds/:id` | `DELETE /ca/tds/:id`
- **Professional Invoices**:
  - `GET /ca/invoices` | `POST /ca/invoices` (Body: `{ "client_id": 1, "amount": 5000, "description": "Monthly Audit Fee" }`) | `POST /ca/invoices/:id/pay`

---

## 3. Settings & Customization (`/settings` & `/customization`)

### 3.1 Get User / Business Settings
- **Endpoint**: `GET /settings`
- **Response**:
```json
{
  "success": true,
  "data": {
    "invoicePrefix": "INV",
    "thermalFormat": "80mm",
    "allowCreditSales": true,
    "showProductPictures": true,
    "kioskMode": false,
    "ewayBill": true
  }
}
```

### 3.2 Update Settings
- **Endpoint**: `PUT /settings` (or `PATCH /settings`)
- **Request Body**:
```json
{
  "invoicePrefix": "INV",
  "thermalFormat": "80mm",
  "allowCreditSales": false,
  "showProductPictures": true
}
```
- **Response**:
```json
{
  "success": true,
  "data": {
    "invoicePrefix": "INV",
    "thermalFormat": "80mm",
    "allowCreditSales": false,
    "showProductPictures": true
  }
}
```

### 3.3 Get & Update Business Profile
- **Get Profile**: `GET /profile` → `{ "success": true, "data": { "business_name": "Rama Traders", "gstin": "33AABCU9603R1ZM", "phone": "9876543210", "address": "123 Anna Salai" } }`
- **Update Profile**: `PUT /profile`
  - Request Body: `{ "business_name": "Rama Traders", "gstin": "33AABCU9603R1ZM", "phone": "9876543210", "address": "123 Anna Salai" }`
  - Response: `{ "success": true, "data": { ... } }`
