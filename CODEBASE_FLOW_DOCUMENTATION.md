# FurniTry AR - Codebase Flow Documentation

This document explains how the codebase functions, where to debug issues, and how to command the AI assistant for fixes.

---

## 📱 Application Overview

**FurniTry AR** is a Flutter application for furniture shopping with AR capabilities, built with:
- **Frontend**: Flutter (Dart)
- **Backend**: Supabase (PostgreSQL + Auth + Storage)
- **Platforms**: Web (Admin Portal) + Mobile (Customer App)

---

## 🏗️ Architecture Overview

### Directory Structure
```
lib/
├── config/          # Configuration files (Supabase setup)
├── data/            # Static data (locations, etc.)
├── screens/         # UI screens organized by feature
│   ├── admin/       # Admin portal screens
│   ├── delivery_driver/  # Driver screens
│   ├── production/  # Production team screens
│   └── quality_controller/  # QC screens
├── services/        # Business logic layer (API calls, data processing)
├── utils/           # Utility functions
└── widgets/         # Reusable UI components
```

### Key Architecture Patterns
1. **Service Layer Pattern**: All database/API operations go through service classes
2. **Role-Based Routing**: Different app entry points for web (admin) vs mobile (customer)
3. **Supabase Integration**: Direct database queries using Supabase client
4. **State Management**: StatefulWidget with setState (no external state management library)

---

## 🚀 Application Entry Point & Initialization Flow

### File: `lib/main.dart`

#### 1. App Startup Sequence

```
main() function
├── Load .env file (Supabase credentials)
├── Check platform (kIsWeb)
│   ├── Web: Initialize Supabase → Run AdminWebApp
│   └── Mobile: Run CustomerMobileApp → Initialize Supabase (delayed)
└── Initialize Supabase with PKCE auth flow
```

**Key Initialization Steps:**
1. `WidgetsFlutterBinding.ensureInitialized()` - Ensures Flutter is ready
2. Load environment variables from `.env` file
3. Platform detection: `kIsWeb` determines which app to run
4. Supabase initialization with retry logic

#### 2. Platform-Specific Apps

**Web App (`AdminWebApp`):**
- For admin, quality controller, production team, delivery drivers
- Routes: `/admin/*`, `/quality-controller/*`, `/production/*`, `/delivery-driver/*`
- Entry: `WebAuthWrapper` → Checks role → Routes to appropriate dashboard

**Mobile App (`CustomerMobileApp`):**
- For customers and delivery drivers (mobile)
- Routes: `/welcome`, `/login`, `/register`, `/home`, etc.
- Entry: `CustomerAuthWrapper` → Checks session → Routes to `MobileRoleBasedHome`

---

## 🔐 Authentication Flow

### File: `lib/services/auth_service.dart`

#### Authentication Service Methods:
- `signIn(email, password)` - User login
- `signUp(email, password, fullName, phoneNumber)` - User registration
- `signOut()` - Logout
- `checkEmailExists(email)` - Validate email uniqueness
- `checkPhoneNumberExists(phone)` - Validate phone uniqueness
- `getCustomerProfile()` - Get user profile data
- `currentUser` - Get current authenticated user
- `isLoggedIn` - Check if user is authenticated

#### Authentication Flow Diagram:

```
User Action → Screen → AuthService → Supabase Auth → Database
     ↓
1. Login Screen → authService.signIn() → Supabase.auth.signInWithPassword()
2. Register Screen → authService.signUp() → Supabase.auth.signUp() + Create user profile
3. Password Reset → DeepLinkService → SessionService → SetNewPasswordScreen
```

### Session Management

**File: `lib/services/session_service.dart`**
- Monitors Supabase auth state changes
- Handles password recovery sessions
- Listens to deep links for password reset

**File: `lib/services/deep_link_service.dart`**
- Handles app deep links (password reset URLs)
- Detects password reset links
- Streams deep link events

---

## 👥 User Role-Based Routing

### Role Detection Flow

**File: `lib/services/user_service.dart`**
- `getCurrentUserRole()` - Determines user role by checking role tables:
  1. Check `admins` table → 'admin' or 'super_admin'
  2. Check `quality_controllers` table → 'quality_controller'
  3. Check `production_team` table → 'production_team'
  4. Check `delivery_drivers` table → 'delivery_driver'
  5. Default → 'customer'

### Routing Logic

**Mobile App (`MobileRoleBasedHome`):**
```
Login → Check Role
├── 'delivery_driver' → DeliveryDriverHomeScreen
└── 'customer' (default) → HomeScreen
```

