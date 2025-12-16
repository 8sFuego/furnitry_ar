# Complete Order and Warranty Tracking Flow Analysis

## Executive Summary

This document provides a comprehensive analysis of how your FurniTry AR system handles order tracking from customer creation through delivery, warranty activation, and warranty claim processing. The system supports three order types: **Regular Orders**, **Customized Orders**, and **Completed Orders with Warranty Claims**.

---

## 📋 Table of Contents

1. [Regular Order Flow](#1-regular-order-flow)
2. [Customized Order Flow](#2-customized-order-flow)
3. [Warranty Activation Flow](#3-warranty-activation-flow)
4. [Warranty Claim Submission & Validation](#4-warranty-claim-submission--validation)
5. [Warranty Claim Processing Flow](#5-warranty-claim-processing-flow)
6. [Database Schema Overview](#6-database-schema-overview)
7. [Key Services & Functions](#7-key-services--functions)
8. [Tracking Optimization Opportunities](#8-tracking-optimization-opportunities)

---

## 1. Regular Order Flow

### 1.1 Customer Creates Order

**File:** `lib/services/order_service.dart`  
**Method:** `createOrder()`

**Process:**
1. Customer adds items to cart
2. Customer proceeds to checkout
3. System checks stock availability for each item
4. Creates order with initial status

**Database Operations:**
```sql
-- Create order
INSERT INTO orders (
  customer_id,
  status,                    -- 'pending_admin_approval'
  production_status,          -- 'not_required' (if in stock) or 'pending' (if out of stock)
  requires_production,        -- false (if in stock) or true (if out of stock)
  requires_customization,     -- false for regular orders
  payment_status,             -- 'pending'
  stock_deducted              -- false (deducted when payment submitted)
)

-- Create order items
INSERT INTO order_items (
  order_id,
  furniture_id,
  furniture_name,
  quantity,
  subtotal
)

-- If in stock: Deduct stock immediately
UPDATE furniture SET stock_quantity = stock_quantity - quantity WHERE id = furniture_id
```

**Status Set:**
- `orders.status` = `'pending_admin_approval'`
- `orders.production_status` = `'not_required'` (if in stock) or `'pending'` (if out of stock)

---

### 1.2 Admin Approves Order

**File:** `lib/services/admin_order_service.dart`  
**Method:** `approveOrder()`

**Process:**
1. Admin reviews order
2. Admin approves order
3. System creates workflow records for each order item
4. System determines next status based on stock/production needs

**Database Operations:**
```sql
-- Update order status
UPDATE orders SET
  status = CASE
    WHEN requires_production THEN 'waiting_for_production'
    ELSE 'waiting_for_qc'
  END,
  production_status = CASE
    WHEN requires_production THEN 'pending'
    ELSE 'quality_check'
  END

-- Create workflow records (one per order_item)
INSERT INTO order_item_workflow (
  order_id,
  order_item_id,
  status,                     -- 'approved' (needs production) or 'quality_check' (in stock)
  priority
)
```

**Status Transitions:**
- If in stock: `orders.status` → `'waiting_for_qc'`, `order_item_workflow.status` → `'quality_check'`
- If out of stock: `orders.status` → `'waiting_for_production'`, `order_item_workflow.status` → `'approved'`

---

### 1.3 Production Team (If Required)

**File:** `lib/services/production_service.dart`

**Process:**
1. Production team views orders with `order_item_workflow.status` = `'approved'`
2. Production team starts production
3. Production team marks production as complete

**Database Operations:**
```sql
-- Start production
UPDATE order_item_workflow SET
  status = 'in_production',
  production_started_at = NOW(),
  assigned_to = production_team_member_id
WHERE order_item_id = order_item_id

-- Update order status
UPDATE orders SET
  status = 'in_production',
  production_status = 'in_progress'

-- Mark production done
UPDATE order_item_workflow SET
  status = 'quality_check',
  production_completed_at = NOW()
WHERE order_item_id = order_item_id

-- Update order status
UPDATE orders SET
  status = 'waiting_for_qc',
  production_status = 'quality_check'
```

**Status Transitions:**
- `order_item_workflow.status`: `'approved'` → `'in_production'` → `'quality_check'`
- `orders.status`: `'waiting_for_production'` → `'in_production'` → `'waiting_for_qc'`

---

### 1.4 Quality Control

**File:** `lib/services/quality_controller_service.dart`

**Process:**
1. QC team views orders with `order_item_workflow.status` = `'quality_check'`
2. QC performs quality check
3. QC approves or fails the item

**Database Operations:**
```sql
-- QC Approves
UPDATE order_item_workflow SET
  status = 'qc_approved',
  qc_started_at = NOW(),
  qc_completed_at = NOW(),
  quality_controller_id = qc_user_id,
  qc_notes = notes
WHERE id = workflow_id

-- Check if all items approved
SELECT COUNT(*) FROM order_item_workflow 
WHERE order_id = order_id 
  AND status NOT IN ('qc_approved', 'ready_to_ship')

-- If all approved, update order
UPDATE orders SET
  status = 'ready_for_delivery',
  production_status = 'ready_for_delivery'
WHERE id = order_id

-- QC Fails (sends back to production)
UPDATE order_item_workflow SET
  status = 'qc_failed',
  qc_notes = notes,
  qc_defects = defects_json,
  qc_images = images_array
WHERE id = workflow_id
-- Item goes back to production for rework
```

**Status Transitions:**
- **Approve:** `order_item_workflow.status`: `'quality_check'` → `'qc_approved'`
- **If all items approved:** `orders.status` → `'ready_for_delivery'`
- **Fail:** `order_item_workflow.status`: `'quality_check'` → `'qc_failed'` (goes back to production)

---

### 1.5 Admin Assigns Driver

**File:** `lib/services/admin_shipping_service.dart`  
**Method:** `assignDriver()`

**Process:**
1. Admin views orders with `orders.status` = `'ready_for_delivery'`
2. Admin selects driver
3. System creates delivery assignment

**Database Operations:**
```sql
-- Create delivery assignment
INSERT INTO delivery_assignments (
  order_id,
  driver_id,
  status,                     -- 'assigned'
  shipping_address,
  shipping_cost,
  assigned_at
)
```

**Status Set:**
- `delivery_assignments.status` = `'assigned'`
- `orders.status` remains `'ready_for_delivery'` (until driver picks up)

---

### 1.6 Delivery Driver

**File:** `lib/services/delivery_service.dart`

**Process:**
1. Driver views assigned deliveries
2. Driver picks up order
3. Driver marks as in transit / out for delivery
4. Driver delivers order
5. Driver submits proof of delivery

**Database Operations:**
```sql
-- Pick up
UPDATE delivery_assignments SET
  status = 'picked_up',
  picked_up_at = NOW()
WHERE id = assignment_id

-- In transit / Out for delivery
UPDATE delivery_assignments SET
  status = 'out_for_delivery',
  shipped_at = NOW()
WHERE id = assignment_id

-- Database trigger automatically updates:
-- orders.status = 'out_for_delivery'

-- Deliver
UPDATE delivery_assignments SET
  status = 'delivered',
  delivered_at = NOW(),
  proof_of_delivery = proof_json
WHERE id = assignment_id

-- Database trigger automatically updates:
-- orders.status = 'delivered'
-- orders.delivered_at = NOW()
```

**Status Transitions:**
- `delivery_assignments.status`: `'assigned'` → `'picked_up'` → `'out_for_delivery'` → `'delivered'`
- `orders.status`: `'ready_for_delivery'` → `'out_for_delivery'` → `'delivered'` (via trigger)

---

### 1.7 Customer Confirms Delivery

**File:** `lib/services/order_service.dart`  
**Method:** `markOrderAsComplete()`

**Process:**
1. Customer views delivered order
2. Customer confirms delivery
3. System shows rating/review popup
4. System activates warranties (automatic)

**Database Operations:**
```sql
-- Mark order as completed
UPDATE orders SET
  status = 'completed',
  updated_at = NOW()
WHERE id = order_id

-- Database trigger automatically creates warranties
-- (See Warranty Activation Flow section)
```

**Status Set:**
- `orders.status` = `'completed'` (final state)

---

## 2. Customized Order Flow

### 2.1 Custom Design Submission

**File:** `lib/services/custom_design_service.dart`  
**Method:** `submitCustomDesign()`

**Process:**
1. Customer submits custom design with specifications
2. System creates custom design record

**Database Operations:**
```sql
INSERT INTO custom_designs (
  customer_id,
  title,
  description,
  design_files,               -- JSONB array of image URLs
  specifications,              -- JSONB with dimensions, materials, etc.
  status,                      -- 'pending'
  estimated_price,
  payment_status               -- 'pending'
)
```

**Status Set:**
- `custom_designs.status` = `'pending'`

---

### 2.2 Admin Reviews & Approves Design

**Process:**
1. Admin reviews design
2. Admin sets final price (negotiation may occur)
3. Admin approves design

**Database Operations:**
```sql
UPDATE custom_designs SET
  status = 'approved',
  final_price = price,
  payment_status = 'accepted'
WHERE id = custom_design_id
```

**Status Set:**
- `custom_designs.status` = `'approved'`

---

### 2.3 Customer Creates Order from Custom Design

**File:** `lib/services/custom_design_service.dart`  
**Method:** `createCustomDesignPayment()`

**Process:**
1. Customer accepts price
2. Customer creates order from custom design
3. System links order to custom design

**Database Operations:**
```sql
-- Create order linked to custom design
INSERT INTO orders (
  customer_id,
  custom_design_id,           -- Links to custom_designs table
  status,                      -- 'pending_admin_approval'
  requires_production,         -- true (always requires production)
  requires_customization,      -- true
  production_status,          -- 'pending'
  order_type                   -- 'custom_design'
)
```

**Status Set:**
- `orders.status` = `'pending_admin_approval'`
- `orders.order_type` = `'custom_design'`
- `orders.requires_production` = `true`

---

### 2.4 Rest of Flow

The rest of the flow (Admin Approval → Production → QC → Delivery → Completion) follows the same pattern as Regular Orders, but:
- Always requires production (`requires_production` = `true`)
- Always goes through production workflow
- Custom design status syncs with order status via database trigger

---

## 3. Warranty Activation Flow

### 3.1 Automatic Warranty Creation

**File:** `auto_warranty_creation_migration.sql`  
**Function:** `create_warranties_for_delivered_order()`

**Trigger:** Fires when `orders.status` changes to `'delivered'` or `'completed'`

**Process:**
1. Order is marked as `'delivered'` or `'completed'`
2. Database trigger fires automatically
3. System creates 4 warranty types per order item:
   - **7-Day Replacement Warranty** (`warranty_type` = `'replacement'`)
   - **30-Day Functional Warranty** (`warranty_type` = `'functional'`)
   - **6-Month Structural Warranty** (`warranty_type` = `'structural'`)
   - **1-Year Manufacturer Warranty** (`warranty_type` = `'manufacturer'`)

**Database Operations:**
```sql
-- Trigger function automatically executes:
FOR EACH order_item IN order:
  -- Create 7-Day Replacement Warranty
  INSERT INTO warranties (
    order_id,
    order_item_id,
    customer_id,
    furniture_id,
    warranty_type,             -- 'replacement'
    warranty_period_months,     -- 7 days = 0.23 months
    warranty_start_date,        -- orders.delivered_at or CURRENT_DATE
    warranty_end_date,          -- warranty_start_date + 7 days
    status                      -- 'active'
  )
  
  -- Create 30-Day Functional Warranty
  INSERT INTO warranties (
    warranty_type,              -- 'functional'
    warranty_period_months,      -- 1 month
    ...
  )
  
  -- Create 6-Month Structural Warranty
  INSERT INTO warranties (
    warranty_type,              -- 'structural'
    warranty_period_months,      -- 6 months
    ...
  )
  
  -- Create 1-Year Manufacturer Warranty
  INSERT INTO warranties (
    warranty_type,              -- 'manufacturer'
    warranty_period_months,      -- 12 months
    ...
  )
```

**Key Points:**
- Warranties are created **automatically** when order is delivered/completed
- Each order item gets **4 warranty records** (one per warranty type)
- Warranty start date = `orders.delivered_at` (or current date if null)
- All warranties start with `status` = `'active'`

---

## 4. Warranty Claim Submission & Validation

### 4.1 Customer Views Warranties

**File:** `lib/services/warranty_service.dart`  
**Method:** `getCustomerWarranties()`

**Process:**
1. Customer views their warranties
2. System shows only active warranties (not expired)
3. Customer selects warranty to file claim

**Database Operations:**
```sql
SELECT * FROM warranties
WHERE customer_id = customer_id
  AND status = 'active'
  AND warranty_end_date >= CURRENT_DATE
ORDER BY warranty_end_date DESC
```

---

### 4.2 Customer Files Warranty Claim

**File:** `lib/screens/warranty_claim_form_screen.dart`  
**Method:** `_checkExistingClaim()`

**Validation Process:**
1. **Check if warranty is expired:**
   ```dart
   final status = warranty['status'];
   final warrantyEndDate = warranty['warranty_end_date'];
   final isExpired = status == 'expired' || 
                    (warrantyEndDate != null && 
                     DateTime.parse(warrantyEndDate).isBefore(DateTime.now()));
   ```

2. **Check if warranty is active:**
   - Warranty status must be `'active'`
   - Current date must be before `warranty_end_date`

3. **Check if claim already exists:**
   ```dart
   final claimsRaw = warranty['warranty_claims'] as List<dynamic>? ?? [];
   if (claimsRaw.isNotEmpty) {
     // Navigate to existing claim detail screen
     // Prevent duplicate claims
   }
   ```

**Key Validation Rules:**
- ✅ Warranty must be `'active'` (not `'expired'`, `'voided'`, or `'cancelled'`)
- ✅ Current date must be before `warranty_end_date`
- ✅ No existing claim for this warranty (one claim per warranty at a time)
- ✅ Customer can only file claim on warranties they own

**Database Operations:**
```sql
-- Create warranty claim
INSERT INTO warranty_claims (
  warranty_id,
  order_id,
  order_item_id,
  customer_id,
  claim_number,               -- Auto-generated: WC-YYYYMMDD-XXXX
  claim_type,                  -- 'damage', 'defect', 'delivery_issue', 'other'
  description,
  issue_details,               -- JSONB
  images,                      -- TEXT[] array of image URLs
  status                        -- 'submitted'
)
```

**Status Set:**
- `warranty_claims.status` = `'submitted'`

---

## 5. Warranty Claim Processing Flow

### 5.1 Admin Reviews Claim

**File:** `lib/services/admin_warranty_service.dart`  
**Method:** `getAllWarrantyClaims()`

**Process:**
1. Admin views submitted claims
2. Admin reviews claim details, images, and warranty information
3. Admin decides to approve or reject

**Database Operations:**
```sql
SELECT * FROM warranty_claims
WHERE status = 'submitted'
ORDER BY created_at DESC
```

---

### 5.2 Admin Approves Claim

**File:** `lib/services/admin_warranty_service.dart`  
**Method:** `updateWarrantyClaimStatus()`

**Process:**
1. Admin approves claim
2. Admin sets resolution type (`'repair'` or `'replacement'`)
3. System creates pickup delivery assignment
4. System updates order status

**Database Operations:**
```sql
-- Update warranty claim
UPDATE warranty_claims SET
  status = 'approved',
  resolution_type = 'repair',  -- or 'replacement'
  admin_notes = notes,
  updated_at = NOW()
WHERE id = claim_id

-- Update order status
UPDATE orders SET
  status = 'warranty_pickup_scheduled',
  updated_at = NOW()
WHERE id = order_id

-- Create pickup delivery assignment (via WarrantyWorkflowService)
INSERT INTO delivery_assignments (
  order_id,
  warranty_claim_id,
  order_item_id,
  status,                      -- 'assigned'
  shipping_method,             -- 'warranty_pickup'
  shipping_address,             -- From orders.shipping_address
  assigned_at
)
```

**Status Transitions:**
- `warranty_claims.status`: `'submitted'` → `'approved'`
- `orders.status`: `'completed'` → `'warranty_pickup_scheduled'`
- `delivery_assignments.status`: `'assigned'` (new record created)

---

### 5.3 Admin Assigns Driver for Pickup

**File:** `lib/services/admin_shipping_service.dart`  
**Method:** `assignDriver()`

**Process:**
1. Admin views pickup assignments
2. Admin assigns driver to pickup
3. Driver receives assignment

**Database Operations:**
```sql
UPDATE delivery_assignments SET
  driver_id = driver_id,
  delivery_date = delivery_date,
  delivery_time_slot = time_slot
WHERE id = assignment_id
  AND shipping_method = 'warranty_pickup'
```

**Status:**
- `delivery_assignments.status` remains `'assigned'` (until driver picks up)

---

### 5.4 Driver Picks Up Item

**File:** `lib/services/delivery_service.dart`  
**Method:** `updateDeliveryStatus()`

**Process:**
1. Driver marks pickup as complete
2. System updates delivery assignment status
3. System creates production workflow for repair
4. System updates order status

**Database Operations:**
```sql
-- Update delivery assignment
UPDATE delivery_assignments SET
  status = 'picked_up',
  picked_up_at = NOW()
WHERE id = assignment_id

-- Database trigger automatically updates:
-- orders.status = 'warranty_in_repair'

-- Create/update production workflow (via WarrantyWorkflowService)
INSERT INTO order_item_workflow (
  order_id,
  order_item_id,
  status,                      -- 'approved' (ready for production)
  warranty_claim_id
) ON CONFLICT (order_item_id) DO UPDATE
SET status = 'approved'

-- Update warranty claim
UPDATE warranty_claims SET
  status = 'in_progress',
  updated_at = NOW()
WHERE id = warranty_claim_id
```

**Status Transitions:**
- `delivery_assignments.status`: `'assigned'` → `'picked_up'`
- `orders.status`: `'warranty_pickup_scheduled'` → `'warranty_in_repair'` (via trigger)
- `warranty_claims.status`: `'approved'` → `'in_progress'`
- `order_item_workflow.status`: `'approved'` (created/updated for repair)

---

### 5.5 Production Team Repairs Item

**File:** `lib/services/production_service.dart`

**Process:**
1. Production team views warranty repair orders
2. Production team starts repair
3. Production team completes repair

**Database Operations:**
```sql
-- Start repair
UPDATE order_item_workflow SET
  status = 'in_production',
  production_started_at = NOW(),
  assigned_to = production_team_member_id
WHERE order_item_id = order_item_id
  AND warranty_claim_id IS NOT NULL

-- Mark repair done
UPDATE order_item_workflow SET
  status = 'quality_check',
  production_completed_at = NOW()
WHERE order_item_id = order_item_id
```

**Status Transitions:**
- `order_item_workflow.status`: `'approved'` → `'in_production'` → `'quality_check'`
- `orders.status` remains `'warranty_in_repair'`

---

### 5.6 Quality Control Checks Repair

**File:** `lib/services/quality_controller_service.dart`

**Process:**
1. QC team views warranty repair items
2. QC performs quality check
3. QC approves or fails the repair

**Database Operations:**
```sql
-- QC Approves
UPDATE order_item_workflow SET
  status = 'qc_approved',
  qc_started_at = NOW(),
  qc_completed_at = NOW(),
  quality_controller_id = qc_user_id,
  qc_notes = notes
WHERE id = workflow_id

-- Update order status
UPDATE orders SET
  status = 'warranty_ready_for_return',
  production_status = 'ready_for_delivery'
WHERE id = order_id

-- Create return delivery assignment (via admin or automatic)
INSERT INTO delivery_assignments (
  order_id,
  warranty_claim_id,
  order_item_id,
  status,                      -- 'assigned'
  shipping_method,             -- 'warranty_return'
  shipping_address,             -- From orders.shipping_address
  assigned_at
)

-- QC Fails (sends back to production)
UPDATE order_item_workflow SET
  status = 'qc_failed',
  qc_notes = notes,
  qc_defects = defects_json
WHERE id = workflow_id
-- Item goes back to production for rework
```

**Status Transitions:**
- **Approve:** `order_item_workflow.status`: `'quality_check'` → `'qc_approved'`
- **If approved:** `orders.status`: `'warranty_in_repair'` → `'warranty_ready_for_return'`
- **Fail:** `order_item_workflow.status`: `'quality_check'` → `'qc_failed'` (back to production)

---

### 5.7 Admin Assigns Driver for Return Delivery

**File:** `lib/services/admin_shipping_service.dart`  
**Method:** `assignDriver()`

**Process:**
1. Admin views return delivery assignments
2. Admin assigns driver
3. Driver receives assignment

**Database Operations:**
```sql
UPDATE delivery_assignments SET
  driver_id = driver_id,
  delivery_date = delivery_date,
  delivery_time_slot = time_slot
WHERE id = assignment_id
  AND shipping_method = 'warranty_return'
```

**Status:**
- `delivery_assignments.status` remains `'assigned'` (until driver delivers)

---

### 5.8 Driver Delivers Repaired Item

**File:** `lib/services/delivery_service.dart`  
**Method:** `updateDeliveryStatus()`

**Process:**
1. Driver marks delivery as complete
2. System updates delivery assignment
3. System updates warranty claim status
4. System updates order status

**Database Operations:**
```sql
-- Update delivery assignment
UPDATE delivery_assignments SET
  status = 'delivered',
  delivered_at = NOW(),
  proof_of_delivery = proof_json
WHERE id = assignment_id

-- Database trigger automatically updates:
-- orders.status = 'warranty_return_delivered'

-- Update warranty claim (via WarrantyWorkflowService)
UPDATE warranty_claims SET
  status = 'awaiting_customer_confirmation',
  return_delivery_assignment_id = assignment_id,
  updated_at = NOW()
WHERE id = warranty_claim_id
```

**Status Transitions:**
- `delivery_assignments.status`: `'assigned'` → `'delivered'`
- `orders.status`: `'warranty_ready_for_return'` → `'warranty_return_delivered'` (via trigger)
- `warranty_claims.status`: `'in_progress'` → `'awaiting_customer_confirmation'`

---

### 5.9 Customer Confirms Receipt

**File:** `lib/services/warranty_service.dart`  
**Method:** `confirmWarrantyReturn()`

**Process:**
1. Customer views delivered warranty return
2. Customer confirms receipt
3. System marks claim as resolved

**Database Operations:**
```sql
UPDATE warranty_claims SET
  status = 'resolved',
  customer_confirmed_at = NOW(),
  resolved_at = NOW(),
  updated_at = NOW()
WHERE id = claim_id
```

**Status Transitions:**
- `warranty_claims.status`: `'awaiting_customer_confirmation'` → `'resolved'` (final state)

---

## 6. Database Schema Overview

### 6.1 Key Tables

#### `orders`
- **Purpose:** Main order record
- **Key Fields:**
  - `status`: Overall order status (customer-facing)
  - `production_status`: Production/QC workflow status
  - `payment_status`: Payment tracking
  - `order_type`: `'regular'` or `'custom_design'`
  - `requires_production`: Boolean flag
  - `requires_customization`: Boolean flag

#### `order_items`
- **Purpose:** Individual items in an order
- **Key Fields:**
  - `order_id`: Links to orders
  - `furniture_id`: Links to furniture
  - `quantity`: Item quantity
  - `furniture_name`: Snapshot of furniture name at time of order

#### `order_item_workflow`
- **Purpose:** Unified workflow tracking per order item
- **Key Fields:**
  - `order_id`: Links to orders
  - `order_item_id`: Links to order_items (UNIQUE)
  - `status`: Workflow status (`'pending_approval'`, `'approved'`, `'in_production'`, `'quality_check'`, `'qc_approved'`, `'qc_failed'`, `'ready_to_ship'`)
  - `warranty_claim_id`: Links to warranty_claims (for warranty repairs)
  - `assigned_to`: Production team member
  - `quality_controller_id`: QC person

#### `delivery_assignments`
- **Purpose:** Driver delivery tracking
- **Key Fields:**
  - `order_id`: Links to orders
  - `driver_id`: Links to users (delivery driver)
  - `status`: Delivery status (`'assigned'`, `'picked_up'`, `'in_transit'`, `'out_for_delivery'`, `'delivered'`, `'completed'`, `'delivered_back_to_shop'`)
  - `warranty_claim_id`: Links to warranty_claims (for warranty pickups/returns)
  - `order_item_id`: Links to order_items (for warranty assignments)
  - `shipping_method`: `'standard'`, `'warranty_pickup'`, or `'warranty_return'`

#### `warranties`
- **Purpose:** Warranty information per order item
- **Key Fields:**
  - `order_id`: Links to orders
  - `order_item_id`: Links to order_items
  - `customer_id`: Links to users
  - `warranty_type`: `'replacement'`, `'functional'`, `'structural'`, `'manufacturer'`
  - `warranty_start_date`: Start date
  - `warranty_end_date`: End date
  - `status`: `'active'`, `'expired'`, `'voided'`, `'cancelled'`

#### `warranty_claims`
- **Purpose:** Customer warranty claims
- **Key Fields:**
  - `warranty_id`: Links to warranties
  - `order_id`: Links to orders
  - `order_item_id`: Links to order_items
  - `customer_id`: Links to users
  - `claim_number`: Auto-generated unique claim number
  - `claim_type`: `'damage'`, `'defect'`, `'delivery_issue'`, `'other'`
  - `status`: `'submitted'`, `'under_review'`, `'approved'`, `'rejected'`, `'in_progress'`, `'awaiting_customer_confirmation'`, `'resolved'`, `'closed'`
  - `resolution_type`: `'repair'`, `'replacement'`, `'refund'`, `'partial_refund'`, `'denied'`
  - `return_delivery_assignment_id`: Links to delivery_assignments (for return delivery)

---

### 6.2 Database Triggers

#### Trigger 1: Auto-Create Warranties
- **Function:** `create_warranties_for_delivered_order()`
- **Fires:** When `orders.status` changes to `'delivered'` or `'completed'`
- **Action:** Creates 4 warranty records per order item

#### Trigger 2: Update Order Status from Delivery
- **Function:** `update_order_status_from_delivery()`
- **Fires:** When `delivery_assignments.status` changes
- **Action:** Updates `orders.status` based on delivery assignment status and shipping method
  - Regular delivery: `'ready_for_delivery'` → `'out_for_delivery'` → `'delivered'`
  - Warranty pickup: `'warranty_pickup_scheduled'` → `'warranty_in_repair'`
  - Warranty return: `'warranty_ready_for_return'` → `'warranty_return_delivered'`

---

## 7. Key Services & Functions

### 7.1 Order Services

#### `OrderService` (`lib/services/order_service.dart`)
- `createOrder()`: Creates order from cart
- `markOrderAsComplete()`: Marks order as completed

#### `AdminOrderService` (`lib/services/admin_order_service.dart`)
- `approveOrder()`: Approves order and creates workflow records

#### `OrderWorkflowService` (`lib/services/order_workflow_service.dart`)
- `syncOrderPipeline()`: Creates/updates workflow records for order items

---

### 7.2 Production Services

#### `ProductionService` (`lib/services/production_service.dart`)
- `getProductionOrders()`: Gets orders for production team
- `startProduction()`: Starts production on order item
- `completeProduction()`: Marks production as done

---

### 7.3 Quality Control Services

#### `QualityControllerService` (`lib/services/quality_controller_service.dart`)
- `getQCItems()`: Gets items for QC check
- `approveQC()`: Approves QC check
- `failQC()`: Fails QC check (sends back to production)

---

### 7.4 Delivery Services

#### `DeliveryService` (`lib/services/delivery_service.dart`)
- `getAssignments()`: Gets delivery assignments for driver
- `updateDeliveryStatus()`: Updates delivery status
- `submitProofOfDelivery()`: Submits proof of delivery

#### `AdminShippingService` (`lib/services/admin_shipping_service.dart`)
- `assignDriver()`: Assigns driver to delivery assignment

---

### 7.5 Warranty Services

#### `WarrantyService` (`lib/services/warranty_service.dart`)
- `getCustomerWarranties()`: Gets customer warranties
- `getWarrantyById()`: Gets warranty details
- `createWarrantyClaim()`: Creates warranty claim
- `confirmWarrantyReturn()`: Confirms warranty return delivery

#### `AdminWarrantyService` (`lib/services/admin_warranty_service.dart`)
- `getAllWarrantyClaims()`: Gets all warranty claims
- `updateWarrantyClaimStatus()`: Updates warranty claim status
- `getWarrantyClaimById()`: Gets warranty claim details

#### `WarrantyWorkflowService` (`lib/services/warranty_workflow_service.dart`)
- `handleClaimApproval()`: Creates pickup delivery assignment when claim approved
- `handleWarrantyPickup()`: Creates production workflow when item picked up
- `handleReturnDelivery()`: Updates claim status when return delivered
- `confirmWarrantyReturn()`: Marks claim as resolved when customer confirms

---

## 8. Tracking Optimization Opportunities

### 8.1 Current Strengths

✅ **Unified Workflow Tracking:** `order_item_workflow` table tracks each order item individually  
✅ **Automatic Warranty Creation:** Warranties created automatically when order is delivered  
✅ **Warranty Claim Validation:** System checks if warranty is active and has no existing claim  
✅ **Status Synchronization:** Database triggers keep order status in sync with delivery assignments  
✅ **Warranty-Specific Order Statuses:** Separate statuses for warranty pickup, repair, and return

### 8.2 Potential Optimizations

#### 8.2.1 Enhanced Tracking Visibility

**Issue:** Customers may not see detailed tracking for warranty claims  
**Solution:** Add tracking timeline view showing:
- Claim submission date
- Admin review date
- Pickup scheduled date
- Pickup completed date
- Repair start date
- QC check date
- Return delivery scheduled date
- Return delivery completed date

#### 8.2.2 Warranty Claim Status Validation

**Current:** Frontend checks for existing claims  
**Enhancement:** Add database constraint or trigger to prevent duplicate claims at database level

#### 8.2.3 Packaging Step Tracking

**Current:** Goes directly from QC to ready for delivery  
**Enhancement:** Add explicit packaging step in workflow:
- `order_item_workflow.status`: Add `'packaging'` status
- Track packaging completion before delivery assignment

#### 8.2.4 Warranty Type-Specific Claim Rules

**Current:** All warranty types can have claims  
**Enhancement:** Add validation rules per warranty type:
- Replacement warranty: Only within 7 days
- Functional warranty: Only within 30 days
- Structural warranty: Only within 6 months
- Manufacturer warranty: Only within 1 year

#### 8.2.5 Order Status History

**Current:** No explicit history table  
**Enhancement:** Create `order_status_history` table to track all status changes with timestamps and user IDs

#### 8.2.6 Warranty Claim Workflow Visibility

**Enhancement:** Add dashboard showing:
- Number of warranty claims by status
- Average repair time
- Most common claim types
- Warranty claim resolution rate

---

## 9. Summary

### 9.1 Order Flow Summary

**Regular Order:**
```
Customer → Admin → Production (if needed) → QC → Admin (assign driver) → Driver → Customer → Completed → Warranties Activated
```

**Customized Order:**
```
Customer (custom design) → Admin (approve design) → Customer (create order) → Admin → Production → QC → Admin (assign driver) → Driver → Customer → Completed → Warranties Activated
```

### 9.2 Warranty Claim Flow Summary

```
Customer (file claim) → Admin (review & approve) → Admin (assign pickup driver) → Driver (pickup) → Production (repair) → QC (check) → Admin (assign return driver) → Driver (deliver) → Customer (confirm) → Resolved
```

### 9.3 Key Tracking Points

1. **Order Status:** Tracks overall order progress
2. **Production Status:** Tracks production/QC workflow
3. **Workflow Status:** Tracks individual order item progress
4. **Delivery Status:** Tracks delivery assignment progress
5. **Warranty Status:** Tracks warranty validity
6. **Warranty Claim Status:** Tracks warranty claim processing

---

**Last Updated:** Based on comprehensive codebase analysis  
**Database Schema Version:** As provided in user query  
**Codebase Status:** All flows implemented and functional
















