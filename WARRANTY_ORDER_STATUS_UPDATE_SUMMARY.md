# Warranty Order Status Update Implementation

## Overview

This implementation updates the warranty workflow to **use the same order ID** and **change the original order's status** when a warranty claim is approved and progresses through the warranty workflow.

---

## Key Changes

### 1. Added Warranty-Specific Order Statuses

**New Order Statuses:**
- `'warranty_pickup_scheduled'` - Warranty claim approved, pickup scheduled
- `'warranty_in_repair'` - Item picked up, in repair/replacement
- `'warranty_ready_for_return'` - Repair complete, QC passed, ready for return delivery
- `'warranty_return_delivered'` - Return delivered, awaiting customer confirmation

### 2. Order Status Flow for Warranty

```
Original Order: 'completed'
  ↓
[Admin Approves Warranty Claim]
  ↓
Order Status: 'warranty_pickup_scheduled'
  ↓
[Driver Picks Up Item]
  ↓
Order Status: 'warranty_in_repair'
  ↓
[Production Completes Repair]
  ↓
[QC Approves]
  ↓
Order Status: 'warranty_ready_for_return'
  ↓
[Driver Delivers Return]
  ↓
Order Status: 'warranty_return_delivered'
  ↓
[Customer Confirms]
  ↓
Order Status: 'completed' (back to completed)
```

---

## Implementation Details

### Database Changes

**File:** `warranty_order_status_migration.sql`

1. **Added warranty statuses to orders table:**
   ```sql
   ALTER TABLE public.orders
   ADD CONSTRAINT orders_status_check
   CHECK (status IN (
     ...existing statuses...,
     'warranty_pickup_scheduled',
     'warranty_in_repair',
     'warranty_ready_for_return',
     'warranty_return_delivered'
   ));
   ```

2. **Updated delivery trigger to handle warranty assignments:**
   - Warranty pickup assignments update order to `'warranty_pickup_scheduled'` → `'warranty_in_repair'`
   - Warranty return assignments update order to `'warranty_ready_for_return'` → `'warranty_return_delivered'`

### Service Layer Changes

#### 1. AdminWarrantyService

**File:** `lib/services/admin_warranty_service.dart`

**Change:** When warranty claim is approved, update order status to `'warranty_pickup_scheduled'`

```dart
// Update order status to warranty_pickup_scheduled when claim is approved
await _supabase
    .from('orders')
    .update({
      'status': 'warranty_pickup_scheduled',
      'updated_at': DateTime.now().toIso8601String(),
    })
    .eq('id', orderId);
```

#### 2. DeliveryService

**File:** `lib/services/delivery_service.dart`

**Change:** Removed logic that prevented warranty assignments from updating order status. Now warranty assignments update order status appropriately:

- **Warranty Pickup:**
  - `'assigned'` → Order: `'warranty_pickup_scheduled'`
  - `'picked_up'` → Order: `'warranty_in_repair'`

- **Warranty Return:**
  - `'assigned'` → Order: `'warranty_ready_for_return'`
  - `'delivered'` → Order: `'warranty_return_delivered'`

#### 3. WarrantyWorkflowService

**File:** `lib/services/warranty_workflow_service.dart`

**Change:** When return delivery assignment is created, update order status to `'warranty_ready_for_return'`

```dart
// Explicitly update order status to warranty_ready_for_return
await _supabase
    .from('orders')
    .update({
      'status': 'warranty_ready_for_return',
      'updated_at': DateTime.now().toIso8601String(),
    })
    .eq('id', orderId);
```

#### 4. OrderStatusConstants

**File:** `lib/utils/order_status_constants.dart`

**Change:** Added warranty status constants

```dart
// Warranty-specific statuses
static const String warrantyPickupScheduled = 'warranty_pickup_scheduled';
static const String warrantyInRepair = 'warranty_in_repair';
static const String warrantyReadyForReturn = 'warranty_ready_for_return';
static const String warrantyReturnDelivered = 'warranty_return_delivered';
```

---

## Complete Warranty Workflow with Order Status

### Step-by-Step Flow

1. **Customer Submits Warranty Claim**
   - `warranty_claims.status` = `'submitted'`
   - `orders.status` = `'completed'` (unchanged)

2. **Admin Approves Warranty Claim**
   - `warranty_claims.status` = `'approved'`
   - `orders.status` = `'warranty_pickup_scheduled'` ⭐ **CHANGED**
   - Creates pickup delivery assignment

3. **Admin Assigns Driver for Pickup**
   - `delivery_assignments.driver_id` = driver_id
   - `orders.status` = `'warranty_pickup_scheduled'` (unchanged)

4. **Driver Picks Up Item**
   - `delivery_assignments.status` = `'picked_up'`
   - `orders.status` = `'warranty_in_repair'` ⭐ **CHANGED**
   - Creates production workflow

5. **Production Repairs/Replaces**
   - `order_item_workflow.status` = `'in_production'`
   - `orders.status` = `'warranty_in_repair'` (unchanged)

6. **Production Completes**
   - `order_item_workflow.status` = `'quality_check'`
   - `orders.status` = `'warranty_in_repair'` (unchanged)

7. **QC Approves**
   - `order_item_workflow.status` = `'ready_to_ship'`
   - `orders.status` = `'warranty_ready_for_return'` ⭐ **CHANGED**
   - Creates return delivery assignment

8. **Admin Assigns Driver for Return**
   - `delivery_assignments.driver_id` = driver_id
   - `orders.status` = `'warranty_ready_for_return'` (unchanged)

9. **Driver Delivers Return**
   - `delivery_assignments.status` = `'delivered'`
   - `orders.status` = `'warranty_return_delivered'` ⭐ **CHANGED**
   - `warranty_claims.status` = `'awaiting_customer_confirmation'`

10. **Customer Confirms Delivery**
    - `warranty_claims.status` = `'resolved'`
    - `orders.status` = `'completed'` ⭐ **BACK TO COMPLETED**

---

## Benefits

1. ✅ **Same Order ID:** Warranty assignments use the same `order_id` as the original order
2. ✅ **Status Tracking:** Order status reflects warranty workflow progress
3. ✅ **Clear Visibility:** Easy to see warranty status from order view
4. ✅ **No Duplicate Orders:** Single order ID tracks both original delivery and warranty workflow

---

## Files Modified

1. ✅ `warranty_order_status_migration.sql` - Database migration
2. ✅ `lib/services/admin_warranty_service.dart` - Update order status on approval
3. ✅ `lib/services/delivery_service.dart` - Allow warranty assignments to update order status
4. ✅ `lib/services/warranty_workflow_service.dart` - Update order status when return assignment created
5. ✅ `lib/utils/order_status_constants.dart` - Add warranty status constants

---

## Next Steps

1. **Run Database Migration:**
   ```sql
   -- Execute warranty_order_status_migration.sql
   ```

2. **Test Complete Workflow:**
   - Verify order status changes from `'completed'` to `'warranty_pickup_scheduled'` when claim approved
   - Verify order status changes to `'warranty_in_repair'` when pickup is complete
   - Verify order status changes to `'warranty_ready_for_return'` when QC approves
   - Verify order status changes to `'warranty_return_delivered'` when return is delivered
   - Verify order status returns to `'completed'` when customer confirms

3. **Update UI:**
   - Display warranty statuses in order detail screens
   - Add status labels for warranty statuses

---

**Implementation Date:** Current  
**Status:** ✅ Complete and Ready for Testing



























