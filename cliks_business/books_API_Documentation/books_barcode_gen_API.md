# Cliks Business — Barcode  API Documentation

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

## 2. `/barcode` (`BusinessBarcode.jsx`)

### 2.1 List Products for Barcode Generation

- **Endpoint**: `GET /products?limit=500`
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
      "selling_price": 100,
      "mrp": 110
    }
  ]
}
```

### 2.2 Backfill Missing Barcodes

- **Endpoint**: `POST /products/backfill-barcodes`
- **Request Body**: `{}`
- **Response**:

```json
{
  "success": true,
  "updated_count": 25
}
```

---
