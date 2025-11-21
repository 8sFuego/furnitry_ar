# Remaining Tasks - FurniTry AR Application

This document lists all remaining features and tasks to be implemented.

## ✅ Completed Features

### Customer Features (All Complete)
- ✅ REGISTER
- ✅ MANAGE PROFILE
- ✅ BROWSE AND SEARCH FURNITURE CATALOG
- ✅ VIEW FURNITURE DETAILS
- ✅ MANAGE CART
- ✅ MANAGE CHECK OUT
- ✅ TRACK ORDER AND PAYMENTS
- ✅ CHAT WITH SHOP OWNER
- ✅ REQUEST RETURN/REFUND
- ✅ REQUEST IF DESIRED FURNITURE IS OUT OF STOCK
- ✅ SUBMIT CUSTOM FURNITURE DESIGN
- ✅ RATE AND REVIEW PRODUCTS
- ✅ TOGGLE OBSTACLE DETECTION FEATURE (ON/OFF)
- ✅ LOGOUT

### Admin Features (Partially Complete)
- ✅ USER AUTHENTICATION & LOGIN
- ✅ Admin Dashboard (Basic)

### Skipped (For Later)
- ⏭️ VIEW FURNITURE USING AUGMENTED REALITY (AR) - Requires AR SDK integration

---

## 📋 Remaining Tasks

### 🔴 Admin Features (6 remaining)

#### 1. MANAGE USER
**Status:** Not Started  
**Description:** Manage all user accounts (customers, admins, QC, production, drivers)  
**Tables:** `customers`, `admins`, `quality_controllers`, `production_team`, `delivery_drivers`  
**Features to implement:**
- View all users (with filters by role)
- Create new users (any role)
- Edit user information
- Activate/deactivate users
- Delete users
- Search users by name/email
- View user details and activity

**Files to create:**
- `lib/screens/admin/users_list_screen.dart`
- `lib/screens/admin/user_detail_screen.dart`
- `lib/screens/admin/user_form_screen.dart`
- `lib/services/admin_user_service.dart`

---

#### 2. MANAGE FURNITURE CATALOG
**Status:** Not Started  
**Description:** Manage furniture products and categories  
**Tables:** `furniture`, `categories`  
**Features to implement:**
- View all furniture items
- Add new furniture items
- Edit furniture details
- Delete furniture items
- Manage categories
- Upload product images
- Upload AR models (GLB/GLTF files)
- Update stock quantities
- Set featured items
- Manage pricing
- Enable/disable items

**Files to create:**
- `lib/screens/admin/furniture_list_screen.dart`
- `lib/screens/admin/furniture_form_screen.dart`
- `lib/screens/admin/categories_management_screen.dart`
- `lib/services/admin_furniture_service.dart`

---

#### 3. MANAGE CUSTOM FURNITURE DESIGN
**Status:** Not Started  
**Description:** Review and manage custom design requests from customers  
**Tables:** `custom_designs`  
**Features to implement:**
- View all custom design requests
- Filter by status (pending, reviewing, approved, rejected, in_production, completed)
- View design details and images
- Update design status
- Set estimated price
- Add admin notes
- Approve/reject designs
- Mark as in production
- Mark as completed

**Files to create:**
- `lib/screens/admin/custom_designs_list_screen.dart`
- `lib/screens/admin/custom_design_detail_screen.dart`
- `lib/services/admin_custom_design_service.dart`

---

#### 4. MANAGE CUSTOMER ORDERS
**Status:** Not Started  
**Description:** View and manage all customer orders  
**Tables:** `orders`, `order_items`  
**Features to implement:**
- View all orders (with filters)
- View order details
- Update order status
- Assign orders to production
- Update shipping information
- Cancel orders
- View order history
- Export order data
- Search orders by order number/customer

**Files to create:**
- `lib/screens/admin/orders_list_screen.dart`
- `lib/screens/admin/order_detail_screen.dart`
- `lib/services/admin_order_service.dart`

---

#### 5. MANAGE PAYMENT AND TRANSACTIONS
**Status:** Not Started  
**Description:** Manage payments and financial transactions  
**Tables:** `payments`, `payment_installments`, `payment_qr_codes`  
**Features to implement:**
- View all payments
- Filter payments by status/method
- Update payment status
- View payment details and proof images
- Process refunds
- View transaction history
- Manage payment QR codes (GCash/Maya)
- View installment schedules
- Generate payment reports
- Export payment data

**Files to create:**
- `lib/screens/admin/payments_list_screen.dart`
- `lib/screens/admin/payment_detail_screen.dart`
- `lib/screens/admin/payment_qr_codes_screen.dart`
- `lib/services/admin_payment_service.dart`

---

#### 6. MANAGE SHIPPING AND DELIVERY
**Status:** Not Started  
**Description:** Manage shipping and delivery assignments  
**Tables:** `shipping`, `delivery_assignments`, `delivery_drivers`  
**Features to implement:**
- View all shipping records
- Create shipping records
- Assign deliveries to drivers
- Update shipping status
- Track deliveries
- View delivery history
- Manage shipping costs
- View driver assignments
- Update delivery dates

**Files to create:**
- `lib/screens/admin/shipping_list_screen.dart`
- `lib/screens/admin/shipping_detail_screen.dart`
- `lib/screens/admin/delivery_assignments_screen.dart`
- `lib/services/admin_shipping_service.dart`

