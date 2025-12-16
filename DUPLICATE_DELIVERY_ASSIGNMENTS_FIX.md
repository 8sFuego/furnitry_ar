# Fix for Duplicate Delivery Assignments

## Problem Analysis

### Root Cause
The duplicate delivery assignments were being created because:

1. **Incomplete Duplicate Check**: The code only checked for existing assignments with **active statuses** (`'assigned'`, `'picked_up'`, `'in_transit'`, `'out_for_delivery'`). If an assignment was `'delivered'`, `'completed'`, `'failed'`, or `'cancelled'`, it wouldn't be found and a duplicate would be created.

2. **No Database Constraint**: There was no unique constraint at the database level to prevent duplicates for the same `warranty_claim_id` + `shipping_method` combination.

3. **Race Condition**: If two requests tried to create an assignment simultaneously, both could pass the duplicate check and both would insert.

### Why Multiple Assignments Per Order ID is Expected
- **Regular Order**: One assignment with `shipping_method = 'standard'` and `warranty_claim_id = NULL`
- **Warranty Pickup**: One assignment with `shipping_method = 'warranty_pickup'` and `warranty_claim_id = claim_id`
- **Warranty Return**: One assignment with `shipping_method = 'warranty_return'` and `warranty_claim_id = claim_id`

So the same `order_id` can have **up to 3 assignments** (regular + pickup + return), which is correct.

The problem was **duplicate warranty assignments** (multiple pickups or multiple returns for the same claim).

---

## Solution

### 1. Database Constraint (Primary Fix)

**File:** `fix_duplicate_delivery_assignments.sql`

**Changes:**
- ✅ Cleans up existing duplicates (keeps most recent)
- ✅ Adds unique constraint: `(warranty_claim_id, shipping_method)` WHERE `warranty_claim_id IS NOT NULL`
- ✅ Prevents duplicate warranty pickup/return assignments at database level

**Constraint:**
```sql
CREATE UNIQUE INDEX idx_delivery_assignments_warranty_unique
ON delivery_assignments(warranty_claim_id, shipping_method)
WHERE warranty_claim_id IS NOT NULL 
  AND shipping_method IN ('warranty_pickup', 'warranty_return');
```

This ensures:
- One `warranty_pickup` assignment per warranty claim
- One `warranty_return` assignment per warranty claim
- Multiple assignments per `order_id` are still allowed (for regular + warranty)

### 2. Improved Code-Level Check

**File:** `lib/services/warranty_workflow_service.dart`

**Changes:**
- ✅ **Pickup Check**: Now checks for ANY existing assignment (all statuses), not just active ones
- ✅ **Return Check**: Now checks for ANY existing assignment (all statuses), not just active ones
- ✅ **Error Handling**: Added try-catch around INSERT to handle unique constraint violations gracefully

**Before:**
```dart
// Only checked active statuses
.inFilter('status', ['assigned', 'picked_up', 'in_transit', 'out_for_delivery'])
```

**After:**
```dart
// Checks ALL statuses (including delivered, completed, cancelled)
.eq('warranty_claim_id', claimId)
.eq('shipping_method', 'warranty_pickup')
// No status filter - checks all statuses
```

---

## Implementation Details

### Database Migration

**File:** `fix_duplicate_delivery_assignments.sql`

1. **Cleanup Existing Duplicates:**
   ```sql
   -- Keeps the most recent assignment, deletes older duplicates
   WITH duplicates AS (
       SELECT id, warranty_claim_id, shipping_method,
              ROW_NUMBER() OVER (PARTITION BY warranty_claim_id, shipping_method ORDER BY created_at DESC) as rn
       FROM delivery_assignments
       WHERE warranty_claim_id IS NOT NULL
   )
   DELETE FROM delivery_assignments
   WHERE id IN (SELECT id FROM duplicates WHERE rn > 1);
   ```

2. **Add Unique Constraint:**
   ```sql
   CREATE UNIQUE INDEX idx_delivery_assignments_warranty_unique
   ON delivery_assignments(warranty_claim_id, shipping_method)
   WHERE warranty_claim_id IS NOT NULL 
     AND shipping_method IN ('warranty_pickup', 'warranty_return');
   ```

### Code Updates

**File:** `lib/services/warranty_workflow_service.dart`

