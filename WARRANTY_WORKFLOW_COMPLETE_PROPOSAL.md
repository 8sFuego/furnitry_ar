# Complete Warranty Workflow Status Proposal

## Executive Summary

This proposal outlines a comprehensive warranty claim workflow with proper status tracking, customer confirmation, and clear distinction between regular deliveries and warranty pickups/returns.

---

## Current State Analysis

### ✅ What's Working:
- `delivery_assignments.shipping_method` distinguishes: `'warranty_pickup'` vs `'warranty_return'` vs `'standard'`
- `warranty_claims.status` tracks: `'submitted'`, `'under_review'`, `'approved'`, `'in_progress'`, `'resolved'`
- `order_item_workflow.status` has `'ready_to_ship'` (packaging step)
- Original order status remains `'completed'` (not affected by warranty)

### ⚠️ What Needs Improvement:
1. **Driver UI**: Need clearer distinction for warranty pickups (currently just "picked_up")
2. **Customer Confirmation**: Missing step before resolving warranty claim
3. **Packaging Step**: Not explicitly tracked in warranty workflow
4. **Status Clarity**: Need better status names for warranty-specific actions

---

## Proposed Warranty Workflow with Statuses

### Complete Flow Diagram

```
CUSTOMER
  ↓
[1. Submit Warranty Claim]
  warranty_claims.status = 'submitted'
  ↓
ADMIN
  ↓
[2. Review & Approve Claim]
  warranty_claims.status = 'approved'
  warranty_claims.resolution_type = 'repair' | 'replacement'
  ↓
  [AUTO: Create Pickup Assignment]
  delivery_assignments.status = 'assigned'
  delivery_assignments.shipping_method = 'warranty_pickup'
  ↓
ADMIN
  ↓
[3. Assign Driver for Pickup]
  delivery_assignments.driver_id = driver_id
  delivery_assignments.status = 'assigned' (unchanged)
  ↓
DELIVERY DRIVER
  ↓
[4. Pick Up for Repair/Replacement]
  delivery_assignments.status = 'picked_up'
  delivery_assignments.shipping_method = 'warranty_pickup' (distinguishes from regular pickup)
  ↓
  [AUTO: Create Production Workflow]
  order_item_workflow.status = 'approved'
  production_orders.status = 'pending'
  warranty_claims.status = 'in_progress'
  ↓
PRODUCTION TEAM
  ↓
[5. Start Repair/Replacement]
  order_item_workflow.status = 'in_production'
  production_orders.status = 'in_progress'
  ↓
[6. Mark Repair Complete]
  order_item_workflow.status = 'quality_check'
  production_orders.status = 'completed'
  ↓
  [AUTO: Create Quality Check]
  quality_checks.status = 'pending'
  ↓
QUALITY CONTROLLER
  ↓
[7. QC Check Repair/Replacement]
  quality_checks.status = 'approved' | 'failed'
  order_item_workflow.status = 'qc_approved' | 'qc_failed'
  ↓
  [If QC Failed: Back to Production]
  order_item_workflow.status = 'in_production'
  ↓
  [If QC Approved: Ready for Packaging]
  order_item_workflow.status = 'ready_to_ship' (packaging step)
  ↓
  [AUTO: Create Return Delivery Assignment]
  delivery_assignments.status = 'assigned'
  delivery_assignments.shipping_method = 'warranty_return'
  ↓
ADMIN
  ↓
[8. Assign Driver for Return]
  delivery_assignments.driver_id = driver_id
  delivery_assignments.status = 'assigned' (unchanged)
  ↓
DELIVERY DRIVER
  ↓
[9. Deliver Repaired/Replaced Item]
  delivery_assignments.status = 'delivered'
  delivery_assignments.shipping_method = 'warranty_return'
  ↓
[10. Submit Proof of Delivery]
  delivery_assignments.proof_of_delivery = {photo, signature, notes}
  delivery_assignments.status = 'delivered' (unchanged)
  ↓
CUSTOMER
  ↓
[11. Confirm Warranty Return Delivery]
  warranty_claims.status = 'awaiting_customer_confirmation' (NEW STATUS)
  ↓
[12. Customer Confirms Delivery]
  warranty_claims.status = 'resolved'
  warranty_claims.resolved_at = NOW()
  ↓
[END: Warranty Claim Resolved]
```

---

## Proposed Status Changes

### 1. Warranty Claims Status (ADD NEW STATUS)

**Current Statuses:**
- `'submitted'`, `'under_review'`, `'approved'`, `'rejected'`, `'in_progress'`, `'resolved'`, `'closed'`

