# Complete Features Documentation - FurniTry AR App

This document outlines all use cases and their database requirements.

## SQL Migration Files

1. **supabase_migration.sql** - Initial customer authentication and profile
2. **supabase_customer_features_migration.sql** - All customer features
3. **supabase_admin_and_roles_migration.sql** - Admin, QC, Production, and Driver features

## Run Order
Run migrations in this order:
1. `supabase_migration.sql`
2. `supabase_customer_features_migration.sql`
3. `supabase_admin_and_roles_migration.sql`

---

## ADMIN USE CASES

### 1. USER AUTHENTICATION
- **Status:** Uses Supabase Auth
- **Tables:** `auth.users`, `admins`
- **Implementation:** Login screen for admin role

### 2. LOGIN
- **Status:** Uses Supabase Auth
- **Tables:** `auth.users`, `admins`
- **Implementation:** Admin login screen

### 3. MANAGE USER
- **Tables:**
  - `customers` - Manage customer accounts
  - `admins` - Manage admin accounts
  - `quality_controllers` - Manage QC accounts
  - `production_team` - Manage production team accounts
  - `delivery_drivers` - Manage driver accounts
- **Features:**
  - View all users
  - Create/edit/delete users
  - Activate/deactivate users
  - Assign roles

### 4. MANAGE FURNITURE CATALOG
- **Tables:** `furniture`, `categories`
- **Features:**
  - Add/edit/delete furniture items
  - Manage categories
  - Update stock quantities
  - Set featured items
  - Upload images and AR models
  - Manage pricing

### 5. MANAGE CUSTOM FURNITURE DESIGN
- **Tables:** `custom_designs`
- **Features:**
  - View all custom design requests
  - Update status (pending, reviewing, approved, rejected, in_production, completed)
  - Set estimated prices
  - Add admin notes
  - Approve/reject designs

### 6. MANAGE CUSTOMER ORDERS
- **Tables:** `orders`, `order_items`
- **Features:**
  - View all orders
  - Update order status
  - Assign to production
  - Update shipping information
  - Cancel orders
  - View order details

### 7. MANAGE PAYMENT AND TRANSACTIONS
- **Tables:** `payments`, `orders`
- **Features:**
  - View all payments
  - Update payment status
  - Process refunds
  - View transaction history
  - Generate payment reports

### 8. MANAGE SHIPPING AND DELIVERY
- **Tables:** `shipping`, `delivery_assignments`, `delivery_drivers`
- **Features:**
  - Create shipping records
  - Assign deliveries to drivers
  - Update shipping status
  - Track deliveries
  - Manage shipping costs

---

## CUSTOMER USE CASES

### 9. REGISTER ✅
- **Status:** Implemented
- **Tables:** `customers`, `auth.users`

### 10. MANAGE PROFILE ✅
- **Status:** Implemented
- **Tables:** `customers`, `user_preferences`

### 11. BROWSE AND SEARCH FURNITURE CATALOG ✅
- **Status:** Implemented
- **Tables:** `furniture`, `categories`

### 12. VIEW FURNITURE DETAILS ✅
- **Status:** Implemented
- **Tables:** `furniture`

### 13. VIEW FURNITURE USING AUGMENTED REALITY (AR)
- **Status:** Pending
- **Tables:** `furniture` (ar_model_url, ar_scale, ar_position_offset)
- **Implementation:** AR viewer screen

### 14. TOGGLE OBSTACLE DETECTION FEATURE (ON/OFF)
- **Status:** Pending
- **Tables:** `user_preferences` (obstacle_detection_enabled)
- **Implementation:** Settings screen

### 15. SUBMIT CUSTOM FURNITURE DESIGN
- **Status:** Pending
- **Tables:** `custom_designs`
- **Implementation:** Custom design submission screen

### 16. REQUEST IF DESIRED FURNITURE IS OUT OF STOCK
- **Status:** Pending
- **Tables:** `stock_requests`
- **Implementation:** Stock request screen

### 17. MANAGE CART
- **Status:** Pending
- **Tables:** `cart`, `cart_items`
- **Implementation:** Cart screen with add/remove/update