**Web App (`WebAuthWrapper`):**
```
Login → Check Role
├── 'admin' / 'super_admin' → AdminHomeScreen
├── 'quality_controller' → QualityControllerHomeScreen
├── 'production_team' → ProductionHomeScreen
├── 'delivery_driver' → DeliveryDriverHomeScreen
└── Unknown → AdminLoginScreen
```

---

## 🛍️ Customer Features Flow

### 1. Browse & Search Furniture

**Files:**
- `lib/screens/browse_screen.dart` - Browse UI
- `lib/services/furniture_service.dart` - Furniture data operations

**Flow:**
```
BrowseScreen
├── Load categories → furnitureService.getCategories()
├── Load furniture → furnitureService.getFurniture()
├── Search → furnitureService.searchFurniture()
└── Filter → furnitureService.getFurniture(filters)
```

### 2. Shopping Cart

**Files:**
- `lib/screens/cart_screen.dart` - Cart UI
- `lib/services/cart_service.dart` - Cart operations

**Flow:**
```
Cart Operations:
├── Get Cart → cartService.getCart()
├── Add Item → cartService.addItem(furnitureId, quantity)
├── Update Quantity → cartService.updateQuantity(itemId, quantity)
├── Remove Item → cartService.removeItem(itemId)
└── Realtime Updates → Supabase realtime subscription on cart_items
```

**Key Tables:**
- `cart` - One per customer
- `cart_items` - Items in cart (references furniture)

### 3. Checkout & Order Creation

**Files:**
- `lib/screens/checkout_screen.dart` - Checkout UI
- `lib/services/order_service.dart` - Order creation

**Order Creation Flow:**
```
CheckoutScreen
├── Validate shipping address
├── Calculate totals (subtotal, tax, shipping)
├── orderService.createOrder()
│   ├── Get cart items
│   ├── Check stock availability
│   ├── Determine if production required
│   ├── Create order record
│   ├── Create order_items
│   ├── Deduct stock (if available)
│   └── Clear cart items
└── Navigate to payment screen
```

**Key Tables:**
- `orders` - Order records
- `order_items` - Order line items
- `furniture` - Stock deduction

### 4. Payment Processing

**Files:**
- `lib/screens/payment_detail_screen.dart` - Payment UI
- `lib/services/payment_service.dart` - Payment operations

**Payment Flow:**
```
Payment Screen
├── Get payment methods → paymentService.getPaymentMethods()
├── Submit payment → paymentService.submitPayment()
│   ├── Upload proof image → storageService.uploadFile()
│   ├── Create payment record
│   └── Create payment_installments (if installment)
└── Update order payment_status
```

**Key Tables:**
- `payments` - Payment records
- `payment_installments` - Installment payments
- `payment_qr_codes` - QR codes for payment

### 5. Order Tracking

**Files:**
- `lib/screens/order_tracking_screen.dart` - Tracking UI
- `lib/services/order_service.dart` - Order queries

**Flow:**
```
Order Tracking
├── Get orders → orderService.getCustomerOrders()
├── Get order details → orderService.getOrderById()
├── Track status → orders.status, orders.production_status
└── View shipping → shipping table
```

**Order Status Flow:**
```
pending → confirmed → processing → shipped → delivered
         ↓
    (if production needed)
         ↓
pending → in_production → quality_check → ready_to_ship → shipped → delivered
```

---

## 👨‍💼 Admin Features Flow

### Admin Screens Location: `lib/screens/admin/`

### 1. User Management

**File: `lib/screens/admin/users_management_screen.dart`**
**Service: `lib/services/admin_user_service.dart`**

**Flow:**
```
Users Management
├── List users → adminUserService.getUsers()
├── Create user → adminUserService.createUser()
├── Update user → adminUserService.updateUser()
└── Delete/Deactivate → adminUserService.deleteUser()
```

### 2. Furniture Management

**File: `lib/screens/admin/furniture_management_screen.dart`**
**Service: `lib/services/admin_furniture_service.dart`**

**Flow:**
```
Furniture Management
├── List furniture → adminFurnitureService.getFurniture()
├── Add furniture → adminFurnitureService.createFurniture()
│   ├── Upload images → storageService.uploadFile()
│   └── Upload AR model → storageService.uploadFile()
├── Update furniture → adminFurnitureService.updateFurniture()
└── Delete furniture → adminFurnitureService.deleteFurniture()
```

### 3. Order Management

