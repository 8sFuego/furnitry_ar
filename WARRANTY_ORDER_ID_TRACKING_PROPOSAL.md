# Warranty Tracking Using order_id Only - Implementation Proposal

## Problem Statement

**Current Issue:**
- `order_item_workflow` has UNIQUE constraint on `order_item_id`
- When warranty pickup completes, we try to INSERT/UPDATE workflow with `warranty_claim_id`
- This causes duplicate key errors because workflow already exists for that `order_item_id`

**Root Cause:**
- Original order created workflow record for `order_item_id`
- Warranty repair tries to reuse same `order_item_id` with `warranty_claim_id`
- UNIQUE constraint prevents this

## Proposed Solution: Use order_id + Query Pattern

Instead of storing `warranty_claim_id` in workflow/production/QC tables, we:
1. **Keep `warranty_claim_id` in `delivery_assignments`** (already working, no conflicts)
2. **Remove `warranty_claim_id` from `order_item_workflow`** (causes duplicate key issues)
3. **Remove `warranty_claim_id` from `production_orders`** (query when needed)
4. **Remove `warranty_claim_id` from `quality_checks`** (query when needed)

**For workflow/production/QC:**
- Query `warranty_claims` by `order_id` + `order_item_id` + `status IN ('approved', 'in_progress')`
- Use this to determine if work is warranty-related
- No need to store foreign key, just query when needed

## Implementation Strategy

### 1. Database Schema Changes

```sql
-- Remove warranty_claim_id from order_item_workflow
ALTER TABLE order_item_workflow 
DROP COLUMN IF EXISTS warranty_claim_id;

-- Remove warranty_claim_id from production_orders
ALTER TABLE production_orders 
DROP COLUMN IF EXISTS warranty_claim_id;

-- Remove warranty_claim_id from quality_checks
ALTER TABLE quality_checks 
DROP COLUMN IF EXISTS warranty_claim_id;

-- KEEP warranty_claim_id in delivery_assignments (already working)
-- No change needed
```

### 2. Helper Function: Check if Work is Warranty-Related

```dart
// In WarrantyWorkflowService
Future<Map<String, dynamic>?> getActiveWarrantyClaim({
  required String orderId,
  required String orderItemId,
}) async {
  try {
    final claim = await _supabase
        .from('warranty_claims')
        .select('id, status, resolution_type')
        .eq('order_id', orderId)
        .eq('order_item_id', orderItemId)
        .inFilter('status', ['approved', 'in_progress'])
        .order('created_at', descending: true)
        .limit(1)
        .maybeSingle();
    
    return claim;
  } catch (e) {
    _log('Error getting active warranty claim: $e');
    return null;
  }
}
```

### 3. Updated Workflow Logic

**When warranty pickup completes:**
```dart
// Instead of storing warranty_claim_id in workflow
// Just update the existing workflow status
await _supabase
    .from('order_item_workflow')
    .update({
      'status': 'approved', // Ready for production
      'priority': 'high', // Warranty repairs are high priority
      'updated_at': DateTime.now().toIso8601String(),
    })
    .eq('order_item_id', orderItemId);

// Create production_order (no warranty_claim_id needed)
await _supabase.from('production_orders').insert({
  'order_id': orderId,
  'order_item_id': orderItemId,
  'status': 'pending',
  'priority': 'high',
  // No warranty_claim_id
});
```

**When checking if work is warranty:**
```dart
// In ProductionService, QualityControllerService, etc.
final warrantyClaim = await _warrantyWorkflow.getActiveWarrantyClaim(
  orderId: orderId,
  orderItemId: orderItemId,
);

if (warrantyClaim != null) {
  // This is warranty work
  final claimId = warrantyClaim['id'] as String;
  // Handle warranty-specific logic
}
```

### 4. Delivery Assignments (Keep Current Approach)

**Keep `warranty_claim_id` in `delivery_assignments`:**
- Already working correctly
- No duplicate key issues
- Easy to filter warranty assignments
- `shipping_method` distinguishes 'warranty_pickup' vs 'warranty_return'

### 5. Status Tracking

**Use `warranty_claims.status` as source of truth:**
- `'submitted'` → Customer filed claim
- `'approved'` → Admin approved, pickup scheduled
- `'in_progress'` → Pickup complete, in repair
- `'resolved'` → Return delivered, claim complete

**Query pattern:**
```dart
// Get warranty claim for order_item
final claim = await _supabase
    .from('warranty_claims')
    .select('*')
    .eq('order_id', orderId)
    .eq('order_item_id', orderItemId)
    .inFilter('status', ['approved', 'in_progress'])
    .maybeSingle();
```

## Benefits

1. **No Duplicate Key Errors:** Don't need to update existing workflows
2. **Simpler Schema:** Fewer foreign keys to maintain
3. **Flexible:** Can query warranty context when needed
4. **No Conflicts:** Original order status remains unchanged
5. **Clear Separation:** Warranty work identified by querying warranty_claims

## Migration Steps

1. **Update Database Schema:**
   - Remove `warranty_claim_id` from `order_item_workflow`, `production_orders`, `quality_checks`
   - Keep `warranty_claim_id` in `delivery_assignments`

2. **Update WarrantyWorkflowService:**
   - Add `getActiveWarrantyClaim()` helper method
   - Update `handleWarrantyPickup()` to not store `warranty_claim_id`
   - Update `handleRepairComplete()` to query warranty claim
   - Update `handleQCApproval()` to query warranty claim

3. **Update ProductionService:**
   - Query warranty claim instead of checking `warranty_claim_id`
   - Use `getActiveWarrantyClaim()` helper

4. **Update QualityControllerService:**
   - Query warranty claim instead of checking `warranty_claim_id`
   - Use `getActiveWarrantyClaim()` helper

5. **Update Database Triggers:**
   - Remove `warranty_claim_id` references from trigger functions
   - Use `order_id` + `order_item_id` to query warranty claims

## Code Changes Summary

### Files to Modify:
1. `lib/services/warranty_workflow_service.dart` - Add helper, update methods
2. `lib/services/production_service.dart` - Query warranty instead of checking FK
3. `lib/services/quality_controller_service.dart` - Query warranty instead of checking FK
4. Database migration SQL - Remove foreign keys

### Files to Keep As-Is:
1. `lib/services/delivery_service.dart` - Already using `warranty_claim_id` correctly
2. `lib/services/admin_warranty_service.dart` - No changes needed

## Query Performance

**Concern:** More queries to warranty_claims table
**Solution:** 
- Add index on `(order_id, order_item_id, status)`
- Cache warranty claim lookup results
- Use single query with proper filters

```sql
CREATE INDEX IF NOT EXISTS idx_warranty_claims_order_item_status 
ON warranty_claims(order_id, order_item_id, status);
```



























