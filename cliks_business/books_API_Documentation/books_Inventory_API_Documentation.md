# Cliks Business — Inventory Module API Documentation (with Request Body & Response)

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

## 1. `/inventory/products` (`BusinessInventory.jsx`)

### 1.1 List Products (Paginated)

- **Endpoint**: `GET /products?page=1&limit=50&search=&category=&branch_id=1`
- **Response**:

```json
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
```

### 1.2 Get Inventory Dashboard Summary

- **Endpoint**: `GET /products/dashboard-summary`
- **Response**:

```json
{
  "success": true,
  "data": {
    "total_products": 736963,
    "low_stock_count": 241,
    "total_physical_units": 920,
    "stock_valuation": 145000
  }
}
```

### 1.3 Create Product

- **Endpoint**: `POST /products`
- **Request Body**:

```json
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
```

- **Response**:

```json
{
  "success": true,
  "data": {
    "id": 45,
    "name": "Water Can 20L",
    "sku": "WC-20L",
    "stock_quantity": 120
  }
}
```

### 1.4 Update / Delete Product

- **Update**: `PUT /products/:id` (same body as Create Product) → `{ "success": true, "data": { ... } }`
- **Delete**: `DELETE /products/:id` → `{ "success": true, "message": "Product deleted" }`

### 1.5 Bulk Import / Export Products

- **Import**: `POST /products/import` (`multipart/form-data` with `file` or JSON `{ products: [...] }`)
  - Response: `{ "success": true, "imported": 500, "failed": 0 }`
- **Export**: `GET /products/export?format=csv` → CSV / Excel file

### 1.6 Search HSN Code

- **Endpoint**: `GET /hsn/search?q=2201`
- **Response**:

```json
{
  "success": true,
  "data": [
    { "hsn_code": "2201", "description": "Waters, including natural or artificial mineral waters", "gst_rate": 18 }
  ]
}
```

---

## 2. `/inventory/categories` (`BusinessCategories.jsx`)

### 2.1 List Categories & Subcategories

- **Endpoint**: `GET /products/categories`
- **Response**:

```json
{
  "success": true,
  "data": {
    "categories": [
      {
        "id": 3,
        "category_name": "Beverages",
        "parent_id": null,
        "description": "Cold drinks, water & juices",
        "image_url": "https://...",
        "is_active": 1
      }
    ],
    "groups": [
      {
        "id": 3,
        "category_name": "Beverages",
        "subcategories": [
          {
            "id": 7,
            "category_name": "Water",
            "parent_id": 3,
            "is_active": 1
          }
        ]
      }
    ]
  }
}
```

### 2.2 Create Category / Subcategory

- **Endpoint**: `POST /products/categories`
- **Request Body**:

```json
{
  "category_name": "Water",
  "parent_id": 3,
  "description": "Packaged drinking water",
  "image_url": "https://...",
  "is_active": 1,
  "product_ids": [45, 46]
}
```

- **Response**:

```json
{
  "success": true,
  "data": {
    "id": 7,
    "category_name": "Water",
    "parent_id": 3,
    "is_active": 1
  }
}
```

### 2.3 Update / Delete Category

- **Update**: `PUT /products/categories/:id` (same body as Create Category) → `{ "success": true, "data": { ... } }`
- **Delete**: `DELETE /products/categories/:id` → `{ "success": true, "message": "Category removed" }`

---

## 3. `/inventory/stock` (`BusinessStock.jsx`)

### 3.1 List Stock Levels

- **Endpoint**: `GET /stocks?branch_id=1&warehouse_id=`
- **Response**:

```json
{
  "success": true,
  "data": [
    {
      "id": 10,
      "product_id": 45,
      "product_name": "Water Can 20L",
      "sku": "WC-20L",
      "warehouse_id": 1,
      "warehouse_name": "GENERAL",
      "quantity": 120,
      "min_stock_level": 10,
      "updated_at": "2026-12-13T10:00:00.000Z"
    }
  ]
}
```

### 3.2 Adjust Stock Quantity (Increase / Decrease)

- **Endpoint**: `POST /stocks/:id/adjust` (or `POST /stocks/adjust`)
- **Request Body**:

```json
{
  "product_id": 45,
  "warehouse_id": 1,
  "adjustment_type": "increase",
  "quantity": 25,
  "reason": "New stock received"
}
```

- **Response**:

```json
{
  "success": true,
  "data": {
    "product_id": 45,
    "previous_quantity": 120,
    "new_quantity": 145
  }
}
```

### 3.3 Transfer Stock Between Warehouses

- **Endpoint**: `POST /warehouses/transfer`
- **Request Body**:

```json
{
  "product_id": 45,
  "from_warehouse_id": 1,
  "to_warehouse_id": 2,
  "quantity": 20,
  "notes": "Moving to Beta showroom"
}
```

- **Response**:

```json
{
  "success": true,
  "message": "Stock transferred successfully"
}
```

### 3.4 Get Stock Movement History

- **Endpoint**: `GET /stocks/history?product_id=45&warehouse_id=1`
- **Response**:

```json
{
  "success": true,
  "data": [
    {
      "id": 301,
      "product_id": 45,
      "type": "increase",
      "quantity": 25,
      "reason": "New stock received",
      "created_at": "2026-12-13T10:05:00.000Z"
    }
  ]
}
```

---

## 4. `/inventory/warehouse` (`BusinessWarehouse.jsx`)

### 4.1 List Warehouses

- **Endpoint**: `GET /warehouses`
- **Response**:

```json
{
  "success": true,
  "data": [
    {
      "id": 1,
      "name": "GENERAL",
      "code": "WH-GEN-01",
      "location": "Main Storage Facility",
      "capacity": 10000,
      "is_default": true,
      "is_active": true
    }
  ]
}
```

### 4.2 Create Warehouse

- **Endpoint**: `POST /warehouses`
- **Request Body**:

```json
{
  "name": "Beta Godown",
  "code": "WH-BETA-02",
  "location": "63 Nehruji Nagar 4th St",
  "capacity": 5000,
  "is_active": true
}
```

- **Response**:

```json
{
  "success": true,
  "data": {
    "id": 2,
    "name": "Beta Godown",
    "code": "WH-BETA-02",
    "location": "63 Nehruji Nagar 4th St"
  }
}
```

### 4.3 Update / Delete Warehouse

- **Update**: `PUT /warehouses/:id` (same body as Create Warehouse) → `{ "success": true, "data": { ... } }`
- **Delete**: `DELETE /warehouses/:id` → `{ "success": true, "message": "Warehouse deleted" }`

### 4.4 Add Stock Entry to Warehouse

- **Endpoint**: `POST /stocks`
- **Request Body**:

```json
{
  "product_id": 45,
  "warehouse_id": 2,
  "quantity": 50
}
```

- **Response**:

```json
{
  "success": true,
  "data": {
    "id": 11,
    "product_id": 45,
    "warehouse_id": 2,
    "quantity": 50
  }
}
```