**Proposed Addition:**
- `'awaiting_customer_confirmation'` - After driver delivers return, before customer confirms

**Updated Status Flow:**
```
submitted → under_review → approved → in_progress → awaiting_customer_confirmation → resolved → closed
```

**Database Migration:**
```sql
ALTER TABLE public.warranty_claims 
DROP CONSTRAINT IF EXISTS warranty_claims_status_check;

ALTER TABLE public.warranty_claims 
ADD CONSTRAINT warranty_claims_status_check 
CHECK (status = ANY (ARRAY[
  'submitted'::text, 
  'under_review'::text, 
  'approved'::text, 
  'rejected'::text, 
  'in_progress'::text, 
  'awaiting_customer_confirmation'::text,  -- NEW
  'resolved'::text, 
  'closed'::text
]));
```

---

### 2. Delivery Assignments Status (NO CHANGES NEEDED)

**Current Statuses:** ✅ **SUFFICIENT**
- `'assigned'`, `'picked_up'`, `'in_transit'`, `'out_for_delivery'`, `'delivered'`, `'completed'`, `'failed'`, `'cancelled'`

**Distinction Method:** ✅ **ALREADY WORKING**
- Use `shipping_method` to distinguish:
  - `'warranty_pickup'` = Pickup for repair/replacement
  - `'warranty_return'` = Return delivery after repair
  - `'standard'` = Regular order delivery

**UI Enhancement (Not Code Change):**
- Display "Pickup for Repair" badge when `shipping_method = 'warranty_pickup'`
- Display "Warranty Return" badge when `shipping_method = 'warranty_return'`

---

### 3. Order Item Workflow Status (NO CHANGES NEEDED)

**Current Statuses:** ✅ **SUFFICIENT**
- `'pending_approval'`, `'approved'`, `'in_production'`, `'quality_check'`, `'qc_approved'`, `'qc_failed'`, `'ready_to_ship'`, `'on_hold'`, `'cancelled'`

**Packaging Step:** ✅ **ALREADY EXISTS**
- `'ready_to_ship'` = Ready for packaging (after QC approval)

---

## Implementation Plan

### Phase 1: Database Schema Updates

#### 1.1 Add New Warranty Claim Status
```sql
-- Add 'awaiting_customer_confirmation' status to warranty_claims
ALTER TABLE public.warranty_claims 
DROP CONSTRAINT IF EXISTS warranty_claims_status_check;

ALTER TABLE public.warranty_claims 
ADD CONSTRAINT warranty_claims_status_check 
CHECK (status = ANY (ARRAY[
  'submitted'::text, 
  'under_review'::text, 
  'approved'::text, 
  'rejected'::text, 
  'in_progress'::text, 
  'awaiting_customer_confirmation'::text,  -- NEW
  'resolved'::text, 
  'closed'::text
]));
```

#### 1.2 Add Customer Confirmation Tracking (Optional Enhancement)
```sql
-- Add field to track customer confirmation
ALTER TABLE public.warranty_claims 
ADD COLUMN IF NOT EXISTS customer_confirmed_at TIMESTAMP WITH TIME ZONE;

-- Add field to track return delivery assignment
ALTER TABLE public.warranty_claims 
ADD COLUMN IF NOT EXISTS return_delivery_assignment_id UUID REFERENCES public.delivery_assignments(id);
```

---

### Phase 2: Service Layer Updates

#### 2.1 Update WarrantyWorkflowService

**File:** `lib/services/warranty_workflow_service.dart`

**Changes:**
1. Update `handleReturnDelivery()` - Set status to `'awaiting_customer_confirmation'` instead of `'resolved'`
2. Add new method `confirmWarrantyReturn()` - For customer confirmation