**File: `lib/screens/admin/orders_management_screen.dart`**
**Service: `lib/services/admin_order_service.dart`**

**Flow:**
```
Order Management
├── List orders → adminOrderService.getOrders()
├── Update status → adminOrderService.updateOrderStatus()
├── Assign to production → Creates production_orders record
└── Create shipping → Creates shipping record
```

---

## 🏭 Production Workflow

### Files:
- `lib/screens/production/production_home_screen.dart`
- `lib/services/production_service.dart`

### Production Flow:
```
Order Created (requires_production = true)
    ↓
Admin assigns to production → production_orders table
    ↓
Production Team
├── View assigned orders → productionService.getProductionOrders()
├── Update status → productionService.updateStatus()
│   └── Status: pending → assigned → in_progress → quality_check → completed
├── Request materials → productionService.createMaterialRequest()
└── Complete item → Triggers quality_check status
    ↓
Quality Controller
├── View items for QC → qualityControllerService.getQualityChecks()
├── Approve/Reject → qualityControllerService.updateQualityStatus()
└── Approve for shipping → Status: ready_to_ship
    ↓
Admin creates shipping → shipping table
    ↓
Delivery Driver assigned → delivery_assignments table
```

**Key Tables:**
- `production_orders` - Production assignments
- `material_requests` - Material requests from production
- `quality_checks` - QC records (auto-created when production status = 'quality_check')

---

## 🚚 Delivery Workflow

### Files:
- `lib/screens/delivery_driver/delivery_driver_home_screen.dart`
- `lib/services/delivery_service.dart`

### Delivery Flow:
```
Shipping Created
    ↓
Admin assigns driver → delivery_assignments table
    ↓
Delivery Driver
├── View assignments → deliveryService.getAssignments()
├── Update status → deliveryService.updateStatus()
│   └── Status: assigned → picked_up → in_transit → out_for_delivery → delivered
└── Submit proof → deliveryService.submitProof()
    ├── Upload photos → storageService.uploadFile()
    ├── Capture signature
    └── Update proof_of_delivery JSONB field
    ↓
Order status → 'delivered'
```

**Key Tables:**
- `shipping` - Shipping records
- `delivery_assignments` - Driver assignments
- `delivery_proofs` - Storage bucket for proof images

---

## 💾 Database Structure Overview

### Core Tables

**User Tables:**
- `users` (Supabase Auth) - Authentication
- `customers` - Customer profiles
- `admins` - Admin accounts
- `quality_controllers` - QC accounts
- `production_team` - Production accounts
- `delivery_drivers` - Driver accounts

**Product Tables:**
- `categories` - Furniture categories
- `furniture` - Product catalog
- `materials` - Material options
- `finishes` - Finish options
- `fabrics` - Fabric options
- `add_ons` - Add-on products

**Order Tables:**
- `cart` - Shopping carts
- `cart_items` - Cart items
- `orders` - Customer orders
- `order_items` - Order line items
- `payments` - Payment records
- `payment_installments` - Installment payments

**Production Tables:**
- `production_orders` - Production assignments
- `material_requests` - Material requests
- `quality_checks` - QC records

**Shipping Tables:**
- `shipping` - Shipping records
- `delivery_assignments` - Driver assignments

**Other Tables:**
- `custom_designs` - Custom design requests
- `warranties` - Warranty records
- `warranty_claims` - Warranty claims
- `returns` - Return requests
- `reviews` - Product reviews
- `conversations` - Chat conversations
- `messages` - Chat messages

### Row Level Security (RLS)

All tables have RLS enabled with policies:
- Users can only access their own data
- Admins can access all data
- Role-specific access (production, QC, drivers)

---

## 🐛 Debugging Guide

### Common Issues & Where to Look

#### 1. Authentication Issues

**Symptoms:**
- Login fails
- Session not persisting
- Password reset not working

**Debug Locations:**
- `lib/services/auth_service.dart` - Check signIn/signUp methods
- `lib/services/session_service.dart` - Check session state handling
- `lib/services/deep_link_service.dart` - Check password reset link handling
- `lib/config/supabase_config.dart` - Verify Supabase credentials

**How to Debug:**
1. Check Supabase initialization in `main.dart`
2. Verify `.env` file has correct credentials
3. Check Supabase Auth logs in dashboard
4. Add debug prints in auth service methods

#### 2. Database Query Issues

**Symptoms:**
- Data not loading
- RLS policy errors
- Foreign key errors

