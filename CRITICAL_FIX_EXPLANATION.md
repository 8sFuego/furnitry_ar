# CRITICAL FIX: Orders with 'waiting_for_qc' Status Not Showing

## Problem
An order with status `'waiting_for_qc'` shows on the customer/mobile side but does NOT appear on:
- Production side (filtered for "Waiting for QC")  
- Quality Control side

## Root Causes Identified

### 1. **Missing Quality Checks Records** ⚠️ CRITICAL
- Quality controller queries from `quality_checks` table
- If `quality_checks` records don't exist, nothing shows
- When order status changes to `'waiting_for_qc'`, quality_checks might not be created

### 2. **Production Status Not Set Correctly** ⚠️ CRITICAL
- Production service query filters by BOTH `status = 'waiting_for_qc'` AND `production_status = 'quality_check'`
- If `production_status` is not `'quality_check'`, the order won't show
- When order status changes, `production_status` might not update automatically

### 3. **Query Too Restrictive**
- Production service requires BOTH conditions (status AND production_status)
- This is too restrictive - should only require status for 'waiting_for_qc'

### 4. **Production Orders Status Not Updated**
- `production_orders.status` should be `'quality_check'` when order is waiting for QC
- If not updated, it might cause inconsistencies

## Solution Applied

### ✅ SQL Fix: `CRITICAL_FIX_WAITING_FOR_QC_ORDERS.sql`

This SQL file:
1. **Fixes existing orders** - Creates missing `quality_checks` records for all orders with status `'waiting_for_qc'`
2. **Sets production_status** - Ensures `production_status = 'quality_check'` for all waiting orders
3. **Updates production_orders** - Sets `production_orders.status = 'quality_check'`
4. **Creates triggers** - Automatically creates quality_checks when order status changes to `'waiting_for_qc'`
5. **Ensures RLS policies** - Verifies policies allow viewing these orders

### ✅ Code Fix: `lib/services/production_service.dart`

**Changed:**
```dart
// OLD - Too restrictive
if (mappedProductionStatus != null) {
  query = query.eq('production_status', mappedProductionStatus);
}

// NEW - Don't require production_status for 'waiting_for_qc'
if (mappedProductionStatus != null && productionStatus != 'waiting_for_qc') {
  query = query.eq('production_status', mappedProductionStatus);
}
```

**Why:** When filtering for 'waiting_for_qc', we only need to check `status`, not `production_status`. The production_status might not be set correctly yet, but the order should still show.

## Files Changed

1. **`CRITICAL_FIX_WAITING_FOR_QC_ORDERS.sql`** - Run this SQL first!
2. **`lib/services/production_service.dart`** - Already updated

## How to Apply Fix

### Step 1: Run SQL Fix
1. Open Supabase SQL Editor
2. Copy and paste entire contents of `CRITICAL_FIX_WAITING_FOR_QC_ORDERS.sql`
3. Execute the SQL

### Step 2: Verify Fix
Run this verification query:
```sql
SELECT 
    o.id,
    o.order_number,
    o.status,
    o.production_status,
    (SELECT COUNT(*) FROM public.quality_checks WHERE order_id = o.id) as quality_checks_count,
    (SELECT COUNT(*) FROM public.production_orders WHERE order_id = o.id) as production_orders_count
FROM public.orders o
WHERE o.status = 'waiting_for_qc';
```

**Expected Result:**
- All orders should have `production_status = 'quality_check'`
- All orders should have `quality_checks_count > 0`
- Orders requiring production should have `production_orders_count > 0`

### Step 3: Test in Application
1. Open Production dashboard
2. Filter for "Waiting for QC"
3. The order should now appear ✅

4. Open Quality Control dashboard
5. Check "Items for Quality Check" (pending queue)
6. The order items should appear ✅

## What the Fix Does

### For Existing Orders:
- ✅ Creates missing `quality_checks` records
- ✅ Sets `production_status = 'quality_check'`
- ✅ Updates `production_orders.status = 'quality_check'`

### For Future Orders:
- ✅ Trigger automatically creates `quality_checks` when status changes to `'waiting_for_qc'`
- ✅ Trigger automatically sets `production_status = 'quality_check'`
- ✅ Trigger automatically updates `production_orders.status = 'quality_check'`

### For Queries:
- ✅ Production service no longer requires `production_status` filter for 'waiting_for_qc'
- ✅ Only requires `status = 'waiting_for_qc'` which is more reliable

## Technical Details

### Status Mapping for 'waiting_for_qc':

| Field | Value |
|-------|-------|
| `orders.status` | `'waiting_for_qc'` |
| `orders.production_status` | `'quality_check'` |
| `production_orders.status` | `'quality_check'` |
| `quality_checks.status` | `'pending'` (for each order item) |

### Required Records:
1. **quality_checks** - One record per order_item with status 'pending'
2. **production_orders** - One record per order_item with status 'quality_check' (if order requires production)
3. **orders.production_status** - Must be 'quality_check'

## Verification Checklist

After running the fix, verify:

- [ ] Order appears on Production side when filtered for "Waiting for QC"
- [ ] Order items appear on Quality Control side in pending queue
- [ ] All order items have `quality_checks` records
- [ ] `orders.production_status = 'quality_check'`
- [ ] `production_orders.status = 'quality_check'` (if order requires production)

## Notes

- The fix is **idempotent** - safe to run multiple times
- Existing orders are fixed immediately
- Future orders are automatically fixed by triggers
- RLS policies are verified and corrected if needed
- No data loss - only creates missing records and updates statuses

---

**Run `CRITICAL_FIX_WAITING_FOR_QC_ORDERS.sql` now to fix the issue!** 🚀



