```dart
/// Handle return delivery completion - sets status to awaiting customer confirmation
/// Called when driver marks warranty return delivery as 'delivered'
Future<void> handleReturnDelivery({
  required String assignmentId,
  String? claimId,
}) async {
  // ... existing code ...
  
  // Update warranty claim to awaiting customer confirmation (NOT resolved yet)
  await _supabase.from('warranty_claims').update({
    'status': 'awaiting_customer_confirmation',  // CHANGED from 'resolved'
    'return_delivery_assignment_id': assignmentId,  // Track return assignment
    'updated_at': DateTime.now().toIso8601String(),
  }).eq('id', warrantyClaimId)
    .neq('status', 'awaiting_customer_confirmation'); // Only update if not already set
}

/// Handle customer confirmation of warranty return
/// Called when customer confirms delivery of repaired/replaced item
Future<void> confirmWarrantyReturn({
  required String claimId,
}) async {
  try {
    _log('Customer confirming warranty return for claim $claimId');
    
    // Verify claim is awaiting confirmation
    final claim = await _supabase
        .from('warranty_claims')
        .select('status, customer_id')
        .eq('id', claimId)
        .maybeSingle();
    
    if (claim == null) {
      _log('Warranty claim not found: $claimId');
      return;
    }
    
    final currentStatus = claim['status'] as String?;
    if (currentStatus != 'awaiting_customer_confirmation') {
      _log('Claim $claimId is not awaiting customer confirmation (status: $currentStatus)');
      return;
    }
    
    // Update warranty claim as resolved
    await _supabase.from('warranty_claims').update({
      'status': 'resolved',
      'resolved_at': DateTime.now().toIso8601String(),
      'customer_confirmed_at': DateTime.now().toIso8601String(),  // Track confirmation
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', claimId);
    
    _log('Warranty claim $claimId resolved after customer confirmation');
  } catch (e) {
    _log('Error confirming warranty return: $e');
    rethrow;
  }
}
```

#### 2.2 Update DeliveryService

**File:** `lib/services/delivery_service.dart`

**Changes:**
- No changes needed - already handles warranty assignments correctly
- Already skips order status update for warranty assignments ✅

#### 2.3 Create WarrantyService Method for Customer

**File:** `lib/services/warranty_service.dart`

**Add Method:**
```dart
/// Confirm warranty return delivery (customer confirms receipt)
Future<void> confirmWarrantyReturn(String claimId) async {
  if (currentUserId == null) {
    throw Exception('User not authenticated');
  }

  try {
    // Verify claim belongs to customer and is awaiting confirmation
    final claim = await _supabase
        .from('warranty_claims')
        .select('id, customer_id, status')
        .eq('id', claimId)
        .eq('customer_id', currentUserId!)
        .maybeSingle();

    if (claim == null) {
      throw Exception('Warranty claim not found or access denied');
    }

    final currentStatus = claim['status'] as String?;
    if (currentStatus != 'awaiting_customer_confirmation') {
      throw Exception('Warranty claim must be awaiting customer confirmation');
    }

    // Update warranty claim as resolved
    await _supabase.from('warranty_claims').update({
      'status': 'resolved',
      'resolved_at': DateTime.now().toIso8601String(),
      'customer_confirmed_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', claimId)
      .eq('customer_id', currentUserId!);
  } catch (e) {
    rethrow;
  }
}
```

---

### Phase 3: UI Enhancements

#### 3.1 Driver Screens - Better Warranty Distinction

**File:** `lib/screens/delivery_driver/delivery_assignments_list_screen.dart`

**Enhancement:**
- Already shows "Warranty Pickup" / "Warranty Return" badges ✅
- Could enhance with clearer status labels:
  - For `shipping_method = 'warranty_pickup'`: Show "Pickup for Repair" instead of just "Picked Up"
  - For `shipping_method = 'warranty_return'`: Show "Return Delivery" instead of just "Delivered"

**Example Enhancement:**
```dart
String _getWarrantyStatusLabel(String status, String? shippingMethod) {
  if (shippingMethod == 'warranty_pickup') {
    switch (status) {
      case 'assigned': return 'Assigned for Pickup';
      case 'picked_up': return 'Picked Up for Repair';
      case 'in_transit': return 'In Transit to Facility';
      case 'out_for_delivery': return 'Out for Delivery';
      case 'delivered': return 'Delivered to Facility';
      default: return status;
    }
  } else if (shippingMethod == 'warranty_return') {
    switch (status) {
      case 'assigned': return 'Assigned for Return';
      case 'picked_up': return 'Picked Up from Facility';
      case 'in_transit': return 'In Transit to Customer';
      case 'out_for_delivery': return 'Out for Delivery';
      case 'delivered': return 'Delivered to Customer';
      default: return status;
    }
  }
  return status; // Regular delivery
}
```

#### 3.2 Customer Screen - Warranty Return Confirmation

**File:** `lib/screens/warranty_detail_screen.dart` (or create new screen)

**Add:**
- Button to confirm warranty return delivery
- Only show when `warranty_claims.status = 'awaiting_customer_confirmation'`
- Call `WarrantyService.confirmWarrantyReturn()`

---

### Phase 4: Database Triggers (Optional Automation)

#### 4.1 Auto-set Status to Awaiting Confirmation

**Update:** `resolve_warranty_claim()` trigger function

