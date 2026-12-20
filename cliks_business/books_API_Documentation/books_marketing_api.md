# Cliks Business — Marketing API Documentation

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

## 1. `/marketing` (`BusinessMarketing.jsx`)

### 1.1 Campaigns

- **List Campaigns**: `GET /marketing/campaigns`
  - Response: `{ "success": true, "data": [{ "id": 1, "name": "Diwali Offer", "channel": "email", "status": "sent", "sent_count": 120 }] }`
- **Create Campaign**: `POST /marketing/campaigns`
  - Request Body:

    ```json
    {
      "name": "Diwali Offer",
      "channel": "email",
      "subject": "Flat 20% Off!",
      "body": "Use code DIWALI20 on your next order.",
      "target_audience": "all_customers",
      "scheduled_at": "2026-12-16T10:00:00Z"
    }
    ```

  - Response: `{ "success": true, "data": { "id": 1, "name": "Diwali Offer", "status": "draft" } }`
- **Update / Delete / Launch Campaign**:
  - `PUT /marketing/campaigns/:id` (same body) → `{ "success": true, "data": { ... } }`
  - `DELETE /marketing/campaigns/:id` → `{ "success": true }`
  - `POST /marketing/campaigns/:id/launch` → `{ "success": true, "status": "sent" }`

### 1.2 Templates

- **List Templates**: `GET /marketing/templates` → `{ "success": true, "data": [{ "id": 1, "name": "Welcome", "subject": "...", "body": "..." }] }`
- **Create / Update / Delete Template**:
  - `POST /marketing/templates` (Body: `{ "name": "Welcome", "subject": "Welcome!", "body": "..." }`) → `{ "success": true, "data": { "id": 1 } }`
  - `PUT /marketing/templates/:id` → `{ "success": true }`
  - `DELETE /marketing/templates/:id` → `{ "success": true }`

### 1.3 Automations & ROI Analytics

- **List Automations**: `GET /marketing/automations` → `{ "success": true, "data": [...] }`
- **Create / Update / Delete / Toggle / Trigger Automation**:
  - `POST /marketing/automations` (Body: `{ "name": "Birthday Wish", "trigger_event": "customer_birthday", "template_id": 1 }`) → `{ "success": true, "data": { "id": 5 } }`
  - `PUT /marketing/automations/:id` | `DELETE /marketing/automations/:id`
  - `PATCH /marketing/automations/:id/toggle` → `{ "success": true, "is_active": true }`
  - `POST /marketing/automations/:id/trigger` → `{ "success": true }`
- **ROI Analytics**: `GET /marketing/roi-analytics` → `{ "success": true, "data": { "total_spent": 5000, "revenue_generated": 45000, "roi_percent": 800 } }`

### 1.4 Bulk Email Send

- **Endpoint**: `POST /mail/bulk-send`
- **Request Body**: `{ "recipients": ["a@bnxmail.com", "b@bnxmail.com"], "subject": "Offer", "body": "..." }`
- **Response**: `{ "success": true, "sent": 2 }`

---
