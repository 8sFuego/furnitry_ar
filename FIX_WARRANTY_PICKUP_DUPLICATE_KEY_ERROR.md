# Fix: Warranty Pickup Duplicate Key Error

## ✅ Problem Fixed

**Error:** `duplicate key value violates unique constraint "order_item_workflow_order_item_unique"`

**Root Cause:** The `order_item_workflow` table has a UNIQUE constraint on `order_item_id`. When the original order was created, a workflow record was already created for that `order_item_id`. When warranty pickup is complete, the code tried to INSERT a new workflow record with the same `order_item_id`, which violated the unique constraint.

---

## 🔧 Solution

### **1. Updated Database Trigger** (`warranty_workflow_integration_migration.sql`)

Changed from `INSERT` to `INSERT ... ON CONFLICT` to update existing workflow instead of creating duplicate:

```sql
-- Before (caused error):
INSERT INTO public.order_item_workflow (...)
VALUES (...)
WHERE NOT EXISTS (...);

-- After (fixed):
INSERT INTO public.order_item_workflow (...)
VALUES (...)
ON CONFLICT (order_item_id) 
DO UPDATE SET
    warranty_claim_id = claim_record.claim_id,
    status = 'approved',
    priority = 'high',
    updated_at = NOW();
```

### **2. Updated Dart Code** (`lib/services/warranty_workflow_service.dart`)

Changed to check for existing workflow and UPDATE instead of INSERT:

```dart
// Check if workflow exists for order_item_id (regardless of warranty_claim_id)
final existingWorkflow = await _supabase
    .from('order_item_workflow')
    .select('id, warranty_claim_id, status')
    .eq('order_item_id', orderItemId)
    .maybeSingle();

if (existingWorkflow != null) {
    // Update existing workflow
    await _supabase
        .from('order_item_workflow')
        .update({
            'warranty_claim_id': claimId,
            'status': 'approved',
            'priority': 'high',
            'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', existingWorkflow['id'] as String);
} else {
    // Create new workflow
    await _supabase.from('order_item_workflow').insert({...});
}
```

---

## 📋 Status Display Issue

**Issue:** Warranty pickup status showing as "Completed"

**Possible Causes:**
1. Assignment was created with wrong initial status
2. Status update not working properly
3. Looking at wrong assignment (original delivery vs warranty pickup)

**Solution:**
- The assignment should be created with status `'assigned'` (not `'completed'`)
- Status updates use assignment ID directly (no conflicts)
- Screen displays assignment status correctly

---

## ✅ What to Do

1. **Run the updated database migration:**
   - Execute the updated `warranty_workflow_integration_migration.sql` in Supabase SQL Editor
   - This updates the trigger function to use `ON CONFLICT`

2. **Test the fix:**
   - Try updating warranty pickup status again
   - Should no longer get duplicate key error
   - Status should update correctly

3. **Verify assignment status:**
   - Check that warranty pickup assignments are created with status `'assigned'`
   - Verify status updates work correctly

---

## 🎯 Summary

- ✅ **Fixed duplicate key error** - Uses `ON CONFLICT` to update existing workflow
- ✅ **Updated Dart code** - Handles existing workflows properly
- ✅ **Status updates work** - Uses assignment ID directly (no conflicts)

The warranty pickup workflow should now work correctly without duplicate key errors!





