---

### 🟡 Quality Controller (QC) Features (3 remaining)

#### 7. VIEW ITEMS FOR QUALITY CHECK
**Status:** Not Started  
**Description:** View items that need quality checking  
**Tables:** `quality_checks`, `order_items`, `production_orders`  
**Features to implement:**
- View pending quality checks
- Filter by order/status
- View item details
- View production notes

**Files to create:**
- `lib/screens/qc/quality_checks_list_screen.dart`
- `lib/services/qc_service.dart`

---

#### 8. UPDATE QUALITY STATUS (PASS/FAIL)
**Status:** Not Started  
**Description:** Update quality check status for items  
**Tables:** `quality_checks`  
**Features to implement:**
- Mark items as passed
- Mark items as failed
- Add quality check notes
- Upload quality check images
- Record defects
- Set check date

**Files to create:**
- `lib/screens/qc/quality_check_form_screen.dart`
- Update `lib/services/qc_service.dart`

---

#### 9. APPROVE ITEMS FOR PACKAGING
**Status:** Not Started  
**Description:** Approve items that passed quality check for packaging  
**Tables:** `quality_checks`  
**Features to implement:**
- Approve items for packaging
- Update quality check status to "approved"
- View approved items list

**Files to create:**
- Update existing QC screens
- Update `lib/services/qc_service.dart`

---

### 🟢 Production Team Features (3 remaining)

#### 10. VIEW ORDERS FOR PRODUCTION
**Status:** Not Started  
**Description:** View orders assigned for production  
**Tables:** `production_orders`, `orders`, `order_items`  
**Features to implement:**
- View assigned production orders
- Filter by status/priority
- View order details
- View production requirements

**Files to create:**
- `lib/screens/production/production_orders_list_screen.dart`
- `lib/services/production_service.dart`

---

#### 11. UPDATE PRODUCTION STATUS
**Status:** Not Started  
**Description:** Update production status of orders  
**Tables:** `production_orders`  
**Features to implement:**
- Update production status (in_progress, quality_check, completed, on_hold)
- Add production notes
- Set start/completion dates
- Update estimated completion date

**Files to create:**
- `lib/screens/production/production_order_detail_screen.dart`
- Update `lib/services/production_service.dart`

---

#### 12. REQUEST MATERIALS OR RESOURCES
**Status:** Not Started  
**Description:** Request materials needed for production  
**Tables:** `material_requests`  
**Features to implement:**
- Create material requests
- View material requests
- Track request status
- View request history

**Files to create:**
- `lib/screens/production/material_requests_screen.dart`
- `lib/screens/production/material_request_form_screen.dart`
- Update `lib/services/production_service.dart`

---

### 🔵 Delivery Driver Features (3 remaining)

#### 13. VIEW ASSIGNED DELIVERIES
**Status:** Not Started  
**Description:** View deliveries assigned to the driver  
**Tables:** `delivery_assignments`, `shipping`, `orders`  
**Features to implement:**
- View assigned deliveries
- Filter by date/status
- View delivery details
- View customer information
- View delivery address

**Files to create:**
- `lib/screens/driver/deliveries_list_screen.dart`
- `lib/services/driver_service.dart`

---

#### 14. UPDATE DELIVERY STATUS
**Status:** Not Started  
**Description:** Update delivery status  
**Tables:** `delivery_assignments`  
**Features to implement:**
- Update delivery status (in_transit, delivered, failed)
- Add delivery notes
- Record delivery time

**Files to create:**
- `lib/screens/driver/delivery_detail_screen.dart`
- Update `lib/services/driver_service.dart`

---

#### 15. SUBMIT PROOF OF DELIVERY
**Status:** Not Started  
**Description:** Submit proof of delivery (photos/signature)  
**Tables:** `delivery_assignments` (proof_of_delivery JSONB)  
**Features to implement:**
- Upload delivery photos
- Capture customer signature
- Submit proof of delivery
- View submitted proofs

**Files to create:**
- `lib/screens/driver/proof_of_delivery_screen.dart`
- Update `lib/services/driver_service.dart`

---

## 📊 Summary

### By Role:
- **Admin:** 6 features remaining
- **QC:** 3 features remaining
- **Production:** 3 features remaining
- **Driver:** 3 features remaining

### Total Remaining: **15 features**

---

## 🎯 Recommended Implementation Order

1. **Admin: MANAGE FURNITURE CATALOG** - Core functionality, needed for other features
2. **Admin: MANAGE CUSTOMER ORDERS** - Essential for order management
3. **Admin: MANAGE CUSTOM FURNITURE DESIGN** - Complete admin workflow
4. **Admin: MANAGE PAYMENT AND TRANSACTIONS** - Financial management
5. **Admin: MANAGE USER** - User management
6. **Admin: MANAGE SHIPPING AND DELIVERY** - Complete admin features
7. **QC Features** (all 3) - Quality control workflow
8. **Production Features** (all 3) - Production workflow
9. **Driver Features** (all 3) - Delivery workflow

---

## 📝 Notes

- All features should be implemented for **web platform** (admin/roles)
- Customer features are **mobile-only** (Android)
- Consider creating shared services where appropriate
- Follow existing code patterns and structure
- Ensure proper RLS policies are in place
- Test all features thoroughly before marking complete

