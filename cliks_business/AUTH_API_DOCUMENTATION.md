# Cliks Business — SSO Login API Documentation (Mobile App)

> **Cliks Business Base URL**: `https://api.cliksbusiness.com/api/v1`  
> **BNXMail SSO Base URL**: `https://api.bnxmail.com`  
> **Content-Type**: `application/json`

---

## How SSO Login Works on the Website

1. **Step 1 — Authenticate with BNXMail (`api.bnxmail.com`)**:
   - The user signs in through BNXMail SSO (OAuth / BNX login) and receives a `bnxToken` (JWT).
   - The `bnxToken` payload contains user identity and account type:
     ```json
     {
       "userId": 28,
       "email": "hellow@sri.com",
       "username": "sridhar98",
       "fullName": "sridharan br",
       "role": "ORG_ADMIN",
       "is_primary": false,
       "isPrimary": false,
       "accountType": "BUSINESS",
       "app_name": "Cliks Business"
     }
     ```
2. **Step 2 — Exchange `bnxToken` with Cliks Business Backend**:
   - The app sends `bnxToken` and `appType: "BUSINESS"` to `POST https://api.cliksbusiness.com/api/v1/auth/sso`.
   - Cliks Business verifies the `bnxToken`, creates/syncs the user session, and returns `accessToken`, `refreshToken`, and `user`.
3. **Step 3 — Use `accessToken` on All Subsequent Requests**:
   - Store `accessToken`, `refreshToken`, and `bnxToken` securely on the device.
   - Send these headers on every API call:
     ```json
     {
       "Authorization": "Bearer <accessToken>",
       "x-branch-id": "<branch_id>"
     }
     ```
4. **Step 4 — Refresh Token on `401 Unauthorized`**:
   - When `accessToken` expires, call `POST /auth/refresh` with `{ "refreshToken": "<refreshToken>" }` to get a new `accessToken`.

---

## SSO Login API

### 1. Exchange BNX Token for Cliks Session
- **Method**: `POST`
- **URL**: `https://api.cliksbusiness.com/api/v1/auth/sso`
- **Request Body**:
```json
{
  "bnxToken": "<jwt_token_from_bnxmail>",
  "appType": "BUSINESS"
}
```
- **Response (`200 OK`)**:
```json
{
  "success": true,
  "data": {
    "accessToken": "eyJhbGciOiJIUzI1NiIs...",
    "refreshToken": "dGhpcyBpcyBhIHJlZnJlc2g...",
    "user": {
      "id": 28,
      "name": "sridharan br",
      "email": "hellow@sri.com",
      "role": "ORG_ADMIN",
      "is_primary": false
    }
  }
}
```

---

### 2. Refresh Access Token
- **Method**: `POST`
- **URL**: `https://api.cliksbusiness.com/api/v1/auth/refresh`
- **Request Body**:
```json
{
  "refreshToken": "dGhpcyBpcyBhIHJlZnJlc2g..."
}
```
- **Response (`200 OK`)**:
```json
{
  "success": true,
  "data": {
    "accessToken": "eyJhbGciOiJIUzI1NiIs_NEW...",
    "refreshToken": "dGhpcyBpcyBhIHJlZnJlc2g_NEW..."
  }
}
```

---

### 3. Get Current User Profile
- **Method**: `GET`
- **URL**: `https://api.cliksbusiness.com/api/v1/auth/me`
- **Headers**: `Authorization: Bearer <accessToken>`
- **Response (`200 OK`)**:
```json
{
  "success": true,
  "data": {
    "id": 28,
    "name": "sridharan br",
    "email": "hellow@sri.com",
    "role": "ORG_ADMIN",
    "is_primary": false
  }
}
```

---

### 4. Logout
- **Method**: `POST`
- **URL**: `https://api.cliksbusiness.com/api/v1/auth/logout`
- **Request Body**:
```json
{
  "refreshToken": "dGhpcyBpcyBhIHJlZnJlc2g..."
}
```
- **Response (`200 OK`)**:
```json
{
  "success": true,
  "message": "Logged out successfully"
}
```