**Debug Locations:**
- Service files in `lib/services/` - Check query methods
- Supabase dashboard - Check RLS policies
- Check table relationships and foreign keys

**How to Debug:**
1. Check Supabase logs for SQL errors
2. Verify RLS policies allow access
3. Check foreign key constraints
4. Verify user role has necessary permissions

#### 3. Order Creation Issues

**Symptoms:**
- Order creation fails
- Stock not deducting
- Cart not clearing

**Debug Locations:**
- `lib/services/order_service.dart` - `createOrder()` method
- Check stock availability logic
- Verify transaction handling

**How to Debug:**
1. Check order creation flow step by step
2. Verify stock quantities in database
3. Check if production flag is set correctly
4. Verify cart items exist before order creation

#### 4. Payment Issues

**Symptoms:**
- Payment submission fails
- Payment proof not uploading
- Installment payments not working

**Debug Locations:**
- `lib/services/payment_service.dart` - Payment methods
- `lib/services/storage_service.dart` - File upload
- Check payment status updates

**How to Debug:**
1. Verify file upload permissions
2. Check payment table structure
3. Verify payment status workflow
4. Check installment calculation logic

#### 5. Production/QC Workflow Issues

**Symptoms:**
- Orders not appearing in production
- QC status not updating
- Quality checks not created
- Orders stuck in "waiting_for_production" status
- Production status not syncing correctly
- Quality checks showing duplicates

**Debug Locations:**
- `lib/services/production_service.dart` - Production operations
- `lib/services/quality_controller_service.dart` - QC operations
- `lib/services/admin_order_service.dart` - Order approval/assignment
- `lib/services/order_workflow_service.dart` - Workflow orchestration
- Database: `production_orders`, `quality_checks`, `orders` tables

**How to Debug:**
1. Verify `production_orders` records are created (one per order_item)
2. Check status transition logic in workflow service
3. Verify `quality_checks` are created when production status = 'quality_check'
4. Check RLS policies for production/QC roles (user must be in role tables)
5. Verify `refreshOrderProductionStatus()` is called after status updates
6. Check for duplicate quality_checks records (should be one per order_item)

---

##### **Complete Production/QC Workflow Debugging Guide**

###### **Understanding the Workflow Flow:**

```
Order Created (requires_production = true)
    ↓
Admin approves order → adminOrderService.approveOrder()
    ├── Sets orders.status = 'waiting_for_production'
    ├── Sets orders.production_status = 'pending'
    └── Calls orderWorkflowService.syncOrderPipeline()
        ↓
syncOrderPipeline() creates production_orders records
    ├── One record per order_item
    ├── Status: 'pending' (if needs production) or 'quality_check' (if has stock)
    └── If status = 'quality_check', creates quality_checks record
        ↓
Production Team
    ├── Views orders → productionService.getProductionOrders()
    ├── Starts production → productionService.startProduction()
    │   └── Updates production_orders.status = 'in_progress'
    └── Marks done → productionService.markProductionDone()
        ├── Updates production_orders.status = 'quality_check'
        ├── Updates orders.status = 'waiting_for_qc'
        └── Creates quality_checks records for all order_items
            ↓
Quality Controller
    ├── Views items → qualityControllerService.getQualityItems()
    ├── Updates status → qualityControllerService.updateQualityStatus()
    │   ├── Updates quality_checks.status
    │   ├── Updates production_orders.status
    │   └── Calls refreshOrderProductionStatus()
    └── When all approved → orders.status = 'ready_for_delivery'
```

---

###### **Step-by-Step Debugging Procedures:**

**1. Orders Not Appearing in Production Dashboard**

**Check:**
```sql
-- In Supabase SQL Editor, run these queries:

-- A. Check if order has requires_production flag
SELECT id, order_number, status, requires_production, production_status
FROM orders
WHERE id = 'YOUR_ORDER_ID';

-- B. Check if production_orders records exist
SELECT po.*, oi.furniture_name
FROM production_orders po
JOIN order_items oi ON po.order_item_id = oi.id
WHERE po.order_id = 'YOUR_ORDER_ID';

-- C. Check order status
SELECT status, production_status, requires_production
FROM orders
WHERE status IN ('waiting_for_production', 'in_production', 'waiting_for_qc');
```

**Debug in Code:**
- Open `lib/services/production_service.dart`
- Check `getProductionOrders()` method (lines 11-114)
- Verify the query filters:
  - Status filter: `'waiting_for_production'` or `'in_production'`
  - Production status filter: `'pending'` or `'in_progress'`
