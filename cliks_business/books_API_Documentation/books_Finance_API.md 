# Finance Routes API Reference (Mobile App Developer Guide)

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

## 1. `/finance/accounting` (`BusinessAccounting.jsx`)

### Endpoints Used
| Method | Endpoint | Purpose |
| :--- | :--- | :--- |
| `GET` | `/settings` | Load accounting module settings |
| `PUT` | `/settings` | Enable/update accounting settings |
| `GET` | `/accounting/profit-loss` | Profit & Loss statement |
| `GET` | `/accounting/balance-sheet` | Balance Sheet |
| `GET` | `/accounting/ledger` | General Ledger entries |
| `POST` | `/accounting/ledger` | Record a new ledger/accounting entry |
| `GET` | `/accounting/expenses` | Accounting expenses |
| `GET` | `/accounting/bank-accounts` | List bank & cash accounts |
| `POST` | `/accounting/bank-accounts` | Create bank account |
| `PUT` | `/accounting/accounts/:id` | Update account details/balance |
| `DELETE` | `/accounting/accounts/:id` | Delete account |
| `POST` | `/accounting/accounts/:id/deposit` | Record deposit |
| `POST` | `/accounting/accounts/:id/withdraw` | Record withdrawal |
| `POST` | `/accounting/accounts/transfer` | Transfer between accounts |
| `GET` | `/purchases` | List purchases for payables |
| `GET` | `/billing/invoices` | List invoices for receivables |
| `POST` | `/billing/invoices/:invoiceId/payments` | Record invoice payment |
| `GET` | `/gst/reconciliations` | GST reconciliation summary |
| `GET` | `/crm/customers` | Customer list |

### Key Request Bodies & Responses
**`POST /accounting/ledger` Body:**
```json
{
  "entry_type": "income",
  "date": "2026-12-11",
  "amount": 15000,
  "category": "Sales",
  "mode": "UPI",
  "notes": "Client payment",
  "status": "Completed"
}
```
**`POST /accounting/bank-accounts` Body:**
```json
{
  "bank_name": "HDFC Bank",
  "account_holder": "Cliks Business",
  "account_number": "50200012345678",
  "ifsc": "HDFC0000123",
  "branch": "Main Branch",
  "current_balance": 50000
}
```
**`POST /accounting/accounts/:id/deposit` & `/withdraw` Body:**
```json
{ "amount": 5000, "notes": "Cash deposit", "date": "2026-12-11" }
```
**`POST /accounting/accounts/transfer` Body:**
```json
{ "from_acc_id": 1, "to_acc_id": 2, "amount": 5000, "notes": "Internal transfer" }
```
**`GET /accounting/profit-loss` Response:**
```json
{ "success": true, "data": { "totalIncome": 250000, "totalExpenses": 120000, "netProfit": 130000 } }
```

---

## 2. `/finance/expenses` (`BusinessExpenses.jsx`)

### Endpoints Used
| Method | Endpoint | Purpose |
| :--- | :--- | :--- |
| `GET` | `/expenses` | List all expenses |
| `POST` | `/expenses` | Create expense |
| `GET` | `/expenses/budgets` | List budgets |
| `POST` | `/expenses/budgets` | Create budget |
| `PUT` | `/expenses/budgets/:id` | Update budget |
| `DELETE` | `/expenses/budgets/:id` | Delete budget |
| `GET` | `/expenses/claims` | List staff expense claims |
| `POST` | `/expenses/claims` | Lodge new claim |
| `POST` | `/expenses/claims/:id/approve` | Approve claim |
| `POST` | `/expenses/claims/:id/reject` | Reject claim (`{ "reason": "..." }`) |
| `POST` | `/expenses/claims/:id/pay` | Pay/settle claim |
| `DELETE` | `/expenses/claims/:id` | Delete claim |
| `GET` | `/expenses/recurring` | List recurring expenses |
| `POST` | `/expenses/recurring` | Create recurring expense |
| `PUT` | `/expenses/recurring/:id` | Update recurring expense |
| `DELETE` | `/expenses/recurring/:id` | Delete recurring expense |
| `POST` | `/expenses/recurring/:id/send-reminder` | Send reminder (`{ "channel": "whatsapp" }`) |
| `GET` | `/staffing/employees` | List employees for claims |

### Key Request Bodies & Responses
**`POST /expenses` Body:**
```json
{
  "title": "Office Rent",
  "category": "Rent",
  "amount": 15000,
  "date": "2026-12-11",
  "payment_mode": "Bank Transfer",
  "notes": "December rent"
}
```
**`POST /expenses/budgets` Body:**
```json
{ "category": "Marketing", "limit_amount": 50000, "period": "monthly" }
```
**`POST /expenses/recurring` Body:**
```json
{ "title": "Internet Bill", "category": "Utilities", "amount": 1500, "frequency": "monthly", "next_due_date": "2026-12-15" }
```
**`GET /expenses` Response:**
```json
{
  "success": true,
  "data": [
    { "id": 1, "title": "Office Rent", "category": "Rent", "amount": 15000, "date": "2026-12-11", "payment_mode": "Bank Transfer" }
  ]
}
```

---

## 3. `/finance/gst` (`BusinessGST.jsx`)

### Endpoints Used
| Method | Endpoint | Purpose |
| :--- | :--- | :--- |
| `GET` | `/gst/invoices` | List GST invoices |
| `POST` | `/gst/invoices` | Generate GST invoice |
| `DELETE` | `/gst/invoices/:id` | Delete GST invoice |
| `GET` | `/gst/reconciliations` | List GSTR-2A/2B reconciliations |
| `POST` | `/gst/reconciliations` | Run GST reconciliation |
| `GET` | `/gst/gstr3b` | Fetch GSTR-3B summary |
| `GET` | `/gst/gstr9?fy=2025-26` | Fetch GSTR-9 annual return |
| `GET` | `/gst/eways` | List E-Way bills |
| `POST` | `/compliance/eway-bill` | Generate E-Way bill |
| `GET` | `/gst/settings` | Get GSTIN & filing settings |
| `GET` | `/profile` | Business profile (GSTIN, address) |
| `GET` | `/billing/invoices` | Billing invoices |
| `GET` | `/inventory` | Inventory items for HSN/tax |
| `GET` | `/crm/customers` | Customers |
| `POST` | `/crm/customers` | Quick-add customer |
| `GET` | `/suppliers` | Suppliers |

### Key Request Bodies & Responses
**`POST /gst/invoices` Body:**
```json
{
  "customer_name": "Ramesh",
  "customer_gstin": "27AAAAA0000A1Z5",
  "invoice_date": "2026-12-11",
  "items": [
    { "name": "Product A", "hsn_code": "4802", "quantity": 2, "rate": 500, "gst_percentage": 18 }
  ],
  "total_amount": 1180
}
```
**`POST /compliance/eway-bill` Body:**
```json
{
  "invoice_number": "INV-001",
  "transporter_name": "BlueDart",
  "vehicle_number": "MH12AB1234",
  "distance_km": 120
}
```
**`GET /gst/gstr3b` Response:**
```json
{
  "success": true,
  "data": { "outwardTaxable": 100000, "cgst": 9000, "sgst": 9000, "igst": 0, "itcAvailable": 4500 }
}
```

---

## 4. `/finance/fintech` (`BusinessCA.jsx`)

### Endpoints Used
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