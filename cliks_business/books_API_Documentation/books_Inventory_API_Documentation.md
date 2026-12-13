# Cliks Business — Inventory Module API Documentation (with Request Body & Response)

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

## 1. /inventory/products (BusinessInventory.jsx)

### 1.1 List Products (Paginated)

- *Endpoint*: GET /products?page=1&limit=50&search=&category=&branch_id=1
- *Response*:
json
{
  "success": true,
  "data": [
    {
      "id": 45,
      "name": "Water Can 20L",
      "sku": "WC-20L",
      "barcode": "8901234567890",
      "hsn_code": "2201",
      "category": "Beverages",
      "category_id": 3,
      "unit": "PCS",
      "purchase_price": 40,
      "selling_price": 100,
      "mrp": 110,
      "gst_rate": 18,
      "stock_quantity": 120,
      "min_stock_level": 10,
      "is_unlimited": false,
      "image_url": "https://..."
    }
  ],
  "meta": {
    "total": 736963,
    "page": 1,
    "limit": 50
  }
}

### 1.2 Get Inventory Dashboard Summary

- *Endpoint*: GET /products/dashboard-summary
- *Response*:
json
{
  "success": true,
  "data": {
    "total_products": 736963,
    "low_stock_count": 241,
    "total_physical_units": 920,
    "stock_valuation": 145000
  }
}

### 1.3 Create Product

- *Endpoint*: POST /products
- *Request Body*:
json
{
  "name": "Water Can 20L",
  "sku": "WC-20L",
  "barcode": "8901234567890",
  "hsn_code": "2201",
  "category": "Beverages",
  "category_id": 3,
  "unit": "PCS",
  "purchase_price": 40,
  "selling_price": 100,
  "mrp": 110,
  "gst_rate": 18,
  "stock_quantity": 120,
  "min_stock_level": 10,
  "is_unlimited": false,
  "warehouse_id": 1,
  "image_url": "https://..."
}

- *Response*:
json
{
  "success": true,
  "data": {
    "id": 45,
    "name": "Water Can 20L",
    "sku": "WC-20L",
    "stock_quantity": 120
  }
}

### 1.4 Update / Delete Product

- *Update*: PUT /products/:id (same body as Create Product) → { "success": true, "data": { ... } }
- *Delete*: DELETE /products/:id → { "success": true, "message": "Product deleted" }

### 1.5 Bulk Import / Export Products

- *Import*: POST /products/import (multipart/form-data with file or JSON { products: [...] })
  - Response: { "success": true, "imported": 500, "failed": 0 }
- *Export*: GET /products/export?format=csv → CSV / Excel file

### 1.6 Search HSN Code

- *Endpoint*: GET /hsn/search?q=2201
- *Response*:
json
{
  "success": true,
  "data": [
    { "hsn_code": "2201", "description": "Waters, including natural or artificial mineral waters", "gst_rate": 18 }
  ]
}

---
