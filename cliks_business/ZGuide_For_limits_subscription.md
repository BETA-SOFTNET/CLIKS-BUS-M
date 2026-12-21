# Cliks Business Mobile App — Subscription, Add-Ons Cart, Cashfree Checkout & Feature Gating Guide

Implement the complete **Cliks Business 5-Tier Subscription System** in the mobile app using our existing REST APIs. Because subscription limits and feature locks are currently enforced on the client side, the mobile app must implement the exact tier pricing, add-ons cart, Cashfree payment flow (+18% GST), and client-side feature/quota checks described below.

---

## 1. Backend APIs to Use

All requests require `Authorization: Bearer <token>` and base URL `https://api.cliksbusiness.com/api/v1` (or `https://api-test.cliksbusiness.com/api/v1` for staging).

### A. Fetch User & Active Subscription
- `GET /auth/me` or `GET /profile`
- Read from response `data`:
  - `tier` (e.g. `"Free Plan"`, `"Trial Plan"`, `"Starter Plan"`, `"Micro Plan"`, `"Standard Plan"`, `"Growth Plan"`, `"Elite Suite"`)
  - `subscription_days_remaining` (number)
  - `trial_used` (boolean), `trial_expired` (boolean)
  - `active_subscriptions.business`:
    ```json
    {
      "active": true,
      "plan": "Standard Plan",
      "duration_days": 365,
      "startDate": "2026-12-19T12:00:00.000Z",
      "expiryDate": "2027-12-19T12:00:00.000Z",
      "valid_until": "2027-12-19T12:00:00.000Z",
      "addons": [
        { "id": "extra_sub_ids", "name": "Extra Sub IDs", "quantity": 2, "unitPrice": 1428 }
      ],
      "totalPaid": 16099.92,
      "gstAmount": 2455.92
    }
    ```

### B. Free Trial
- `GET /profile/trial-config` -> returns `{ default_trial_days, trial_enabled }`
- `POST /profile/start-trial` -> activates the trial on the user's account and returns updated user/subscription.

### C. Create Cashfree Payment Order (Plan + Add-ons + 18% GST)
- **Step 1 (Calculate Totals)**:
  - `planBase` = selected plan's annual price (excl. GST)
  - `addonsSubtotal` = sum of `(addon.unitPriceYearly * quantity)` for selected add-ons
  - `subtotalExclGst` = `planBase + addonsSubtotal`
  - `gstAmount` = `Math.round(subtotalExclGst * 0.18 * 100) / 100`
  - `totalWithGst` = `Math.round((subtotalExclGst + gstAmount) * 100) / 100`
  - Note: Display **"All prices are exclusive of 18% GST"** on the plan cards and comparison matrix, and show the GST breakdown in the checkout cart summary.
- **Step 2 (Create Order)**:
  - `POST /payments/create-order`
  - Body:
    ```json
    {
      "amount": 12729.84,
      "orderId": "SUB_1797660000000_123",
      "currency": "INR",
      "planName": "Standard Plan",
      "addons": [
        { "id": "extra_sub_ids", "name": "Extra Sub IDs", "quantity": 1, "unitPrice": 1428 }
      ],
      "subtotalExclGst": 10788,
      "gstAmount": 1941.84
    }
    ```
  - Response `data` includes `payment_session_id` and `mode` (`"sandbox"` or `"production"`).
- **Step 3 (Open Cashfree Mobile SDK)**:
  - Launch Cashfree Checkout using `payment_session_id` and `mode`.
- **Step 4 (Activate Plan & Save Add-ons on Payment Success)**:
  - Note: If the user is upgrading from an active `Trial Plan`, preserve their remaining trial days: `totalDurationDays = 365 + remainingTrialDays`.
  - `PUT /profile`
  - Body:
    ```json
    {
      "tier": "Standard Plan",
      "subscription_days_remaining": 365,
      "active_subscriptions": {
        "business": {
          "active": true,
          "plan": "Standard Plan",
          "startDate": "<ISO_NOW>",
          "expiryDate": "<ISO_EXPIRY>",
          "valid_until": "<ISO_EXPIRY>",
          "updated_at": "<ISO_NOW>",
          "addons": [
            { "id": "extra_sub_ids", "name": "Extra Sub IDs", "quantity": 1, "unitPrice": 1428 }
          ],
          "totalPaid": 12729.84,
          "gstAmount": 1941.84
        }
      }
    }
    ```
  - Re-fetch `/profile` or `/auth/me` after `PUT /profile` to update local user state.

---

## 2. 5-Tier Plans & Numeric Limits (All Prices Exclusive of 18% GST)

| Tier | Plan Name | Monthly | Annual (Excl. GST) | Sub-IDs | Sales Invoices/yr | Purchase Bills/yr | E-Invoicing/yr | E-Way Bills/yr | Staff | Bank Accounts | Warehouses |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | `Starter Plan` | ₹250 | ₹3,000 | 0 (Locked) | 5,000 | 2,500 | 0 (Excluded) | 0 (Excluded) | 0 (Locked) | 0 (Locked) | 0 (Locked) |
| 2 | `Micro Plan` | ₹583 | ₹6,996 | 0 (Locked) | 15,000 | 7,500 | 0 (Excluded) | 0 (Excluded) | 5 | 1 | 0 (Locked) |
| 3 | `Standard Plan` | ₹899 | ₹10,788 | 1 | 30,000 | 15,000 | 3,600 | 1,080 | 10 | 3 | 1+ |
| 4 | `Growth Plan` | ₹1,499 | ₹17,988 | 3 | 50,000 | 25,000 | 7,200 | 1,800 | 25 | 5 | 5 |
| 5 | `Elite Suite` | ₹2,499 | ₹29,988 | 5 | 1,00,000 | 50,000 | 10,800 | 3,600 | 100 | 10 | 10 |