```sql
CREATE OR REPLACE FUNCTION public.resolve_warranty_claim()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- Only proceed if delivery is complete and this is a warranty return
    IF NEW.status = 'delivered' 
       AND NEW.warranty_claim_id IS NOT NULL
       AND (OLD.status IS NULL OR OLD.status != 'delivered')
       AND NEW.shipping_method = 'warranty_return'
    THEN
        -- Update warranty claim to awaiting customer confirmation (NOT resolved yet)
        UPDATE public.warranty_claims
        SET 
            status = 'awaiting_customer_confirmation',  -- CHANGED from 'resolved'
            return_delivery_assignment_id = NEW.id,
            updated_at = NOW()
        WHERE id = NEW.warranty_claim_id
        AND status != 'awaiting_customer_confirmation';  -- Only update if not already set
    END IF;
    
    RETURN NEW;
END;
$$;
```

---

## Status Summary by Role

### Customer View:
- **Warranty Claim Status:**
  - `'submitted'` → "Claim Submitted"
  - `'under_review'` → "Under Review"
  - `'approved'` → "Approved - Pickup Scheduled"
  - `'in_progress'` → "In Repair/Replacement"
  - `'awaiting_customer_confirmation'` → "Delivered - Please Confirm"
  - `'resolved'` → "Resolved"
  - `'rejected'` → "Rejected"
  - `'closed'` → "Closed"

### Admin View:
- **Same as customer** + can see all internal workflow details
- Can track: Pickup assignment, Production status, QC status, Return assignment

### Driver View:
- **Delivery Assignment Status:**
  - Regular: `'assigned'` → `'picked_up'` → `'delivered'`
  - Warranty Pickup: `'assigned'` → `'picked_up'` (badge: "Warranty Pickup")
  - Warranty Return: `'assigned'` → `'picked_up'` → `'delivered'` (badge: "Warranty Return")

### Production View:
- **Workflow Status:** Same as regular orders
- **Distinction:** Query warranty_claims to identify warranty repairs

### QC View:
- **Workflow Status:** Same as regular orders
- **Distinction:** Query warranty_claims to identify warranty QC

---

## Key Design Decisions

### ✅ **Decision 1: Don't Add Order Statuses for Warranty**
**Rationale:**
- Original order should remain `'completed'`
- Warranty is a separate workflow
- Track via `warranty_claims.status` + `delivery_assignments.status`

### ✅ **Decision 2: Use shipping_method for Distinction**
**Rationale:**
- Already working correctly
- No schema changes needed
- Clear separation: `'warranty_pickup'` vs `'warranty_return'` vs `'standard'`

### ✅ **Decision 3: Add Customer Confirmation Step**
**Rationale:**
- Ensures customer received repaired/replaced item
- Prevents premature claim resolution
- Matches regular order flow (customer confirms delivery)

### ✅ **Decision 4: Use Existing 'ready_to_ship' for Packaging**
**Rationale:**
- Already exists in workflow
- No schema changes needed
- Clear meaning: Ready for packaging after QC

---

## Implementation Checklist

### Database:
- [ ] Add `'awaiting_customer_confirmation'` to warranty_claims.status CHECK constraint
- [ ] Add `customer_confirmed_at` column (optional)
- [ ] Add `return_delivery_assignment_id` column (optional)
- [ ] Update `resolve_warranty_claim()` trigger function

### Services:
- [ ] Update `WarrantyWorkflowService.handleReturnDelivery()` - Set to `'awaiting_customer_confirmation'`
- [ ] Add `WarrantyWorkflowService.confirmWarrantyReturn()` method
- [ ] Add `WarrantyService.confirmWarrantyReturn()` method for customer

### UI:
- [ ] Enhance driver screens with clearer warranty status labels
- [ ] Add customer confirmation button in warranty detail screen
- [ ] Update warranty status displays to show `'awaiting_customer_confirmation'`

### Testing:
- [ ] Test complete warranty workflow end-to-end
- [ ] Verify customer confirmation step works
- [ ] Verify original order status remains unchanged

---

## Benefits

1. **Clear Status Tracking:** Each step has explicit status
2. **Customer Confirmation:** Ensures customer received item before resolving
3. **No Order Status Conflicts:** Original order stays `'completed'`
4. **Better UX:** Clear distinction between warranty and regular deliveries
5. **Complete Workflow:** Tracks from claim to resolution with all steps

---

## Migration Priority

**High Priority:**
1. Add `'awaiting_customer_confirmation'` status
2. Update `handleReturnDelivery()` to set new status
3. Add customer confirmation method

**Medium Priority:**
4. UI enhancements for driver screens
5. Customer confirmation UI

**Low Priority:**
6. Optional tracking fields (`customer_confirmed_at`, `return_delivery_assignment_id`)



























