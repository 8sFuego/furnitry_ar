# Quality Items List "Unknown" Status Fix

## Problem

After updating a quality status to "approved" on the `quality-controller/update-status` screen, the `quality-controller/items` screen shows **"Unknown"** for both:
- Order status (top right of order card)
- Item status (right side of item card)

Even though the bottom shows "Awaiting QC Approval" correctly.

## Root Cause

**Status Mapping Mismatch:**

1. **Database** stores workflow statuses:
   - `'qc_approved'` - When item is approved
   - `'quality_check'` - When item needs QC
   - `'qc_failed'` - When QC fails

2. **UI Display Functions** only handled old status values:
   - `'approved'`, `'pending'`, `'in_progress'`, `'failed'`
   - Did NOT handle `'qc_approved'`, `'quality_check'`, `'qc_failed'`

3. **What Happened:**
   - Item status updated to `'qc_approved'` in database ✅
   - Screen loads item with status `'qc_approved'` ✅
   - `_getStatusLabel('qc_approved')` called → No match in switch statement → Returns `'Unknown'` ❌
   - `_getStatusColor('qc_approved')` called → No match → Returns grey color ❌

## Solution

Updated status mapping functions to handle **both old and new workflow statuses**:

### 1. **Updated `_getStatusLabel()` Method**

**Before:**
```dart
String _getStatusLabel(String? status) {
  switch (status) {
    case 'pending': return 'Pending';
    case 'in_progress': return 'In Progress';
    case 'approved': return 'Approved';
    case 'failed': return 'Failed';
    default: return 'Unknown'; // ❌ Returns Unknown for 'qc_approved'
  }
}
```

**After:**
```dart
String _getStatusLabel(String? status) {
  if (status == null) return 'Unknown';
  final normalizedStatus = status.toLowerCase();
  
  switch (normalizedStatus) {
    // Old status values (backward compatibility)
    case 'pending': return 'Pending';
    case 'in_progress': return 'In Progress';
    case 'approved': return 'Approved';
    case 'failed': return 'Failed';
    
    // New workflow statuses ✅
    case 'quality_check': return 'Awaiting QC Approval';
    case 'qc_approved': return 'QC Approved';
    case 'qc_failed': return 'QC Failed';
    case 'ready_to_ship': return 'Ready to Ship';
    
    // Order statuses ✅
    case 'pending_admin_approval': return 'Pending Approval';
    case 'waiting_for_production': return 'Waiting for Production';
    case 'in_production': return 'In Production';
    case 'ready_for_delivery': return 'Ready for Delivery';
    case 'out_for_delivery': return 'Out for Delivery';
    case 'delivered': return 'Delivered';
    case 'completed': return 'Completed';
    
    default: return 'Unknown';
  }
}
```

### 2. **Updated `_getStatusColor()` Method**

Added color mapping for workflow statuses:
- `'quality_check'` → Blue (same as in_progress)
- `'qc_approved'` → Green (same as approved)
- `'qc_failed'` → Red (same as failed)
- `'ready_to_ship'` → Teal
- Order statuses → Appropriate colors

### 3. **Updated Approval Count Logic**

**Before:**
```dart
final approvedCount = group.items.where((item) {
  final status = (item['status'] as String?)?.toLowerCase();
  return status == 'approved' || status == 'passed'; // ❌ Misses 'qc_approved'
}).length;
```

**After:**
```dart
final approvedCount = group.items.where((item) {
  final status = (item['status'] as String?)?.toLowerCase();
  return status == 'approved' || 
         status == 'passed' || 
         status == 'qc_approved' || // ✅ Added
         status == 'ready_to_ship'; // ✅ Added
}).length;
```

### 4. **Updated `_canMarkReady()` Logic**

**Before:**
```dart
return items.every((item) {
  final status = (item['status'] as String?)?.toLowerCase();
  return status == 'approved' || status == 'passed'; // ❌ Misses 'qc_approved'
});
```

**After:**
```dart
return items.every((item) {
  final status = (item['status'] as String?)?.toLowerCase();
  return status == 'approved' || 
         status == 'passed' || 
         status == 'qc_approved' || // ✅ Added
         status == 'ready_to_ship'; // ✅ Added
});
```

## Files Changed

- `lib/screens/quality_controller/quality_items_list_screen.dart`
  - Updated `_getStatusLabel()` to handle workflow statuses
  - Updated `_getStatusColor()` to handle workflow statuses
  - Updated approval count logic
  - Updated `_canMarkReady()` logic
  - Fixed duplicate `'cancelled'` case in switch statement

## Status Mapping Reference

| Database Status | Display Label | Color |
|----------------|---------------|-------|
| `quality_check` | "Awaiting QC Approval" | Blue |
| `qc_approved` | "QC Approved" | Green |
| `qc_failed` | "QC Failed" | Red |
| `ready_to_ship` | "Ready to Ship" | Teal |
| `pending_admin_approval` | "Pending Approval" | Orange |
| `waiting_for_production` | "Waiting for Production" | Light Blue |
| `in_production` | "In Production" | Blue |
| `ready_for_delivery` | "Ready for Delivery" | Teal |
| `out_for_delivery` | "Out for Delivery" | Purple |
| `delivered` | "Delivered" | Green |
| `completed` | "Completed" | Dark Green |

## Testing

1. ✅ Update item status to "approved" → Should show "QC Approved" (green)
2. ✅ View items list → Order status should show correctly (not "Unknown")
3. ✅ View items list → Item status should show correctly (not "Unknown")
4. ✅ Approved items should be counted correctly
5. ✅ "Mark as Packaged" button should work when all items are `qc_approved`

## Related Issues

- **Previous Fix:** `QUALITY_STATUS_DROPDOWN_FIX.md` - Fixed dropdown error when selecting items
- **Root Cause:** Migration from old `quality_checks` table to new `order_item_workflow` table introduced new status values that weren't handled in UI

---

**Status:** ✅ Fixed
**Date:** Based on current codebase analysis


