- **Trial Plan**: Unlocks all Elite features for the trial duration.
- **Free Plan**: Blocks paid modules and redirects to the Subscription screen.
- **GSTIN Validation** is removed from all plans.
- **E-Way Bill & E-Invoice settings UI**: Only show these settings when the user's plan has `eWayBillsYearly > 0` / `eInvoicingYearly > 0` (Standard Plan and above).

---

## 3. Optional Add-Ons (Carting Flow)

Allow users to select add-ons (either from the Add-ons list or inside a Cart modal when selecting a plan) and pay `Plan + Add-ons + 18% GST` in one Cashfree checkout:

1. **Extra Sub IDs** (`extra_sub_ids`): ₹119/user/mo | ₹1,428/user/yr — Eligible from Tier 2 (`Micro Plan`+)
2. **Extra Branches** (`extra_branches`): ₹600/branch/mo | ₹7,200/branch/yr (+10,000 Invoices + 1 Warehouse) — Eligible on Tier 4 & 5 (`Growth Plan`, `Elite Suite`)
3. **Cloud Storage** (`cloud_storage`, max qty 1):
   - 10 GB: ₹149/mo | ₹1,788/yr
   - 25 GB: ₹349/mo | ₹4,188/yr
   - 50 GB: ₹599/mo | ₹7,188/yr
   - Eligible on all plans (Tier 1+)
4. **E-Way Bill Packs** (`eway_bill_packs`): ₹299/pack (500 APIs, monthly & yearly) — Eligible from Tier 3 (`Standard Plan`+)
5. **Priority Support** (`priority_support`, max qty 1): ₹799/mo | ₹9,588/yr — Eligible from Tier 3 (`Standard Plan`+)
6. **Sales E-Invoice Packs** (`sales_einvoice_packs`): ₹299/pack (500 APIs, monthly & yearly) — Eligible from Tier 3 (`Standard Plan`+)
7. **Employees** (`employees`): ₹60/employee/mo | ₹720/employee/yr — Eligible from Tier 2 (`Micro Plan`+)

---

## 4. Client-Side Feature & Quota Enforcement Rules

1. **Feature Gates (Lock UI + Redirect to Subscription)**:
   - Check the user's `tier` rank (`Free: 0, Starter: 0.5, Micro: 1, Standard: 1.5, Growth: 2, Elite/Trial: 3`):
     - **Starter (`0.5`)**: Simple Billing, Basic Purchase Bills, Basic Suppliers & Customers, Product Master, Low Stock Alerts, Monthly Reports (3), Financial Planner, 2 Financial Groups, 5 Wallets, 15 Splits. Everything else (P&L, Bank Accounts, POs, Returns, Sales Orders, Delivery Challan, Loyalty, Marketing, Categories, Bulk CSV, Warehouses, HR/Payroll, POS, Barcode, Bank/Cash Registers) is locked.
     - **Micro (`1`)** unlocks: P&L Only, Receivables & Payables, 1 Bank Account, Basic POs, Purchase/Sales Returns, Sales Orders, Delivery Challan, Warranty, Marketing (5/day), Stock Valuation, Categories (no Subcategories), Bulk CSV, Basic HR (5 Staff) + Payroll, Basic POS + 1 Thermal Format, Basic Barcode, Monthly Reports (5).
     - **Standard (`1.5`)** unlocks: 1 Sub-ID, Full P&L + Balance Sheet, 3 Bank Accounts + BRS, Basic Audit Center, GSTR-1 & 3B, Request Stock, Connected Suppliers/Customers, 2 Prefixes, Loyalty Points (Full), Categories + Subcategories, Warehouses, 10 Staff, Live E-Invoicing/E-Way Bills, Cash Register + 2 Banks, 15 Financial Groups, Unlimited Splits, 4 Calculators, 15 Wallets.
     - **Growth (`2`)** unlocks: 3 Sub-IDs, 5 Bank Accounts + BRS Rules, Transaction Locking, GSTR-1/2B/3B + IMS, POs + Landed Cost, Remove Branding, 3 Prefixes, 25 Staff, Basic Kiosk Mode, Custom Thermal Layouts, Full Reports, Manual RECON, People Connected Features, Unlimited Groups/Wallets, Full 6-Workspace Tools Hub.
     - **Elite (`3`)** unlocks: 5 Sub-IDs, 10 Bank Accounts + Multi-Bank Auto-Rules, Full Activity Audit Log, Full GSTR + JSON Export, Vendor Portal, Unlimited Custom Prefixes, Full White-Label, 100 Staff + Payroll Sync, Customizable Kiosk Mode, Weigh Scale Sync, Auto-RECON, Split & Collect Doc Upload + Reminders.
2. **Numeric Limit Checks (Before Creating Records)**:
   - Before opening create screens or submitting `POST` requests for Sales Invoices, Purchase Bills, Customers, Suppliers, Staff, Warehouses, Bank Accounts, etc., compare the user's current record count against their plan's limit. If `currentCount >= limit`, block creation, show an upgrade alert, and navigate to the Subscription screen.
   - Specifically for **Warehouses**: Only show the "Register Warehouse" button if `warehouseLimit > 1 && currentWarehouses.length < warehouseLimit`.
