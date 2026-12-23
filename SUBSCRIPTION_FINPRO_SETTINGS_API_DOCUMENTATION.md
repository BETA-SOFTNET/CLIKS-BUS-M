# Cliks Business — Subscription, Fin-Pro & Settings API Documentation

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

### 1.5 Recurring subscription checkout for Android and iOS

The Cashfree Flutter subscription SDK uses a mandate session. The existing order endpoints in sections 1.3 and 1.4 buy fixed-term access. The Cliks recurring endpoints are a backend dependency. The following is the client contract for that integration.

Set both paths in the Flutter build when the Cliks backend owner confirms they are available:

- `CLIKS_SUBSCRIPTION_CREATE_PATH` is an authenticated POST path relative to the existing Cliks API base. The app sends `planName`, `billingCycle` (`monthly` or `yearly`), `customerName`, `customerEmail`, and `customerPhone`. Resolve and validate the plan and price on the backend. Return `{"success":true,"data":{"subscription_id":"...","subscription_session_id":"...","cf_environment":"sandbox"}}`. Use `production` for a production session.
- `CLIKS_SUBSCRIPTION_VERIFY_PATH` is an authenticated POST path relative to the same base. The app sends `{"subscription_id":"..."}`. Verify ownership and query Cashfree on the server. Return `{"success":true,"data":{"status":"ACTIVE","tier":"Standard Plan","expires_at":"2027-12-18T00:00:00.000Z"}}` only once Cliks has granted that account access. Return the current status without activation fields while authorization or payment is pending. Keep the verified entitlement available via `GET /profile`.

Verification should be safe to repeat. The backend should handle renewal and cancellation events and deduplicate mandate creation and entitlement updates. Keep Cashfree credentials on the backend. The app stores the pending reference before opening checkout and routes it back to the matching verification endpoint.

With neither recurring path set, the app uses fixed-term checkout. Build environments with both paths set use native mandate checkout. The project already resolves the iOS Cashfree SDK through Swift Package Manager and declares the UPI URL schemes in `Runner/Info.plist`.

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

## Endpoints Used

| Method | Endpoint | Purpose |
| :--- | :--- | :--- |
| `GET` | `/ca/icai-verification` | Get ICAI / FinPro verification status |
| `POST` | `/ca/icai-verification` | Submit ICAI verification |
| `POST` | `/ca/finpro/activate` | Activate FinPro subscription (`{ "planName": "..." }`) |
| `GET` | `/ca/team/permissions` | Get team permissions |
| `GET` | `/ca/team/members` | List team members |
| `GET` | `/ca/team/requests` | List team join requests |
| `POST` | `/ca/team/requests` | Invite team member (`{ "email": "...", "role": "..." }`) |
| `POST` | `/ca/team/requests/:id/accept` | Accept team request |
| `POST` | `/ca/team/requests/:id/reject` | Reject team request |
| `DELETE` | `/ca/team/members/:id` | Remove team member |
| `GET` | `/ca/clients` | List connected CA/fintech clients |
| `GET` | `/ca/requests` | List client requests |
| `GET` | `/ca/invitations/outgoing` | Outgoing invitations |
| `GET` | `/ca/invitations/incoming` | Incoming invitations |
| `GET` | `/ca/tasks` | List audit/compliance tasks |
| `GET` | `/ca/audit-sessions` | List audit sessions |
| `POST` | `/ca/audit-sessions` | Create audit session |
| `GET` | `/ca/invoices` | List professional invoices |
| `POST` | `/ca/invoices` | Generate professional invoice |
| `POST` | `/ca/invoices/:id/pay` | Pay professional invoice (`{ "paymentMethod": "UPI" }`) |
| `GET` | `/ca/earnings` | Earnings dashboard |
| `GET` | `/ca/payments/history` | Payment history |
| `GET` | `/ca/timesheets` | Timesheets |
| `GET` | `/ca/folders` & `/ca/files` | Document vault folders & files |
| `GET` | `/ca/clients/:clientId/documents` | Client workpaper documents |
| `GET` | `/ca/tds-history` | TDS calculation history |
| `POST` | `/ca/tds-history` | Save TDS calculation |
| `PUT` | `/ca/tds-history/:id` | Update TDS calculation |
| `DELETE` | `/ca/tds-history/:id` | Delete TDS calculation |
| `GET` | `/ca/rule11-logs` | Rule 11 audit logs |
| `GET` | `/ca/chat/unread-count` | Unread chat count |
| `GET` | `/ca/chat/:partnerId` | Get chat messages |
| `POST` | `/ca/chat` | Send chat message (`{ "receiverId": 12, "message": "..." }`) |

### Key Request Bodies & Responses

**`POST /ca/tds-history` Body:**

```json
{ "section": "194J", "amount": 50000, "tds_rate": 10, "tds_amount": 5000, "net_payable": 45000 }
```

**`POST /ca/invoices` Body:**

```json
{ "client_id": 5, "title": "GST Audit Fee", "amount": 15000, "due_date": "2026-12-20" }
```

**`GET /ca/earnings` Response:**

```json
{ "success": true, "data": { "totalEarnings": 120000, "pendingInvoices": 25000, "completedAudits": 14 } }
```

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
