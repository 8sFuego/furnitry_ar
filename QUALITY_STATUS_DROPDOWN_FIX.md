# Quality Status Dropdown Fix

## Problem

When clicking an order in the quality status update dropdown, Flutter throws an error:

```
Assertion failed: There should be exactly one item with [DropdownButton]'s value: quality_check.
Either zero or 2 or more [DropdownMenuItem]s were detected with the same value
```

## Root Cause

**Status Mismatch Between Database and UI:**

1. **Database (order_item_workflow table)** uses new workflow statuses:
   - `'quality_check'` - Item needs QC
   - `'qc_approved'` - QC passed
   - `'qc_failed'` - QC failed

2. **UI Dropdown** uses old status values:
   - `'pending'`
   - `'in_progress'`
   - `'approved'`
   - `'failed'`

3. **What Happened:**
   - When an item is selected, the code sets `_selectedStatus = match['status']`
   - Item's status from database is `'quality_check'` (workflow status)
   - Dropdown tries to set `value='quality_check'`
   - But dropdown items only have `'pending'`, `'in_progress'`, `'approved'`, `'failed'`
   - Flutter dropdown requires exact match → **ERROR**

## Solution

Added status mapping functions to convert between workflow statuses and old statuses:

### 1. **Map Workflow Status → Old Status (for dropdown display)**

```dart
String? _mapWorkflowStatusToOldStatus(String workflowStatus) {
  switch (workflowStatus) {
    case 'quality_check':
      return 'in_progress'; // Items in QC shown as 'in_progress'
    case 'qc_failed':
      return 'failed';
    case 'qc_approved':
      return 'approved';
    case 'pending_approval':
    case 'approved':
      return 'pending';
    default:
      return 'pending';
  }
}
```

### 2. **Use Mapping When Selecting Item**

```dart
// OLD CODE (BROKEN)
_selectedStatus = match['status'] as String?; // Direct assignment = 'quality_check'

// NEW CODE (FIXED)
final workflowStatus = match['status'] as String? ?? '';
_selectedStatus = _mapWorkflowStatusToOldStatus(workflowStatus); // Maps to 'in_progress'
```

### 3. **Pass Old Status to Service (service maps internally)**

```dart
// Service expects old format and maps it internally
await _qualityService.updateQualityStatus(
  qualityCheckId: _selectedItemId!,
  status: _selectedStatus!, // 'approved', 'failed', 'in_progress', 'pending'
  notes: notes,
);
```

The service already has mapping logic (lines 99-114 in `quality_controller_service.dart`) that converts old statuses back to workflow statuses.

## Files Changed

- `lib/screens/quality_controller/quality_status_update_screen.dart`
  - Added `_mapWorkflowStatusToOldStatus()` method
  - Updated item selection logic to map status
  - Updated `_loadItems()` to map status when restoring selection

## Status Mapping Reference

| Workflow Status (Database) | Old Status (UI Dropdown) | Description |
|---------------------------|-------------------------|-------------|
| `quality_check` | `in_progress` | Item needs QC |
| `qc_approved` | `approved` | QC passed |
| `qc_failed` | `failed` | QC failed |
| `pending_approval` | `pending` | Waiting approval |
| `approved` | `pending` | Approved, waiting |

## Testing

1. ✅ Select an item with status `'quality_check'` → Dropdown shows `'in_progress'`
2. ✅ Select an item with status `'qc_failed'` → Dropdown shows `'failed'`
3. ✅ Select an item with status `'qc_approved'` → Dropdown shows `'approved'`
4. ✅ Update status to `'approved'` → Service maps to `'qc_approved'` in database
5. ✅ Update status to `'failed'` → Service maps to `'qc_failed'` in database

## Related Code

- **Service:** `lib/services/quality_controller_service.dart`
  - `getQualityItems()` - Returns items with workflow statuses
  - `updateQualityStatus()` - Accepts old statuses, maps to workflow statuses

- **Screen:** `lib/screens/quality_controller/quality_status_update_screen.dart`
  - Dropdown uses old status values
  - Now maps workflow statuses to old statuses for display

---

**Status:** ✅ Fixed
**Date:** Based on current codebase analysis


