1. **Improved Duplicate Check (Pickup):**
   ```dart
   // Check ALL statuses, not just active ones
   final existingAssignment = await _supabase
       .from('delivery_assignments')
       .select('id')
       .eq('warranty_claim_id', claimId)
       .eq('shipping_method', 'warranty_pickup')
       .maybeSingle(); // No status filter
   ```

2. **Error Handling on Insert:**
   ```dart
   try {
     await _supabase.from('delivery_assignments').insert({...});
   } catch (e) {
     // Catch unique constraint violations
     if (errorMsg.contains('duplicate') || errorMsg.contains('unique')) {
       _log('Assignment already exists (caught by database constraint)');
       return;
     }
     rethrow;
   }
   ```

---

## Expected Behavior After Fix

### ✅ Correct Scenarios:

1. **Regular Order Delivery:**
   - `order_id = X`, `warranty_claim_id = NULL`, `shipping_method = 'standard'`
   - ✅ Allowed (one per order)

2. **Warranty Pickup:**
   - `order_id = X`, `warranty_claim_id = Y`, `shipping_method = 'warranty_pickup'`
   - ✅ Allowed (one per warranty claim)

3. **Warranty Return:**
   - `order_id = X`, `warranty_claim_id = Y`, `shipping_method = 'warranty_return'`
   - ✅ Allowed (one per warranty claim)

4. **Same Order, Multiple Assignments:**
   - Regular delivery + Warranty pickup + Warranty return
   - ✅ Allowed (different `shipping_method` or `warranty_claim_id`)

### ❌ Prevented Scenarios:

1. **Duplicate Warranty Pickup:**
   - Trying to create second pickup for same claim
   - ❌ Blocked by unique constraint

2. **Duplicate Warranty Return:**
   - Trying to create second return for same claim
   - ❌ Blocked by unique constraint

3. **Race Condition:**
   - Two simultaneous requests try to create same assignment
   - ❌ Second one blocked by unique constraint

---

## Testing

### Test Cases:

1. **Test Duplicate Prevention:**
   ```sql
   -- Create first pickup assignment
   INSERT INTO delivery_assignments (order_id, warranty_claim_id, shipping_method, shipping_address, status)
   VALUES ('order-1', 'claim-1', 'warranty_pickup', '{}', 'assigned');
   
   -- Try to create duplicate (should fail)
   INSERT INTO delivery_assignments (order_id, warranty_claim_id, shipping_method, shipping_address, status)
   VALUES ('order-1', 'claim-1', 'warranty_pickup', '{}', 'assigned');
   -- Expected: ERROR: duplicate key value violates unique constraint
   ```

2. **Test Multiple Assignments Per Order:**
   ```sql
   -- Regular delivery
   INSERT INTO delivery_assignments (order_id, warranty_claim_id, shipping_method, shipping_address, status)
   VALUES ('order-1', NULL, 'standard', '{}', 'assigned');
   
   -- Warranty pickup (same order, different method)
   INSERT INTO delivery_assignments (order_id, warranty_claim_id, shipping_method, shipping_address, status)
   VALUES ('order-1', 'claim-1', 'warranty_pickup', '{}', 'assigned');
   
   -- Warranty return (same order, different method)
   INSERT INTO delivery_assignments (order_id, warranty_claim_id, shipping_method, shipping_address, status)
   VALUES ('order-1', 'claim-1', 'warranty_return', '{}', 'assigned');
   
   -- All should succeed ✅
   ```

---

## Files Modified

1. ✅ `fix_duplicate_delivery_assignments.sql` - Database migration
2. ✅ `lib/services/warranty_workflow_service.dart` - Improved duplicate checks and error handling

---

## Next Steps

1. **Run Database Migration:**
   ```sql
   -- Execute fix_duplicate_delivery_assignments.sql
   ```

2. **Verify Constraint:**
   ```sql
   SELECT indexname, indexdef 
   FROM pg_indexes 
   WHERE tablename = 'delivery_assignments' 
   AND indexname = 'idx_delivery_assignments_warranty_unique';
   ```

3. **Test Workflow:**
   - Approve warranty claim → Should create pickup assignment
   - Try to approve again → Should NOT create duplicate
   - Complete pickup → Should create return assignment
   - Try to create return again → Should NOT create duplicate

---

**Implementation Date:** Current  
**Status:** ✅ Complete



























