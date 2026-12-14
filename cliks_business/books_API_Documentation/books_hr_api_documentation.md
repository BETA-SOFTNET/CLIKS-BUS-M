# Cliks Business — HR Module API Documentation (with Request Body & Response)

> *Base URL*: <https://api.cliksbusiness.com/api/v1>  
> *Required Headers*:
> json
> {
> "Authorization": "Bearer <access_token>",
> "x-branch-id": "<branch_id>",
> "Content-Type": "application/json"
> }
>

---

## 1. /hr/staff (BusinessStaffing.jsx)

### 1.1 List Employees

- *Endpoint*: GET /staffing/employees?branch_id=1
- *Response*:
json
{
  "success": true,
  "data": [
    {
      "id": 14,
      "name": "Arun Kumar",
      "email": "arun@company.com",
      "phone": "9876543210",
      "role": "Sales Executive",
      "department": "Sales",
      "joining_date": "2026-01-15",
      "base_salary": 25000,
      "status": "active"
    }
  ]
}

### 1.2 Create Employee

- *Endpoint*: POST /staffing/employees
- *Request Body*:
json
{
  "name": "Arun Kumar",
  "email": "<arun@company.com>",
  "phone": "9876543210",
  "role": "Sales Executive",
  "department": "Sales",
  "joining_date": "2026-01-15",
  "base_salary": 25000,
  "bank_account": "1234567890",
  "ifsc": "HDFC0001234"
}

- *Response*: { "success": true, "data": { "id": 14, "name": "Arun Kumar", "status": "active" } }

### 1.3 Update / Delete Employee

- *Update*: PUT /staffing/employees/:id (same body as Create Employee) → { "success": true, "data": { ... } }
- *Delete*: DELETE /staffing/employees/:id → { "success": true, "message": "Employee removed" }
- *Update Performance*: PATCH /staffing/employees/:id/performance
  - Body: { "rating": 4.5, "review_notes": "Consistent target achiever" }
  - Response: { "success": true, "data": { "id": 14, "rating": 4.5 } }

### 1.4 Attendance Logs & Punch

- *Get Logs*: GET /attendance/logs?date=2026-12-14
  - Response: { "success": true, "data": [{ "id": 1, "employee_id": 14, "punch_in": "09:05:00", "punch_out": "18:10:00", "status": "present" }] }
- *Create Punch*: POST /attendance/punch
  - Body: { "employee_id": 14, "type": "in", "timestamp": "2026-12-14T09:05:00Z" }
  - Response: { "success": true, "data": { "id": 1, "status": "present" } }

### 1.5 Staff Expense Claims

- *List Claims*: GET /expenses/claims → { "success": true, "data": [{ "id": 5, "employee_id": 14, "amount": 1200, "category": "Travel", "status": "pending" }] }
- *Lodge Claim*: POST /expenses/claims
  - Body: { "employee_id": 14, "amount": 1200, "category": "Travel", "description": "Client visit", "receipt_url": "https://..." }
  - Response: { "success": true, "data": { "id": 5, "status": "pending" } }
- *Approve / Reject / Pay Claim*:
  - POST /expenses/claims/:id/approve → { "success": true, "status": "approved" }
  - POST /expenses/claims/:id/reject (Body: { "reason": "Missing bill" }) → { "success": true, "status": "rejected" }
  - POST /expenses/claims/:id/pay (Body: { "payment_mode": "Bank Transfer" }) → { "success": true, "status": "paid" }

---