- Add debug prints:
```dart
debugPrint('Query filters: status=$statuses, production_status=$mappedProductionStatus');
debugPrint('Orders found: ${orders.length}');
```

**Common Issues:**
- Order status is not `'waiting_for_production'` or `'in_production'`
- `production_orders` records don't exist (admin didn't approve/assign)
- RLS policy blocking access (check if user is in `production_team` table)
- `requires_production` is `false` but order needs production

**Fix:**
```sql
-- If production_orders missing, create them manually:
INSERT INTO production_orders (order_id, order_item_id, status)
SELECT o.id, oi.id, 'pending'
FROM orders o
JOIN order_items oi ON o.id = oi.order_id
WHERE o.id = 'YOUR_ORDER_ID'
AND NOT EXISTS (
  SELECT 1 FROM production_orders po 
  WHERE po.order_id = o.id AND po.order_item_id = oi.id
);

-- Or trigger sync via admin panel:
-- Admin should click "Approve Order" which calls syncOrderPipeline()
```

---

**2. Quality Checks Not Created**

**Check:**
```sql
-- A. Check if quality_checks exist for order
SELECT qc.*, oi.furniture_name
FROM quality_checks qc
JOIN order_items oi ON qc.order_item_id = oi.id
WHERE qc.order_id = 'YOUR_ORDER_ID';

-- B. Check production_orders status (should be 'quality_check')
SELECT po.status, po.order_item_id, oi.furniture_name
FROM production_orders po
JOIN order_items oi ON po.order_item_id = oi.id
WHERE po.order_id = 'YOUR_ORDER_ID';

-- C. Check order status
SELECT status, production_status
FROM orders
WHERE id = 'YOUR_ORDER_ID';
```

**Debug in Code:**
- Open `lib/services/production_service.dart`
- Check `markProductionDone()` method (lines 143-206)
- This method should:
  1. Update `production_orders.status = 'quality_check'`
  2. Update `orders.status = 'waiting_for_qc'`
  3. Create `quality_checks` records for all order_items
  4. Call `refreshOrderProductionStatus()`