### 18. MANAGE CHECK OUT
- **Status:** Pending
- **Tables:** `orders`, `order_items`, `payments`
- **Implementation:** Checkout flow

### 19. TRACK ORDER AND PAYMENTS
- **Status:** Pending
- **Tables:** `orders`, `order_items`, `payments`, `shipping`
- **Implementation:** Order tracking screen

### 20. CHAT WITH SHOP OWNER
- **Status:** Pending
- **Tables:** `conversations`, `messages`
- **Implementation:** Chat screen

### 21. REQUEST RETURN/REFUND
- **Status:** Pending
- **Tables:** `returns`, `return_items`, `refunds`
- **Implementation:** Return/refund request screen

### 22. RATE AND REVIEW PRODUCTS
- **Status:** Pending
- **Tables:** `reviews`
- **Implementation:** Review submission screen

### 23. LOGOUT ✅
- **Status:** Implemented
- **Implementation:** Auth service

---

## QUALITY CONTROLLER USE CASES

### 24. VIEW ITEMS FOR QUALITY CHECK
- **Status:** Pending
- **Tables:** `quality_checks`, `order_items`, `orders`
- **Implementation:** QC dashboard showing pending checks

### 25. UPDATE QUALITY STATUS (PASS/FAIL)
- **Status:** Pending
- **Tables:** `quality_checks`
- **Implementation:** Quality check detail screen with status update

### 26. APPROVE ITEMS FOR PACKAGING
- **Status:** Pending
- **Tables:** `quality_checks` (status: 'approved')
- **Implementation:** Approve action in quality check screen

---

## PRODUCTION TEAM USE CASES

### 27. VIEW ORDERS FOR PRODUCTION
- **Status:** Pending
- **Tables:** `production_orders`, `orders`, `order_items`
- **Implementation:** Production dashboard

### 28. UPDATE PRODUCTION STATUS
- **Status:** Pending
- **Tables:** `production_orders`
- **Implementation:** Production order detail screen

### 29. REQUEST MATERIALS OR RESOURCES
- **Status:** Pending
- **Tables:** `material_requests`, `production_orders`
- **Implementation:** Material request screen

---

## DELIVERY DRIVER USE CASES

### 30. VIEW ASSIGNED DELIVERIES
- **Status:** Pending
- **Tables:** `delivery_assignments`, `shipping`, `orders`
- **Implementation:** Driver dashboard

### 31. UPDATE DELIVERY STATUS
- **Status:** Pending
- **Tables:** `delivery_assignments`
- **Implementation:** Delivery detail screen

### 32. SUBMIT PROOF OF DELIVERY
- **Status:** Pending
- **Tables:** `delivery_assignments` (proof_of_delivery JSONB)
- **Implementation:** Proof of delivery submission screen

---

## Database Schema Summary

### User Role Tables
- `customers` - Customer accounts
- `admins` - Admin accounts
- `quality_controllers` - QC accounts
- `production_team` - Production team accounts
- `delivery_drivers` - Driver accounts

### Product Tables
- `categories` - Furniture categories
- `furniture` - Product catalog

### Order Tables
- `cart` - Shopping carts
- `cart_items` - Cart items
- `orders` - Customer orders
- `order_items` - Order line items
- `payments` - Payment records

### Production Tables
- `production_orders` - Production assignments
- `material_requests` - Material requests
- `quality_checks` - Quality control records

### Shipping Tables
- `shipping` - Shipping records
- `delivery_assignments` - Driver assignments

### Other Tables
- `user_preferences` - User settings
- `custom_designs` - Custom design requests
- `stock_requests` - Stock notifications
- `conversations` - Chat conversations
- `messages` - Chat messages
- `returns` - Return requests
- `return_items` - Returned items
- `refunds` - Refund records
- `reviews` - Product reviews

---

## Next Steps

1. Run all SQL migrations in Supabase
2. Implement role-based authentication
3. Build admin dashboard
4. Build QC dashboard
5. Build production dashboard
6. Build driver dashboard
7. Complete remaining customer features