**Common Issues:**
- `markProductionDone()` not called (production team didn't mark as done)
- Duplicate prevention logic blocking creation (check lines 172-201)
- RLS policy blocking insert (check `quality_checks` INSERT policy)
- Order items missing

**Fix:**
```sql
-- Manually create quality_checks if missing:
INSERT INTO quality_checks (order_id, order_item_id, status)
SELECT po.order_id, po.order_item_id, 'pending'
FROM production_orders po
WHERE po.order_id = 'YOUR_ORDER_ID'
AND po.status = 'quality_check'
AND NOT EXISTS (
  SELECT 1 FROM quality_checks qc 
  WHERE qc.order_item_id = po.order_item_id
);

-- Or trigger via production service:
-- Production team should click "Mark Production Done"
```

---

**3. Quality Checks Not Showing in QC Dashboard**

**Check:**
```sql
-- A. Check quality_checks status
SELECT qc.status, qc.order_item_id, oi.furniture_name, o.status as order_status
FROM quality_checks qc
JOIN order_items oi ON qc.order_item_id = oi.id
JOIN orders o ON qc.order_id = o.id
WHERE qc.status IN ('pending', 'in_progress', 'failed');

-- B. Check for duplicates
SELECT order_item_id, COUNT(*) as count
FROM quality_checks
GROUP BY order_item_id
HAVING COUNT(*) > 1;
```

**Debug in Code:**
- Open `lib/services/quality_controller_service.dart`
- Check `getQualityItems()` method (lines 9-117)
- This method:
  1. Queries `quality_checks` with status filter
  2. Deduplicates by `order_item_id` (lines 55-100)
  3. Filters out approved/passed items if needed

**Common Issues:**
- Quality checks have wrong status (should be 'pending', 'in_progress', or 'failed')
- Duplicate quality checks causing confusion
- RLS policy blocking access (check if user is in `quality_controllers` table)
- Query filter excluding items

**Fix:**
```sql
-- Remove duplicate quality checks (keep most recent):
DELETE FROM quality_checks qc1
WHERE EXISTS (
  SELECT 1 FROM quality_checks qc2
  WHERE qc2.order_item_id = qc1.order_item_id
  AND qc2.created_at > qc1.created_at
);

-- Update status if stuck:
UPDATE quality_checks
SET status = 'pending'
WHERE status IS NULL OR status = '';
```

---

**4. Status Not Updating Correctly**

**Check:**
```sql
-- A. Check order status vs production_status
SELECT 
  o.id,
  o.order_number,
  o.status,
  o.production_status,
  COUNT(DISTINCT po.id) as production_orders_count,
  COUNT(DISTINCT qc.id) as quality_checks_count
FROM orders o
LEFT JOIN production_orders po ON o.id = po.order_id
LEFT JOIN quality_checks qc ON o.id = qc.order_id
WHERE o.id = 'YOUR_ORDER_ID'
GROUP BY o.id, o.order_number, o.status, o.production_status;

-- B. Check production_orders statuses
SELECT status, COUNT(*) as count
FROM production_orders
WHERE order_id = 'YOUR_ORDER_ID'
GROUP BY status;

-- C. Check quality_checks statuses
SELECT status, COUNT(*) as count
FROM quality_checks
WHERE order_id = 'YOUR_ORDER_ID'
GROUP BY status;
```

**Debug in Code:**
- Open `lib/services/order_workflow_service.dart`
- Check `refreshOrderProductionStatus()` method (lines 130-186)
- This method:
  1. Gets all `production_orders` statuses for the order
  2. Gets all `quality_checks` statuses for the order
  3. Derives aggregated `production_status` using `_deriveProductionStatus()`
  4. Updates `orders.production_status`

**Status Mapping Logic:**
```dart
// From _deriveProductionStatus() (lines 207-252):
- If all production_orders.status = 'completed' AND all quality_checks approved → 'ready_for_delivery'
- If all production_orders.status = 'quality_check' or 'completed' → 'quality_check' (if not all approved)
- If any production_orders.status = 'in_progress' or 'assigned' → 'in_progress'
- Otherwise → 'pending'
```

**Common Issues:**
- `refreshOrderProductionStatus()` not called after status updates
- Status values don't match expected values
- Multiple production_orders with different statuses causing confusion

**Fix:**
```sql
-- Manually trigger status refresh (if you have a function):
-- Or update production_status directly:
UPDATE orders
SET production_status = CASE
  WHEN EXISTS (
    SELECT 1 FROM production_orders po 
    WHERE po.order_id = orders.id 
    AND po.status IN ('in_progress', 'assigned')
  ) THEN 'in_progress'
  WHEN EXISTS (
    SELECT 1 FROM production_orders po 
    WHERE po.order_id = orders.id 
    AND po.status = 'quality_check'
  ) THEN 'quality_check'
  WHEN EXISTS (
    SELECT 1 FROM production_orders po 
    WHERE po.order_id = orders.id 
    AND po.status = 'completed'
  ) AND NOT EXISTS (
    SELECT 1 FROM quality_checks qc 
    WHERE qc.order_id = orders.id 
    AND qc.status NOT IN ('approved', 'passed')
  ) THEN 'ready_for_delivery'
  ELSE 'pending'
END
WHERE id = 'YOUR_ORDER_ID';
```

---

**5. RLS Policy Issues**

**Check:**
```sql
-- A. Verify user is in correct role table
SELECT 'production_team' as role, id, email FROM production_team WHERE id = 'USER_ID'
UNION ALL
SELECT 'quality_controllers' as role, id, email FROM quality_controllers WHERE id = 'USER_ID'
UNION ALL
SELECT 'admins' as role, id, email FROM admins WHERE id = 'USER_ID';

-- B. Check RLS policies
SELECT schemaname, tablename, policyname, permissive, roles, cmd, qual
FROM pg_policies
WHERE tablename IN ('production_orders', 'quality_checks', 'orders')
ORDER BY tablename, policyname;
```

**Common RLS Issues:**
- User not in `production_team` table (can't see production_orders)
- User not in `quality_controllers` table (can't see quality_checks)
- Policy too restrictive

**Fix:**
```sql
-- Add user to production_team:
INSERT INTO production_team (id, email, full_name)
SELECT id, email, raw_user_meta_data->>'full_name'
FROM auth.users
WHERE id = 'USER_ID'
ON CONFLICT (id) DO NOTHING;

-- Add user to quality_controllers:
INSERT INTO quality_controllers (id, email, full_name)
SELECT id, email, raw_user_meta_data->>'full_name'
FROM auth.users
WHERE id = 'USER_ID'
ON CONFLICT (id) DO NOTHING;
```

---

**6. Complete Debugging Checklist**

When debugging Production/QC issues, follow this checklist:

**Step 1: Verify Order State**
- [ ] Check `orders.requires_production` is `true`
- [ ] Check `orders.status` is correct (`'waiting_for_production'`, `'in_production'`, `'waiting_for_qc'`)
- [ ] Check `orders.production_status` matches expected value

**Step 2: Verify Production Orders**
- [ ] Check `production_orders` records exist (one per order_item)
- [ ] Check `production_orders.status` is correct
- [ ] Check `production_orders.assigned_to` if assignment is needed

**Step 3: Verify Quality Checks**
- [ ] Check `quality_checks` records exist when `production_orders.status = 'quality_check'`
- [ ] Check `quality_checks.status` is correct
- [ ] Check for duplicates (should be one per order_item)

**Step 4: Verify User Permissions**
- [ ] Check user is in `production_team` table (for production access)
- [ ] Check user is in `quality_controllers` table (for QC access)
- [ ] Check RLS policies allow access

**Step 5: Verify Workflow Service**
- [ ] Check `order_workflow_service.syncOrderPipeline()` was called (creates production_orders)
- [ ] Check `order_workflow_service.refreshOrderProductionStatus()` was called (updates production_status)
- [ ] Check `order_workflow_service.ensureQualityChecksForOrder()` was called (creates quality_checks)

**Step 6: Check Service Method Calls**
- [ ] Production: `productionService.markProductionDone()` creates quality_checks
- [ ] QC: `qualityControllerService.updateQualityStatus()` updates statuses
- [ ] Admin: `adminOrderService.approveOrder()` triggers syncOrderPipeline()

---

**7. Quick Fix Commands for AI Assistant**

When asking for fixes, use these specific commands:

**Fix Missing Production Orders:**
```
"Fix missing production_orders for order [ORDER_ID]. 
Check admin_order_service.dart approveOrder() method and ensure 
it calls order_workflow_service.syncOrderPipeline(). 
Also verify the syncOrderPipeline() method creates production_orders 
records for all order_items."
```

**Fix Missing Quality Checks:**
```
"Fix quality_checks not being created when production is marked done. 
Check production_service.dart markProductionDone() method. 
Verify it creates quality_checks records for all order_items 
when production_orders.status is set to 'quality_check'."
```

**Fix Status Not Syncing:**
```
"Fix production_status not updating correctly. 
Check order_workflow_service.dart refreshOrderProductionStatus() method. 
Verify it's called after every status update in production_service.dart 
and quality_controller_service.dart."
```

**Fix QC Items Not Showing:**
```
"Fix quality checks not appearing in QC dashboard. 
Check quality_controller_service.dart getQualityItems() method. 
Verify the query filters and deduplication logic. 
Also check RLS policies for quality_checks table."
```

**Fix RLS Access Issues:**
```
"Fix production team not seeing orders. 
Check RLS policies for production_orders table. 
Verify production_team can SELECT records where assigned_to = auth.uid() 
or user is admin. Also check if user exists in production_team table."
```

#### 6. Delivery Issues

**Symptoms:**
- Assignments not showing
- Proof of delivery not saving
- Status not updating

**Debug Locations:**
- `lib/services/delivery_service.dart`
- Check delivery_assignments table
- Verify storage bucket permissions

**How to Debug:**
1. Check driver assignment creation
2. Verify storage bucket exists and has permissions
3. Check proof_of_delivery JSONB structure
4. Verify status update logic

---

## 📝 How to Command the AI Assistant

### General Command Format

When asking for fixes or features, be specific about:
1. **What** - The feature/issue
2. **Where** - The file(s) involved
3. **Expected Behavior** - What should happen
4. **Current Behavior** - What's happening now (if it's a bug)

### Example Commands

#### Fixing a Bug:
```
"Fix the login error in login_screen.dart. Users are getting 'invalid credentials' 
even with correct password. Check auth_service.dart signIn method."
```

#### Adding a Feature:
```
"Add a filter by price range in browse_screen.dart. Use furniture_service.dart 
to add a price filter parameter to getFurniture method."
```

#### Debugging an Issue:
```
"Debug why orders are not appearing in production_home_screen.dart. 
Check production_service.dart getProductionOrders method and verify 
the production_orders table has correct data."
```

#### Database Changes:
```
"Add a new column 'discount_percentage' to the furniture table. 
Update admin_furniture_service.dart to handle this field in create/update methods."
```

### Specific Service Commands

#### Authentication:
- "Fix authentication in [screen]. Check auth_service.dart"
- "Add email validation in register_screen.dart"
- "Fix password reset flow - check deep_link_service.dart and session_service.dart"

#### Orders:
- "Fix order creation in checkout_screen.dart. Check order_service.dart createOrder method"
- "Add order cancellation feature. Update order_service.dart and orders_list_screen.dart"
- "Fix order status update. Check order_workflow_service.dart"

#### Payments:
- "Fix payment submission. Check payment_service.dart submitPayment method"
- "Add payment method selection. Update payment_detail_screen.dart"
- "Fix installment payment calculation. Check payment_service.dart"

#### Production:
- "Fix production order assignment. Check production_service.dart"
- "Add material request approval. Update admin_order_service.dart"
- "Fix QC status update. Check quality_controller_service.dart"

#### Delivery:
- "Fix delivery assignment display. Check delivery_service.dart getAssignments"
- "Fix proof of delivery upload. Check delivery_service.dart submitProof"
- "Add delivery status notifications. Update delivery_service.dart"

### File-Specific Commands

#### Screens:
- "Update [screen_name]_screen.dart to add [feature]"
- "Fix UI layout in [screen_name]_screen.dart"
- "Add error handling in [screen_name]_screen.dart"

#### Services:
- "Add [method_name] method to [service_name]_service.dart"
- "Fix [method_name] in [service_name]_service.dart - [issue description]"
- "Optimize query in [service_name]_service.dart [method_name]"

#### Database:
- "Create migration for [table_name] table with [columns]"
- "Fix RLS policy for [table_name] table - [issue]"
- "Add index to [table_name] table on [column]"

---

## 🔍 Key Files Reference

### Configuration
- `lib/config/supabase_config.dart` - Supabase credentials
- `lib/main.dart` - App entry point and routing
- `.env` - Environment variables (not in repo)

### Authentication
- `lib/services/auth_service.dart` - Auth operations
- `lib/services/session_service.dart` - Session management
- `lib/services/deep_link_service.dart` - Deep link handling
- `lib/screens/login_screen.dart` - Login UI
- `lib/screens/register_screen.dart` - Registration UI

### Customer Features
- `lib/screens/home_screen.dart` - Customer home
- `lib/screens/browse_screen.dart` - Browse furniture
- `lib/screens/cart_screen.dart` - Shopping cart
- `lib/screens/checkout_screen.dart` - Checkout
- `lib/services/cart_service.dart` - Cart operations
- `lib/services/order_service.dart` - Order operations
- `lib/services/payment_service.dart` - Payment operations

### Admin Features
- `lib/screens/admin/admin_home_screen.dart` - Admin dashboard
- `lib/services/admin_*.dart` - Admin service files
- `lib/screens/admin/*_management_screen.dart` - Admin management screens

### Production/QC
- `lib/screens/production/production_home_screen.dart` - Production dashboard
- `lib/screens/quality_controller/quality_controller_home_screen.dart` - QC dashboard
- `lib/services/production_service.dart` - Production operations
- `lib/services/quality_controller_service.dart` - QC operations

### Delivery
- `lib/screens/delivery_driver/delivery_driver_home_screen.dart` - Driver dashboard
- `lib/services/delivery_service.dart` - Delivery operations

### Utilities
- `lib/services/storage_service.dart` - File uploads
- `lib/services/user_service.dart` - User role detection
- `lib/utils/date_time_utils.dart` - Date formatting

---

## 🚨 Important Notes

1. **Supabase Initialization**: The app waits for Supabase to initialize before accessing services. If you see initialization errors, check `.env` file and Supabase connection.

2. **RLS Policies**: All database operations are subject to Row Level Security. If data isn't showing, check RLS policies in Supabase dashboard.

3. **Realtime Subscriptions**: Cart uses Supabase realtime for live updates. Make sure realtime is enabled in Supabase.

4. **File Uploads**: All file uploads go through `storage_service.dart` which uses Supabase Storage. Verify bucket permissions.

5. **Role-Based Access**: User roles determine what screens/features are accessible. Check `user_service.dart` for role detection logic.

6. **Order Workflow**: Orders follow a specific status flow. Production orders are created when `requires_production = true`. Quality checks are auto-created when production status reaches 'quality_check'.

---

## 📚 Additional Resources

- **Supabase Documentation**: https://supabase.com/docs
- **Flutter Documentation**: https://flutter.dev/docs
- **SQL Migration Files**: Check root directory for `*_migration.sql` files
- **Feature Documentation**: See `ALL_FEATURES_DOCUMENTATION.md`

---

**Last Updated**: Based on current codebase structure
**Maintained By**: Development Team

