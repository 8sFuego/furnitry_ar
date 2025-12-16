# Custom Design Status Update Analysis

## Issue Identified

The UI shows 7 statuses for custom designs, but the database only allows 4 statuses.

### Current Database Constraint
```sql
CHECK (status = ANY (ARRAY['pending'::text, 'approved'::text, 'rejected'::text, 'cancelled'::text]))
```

### UI Shows These Statuses
1. ✅ `pending` - Already in database
2. ❌ `reviewing` - **MISSING** (Admin is reviewing the design)
3. ✅ `approved` - Already in database
4. ✅ `rejected` - Already in database
5. ✅ `cancelled` - Already in database
6. ❌ `in_production` - **MISSING** (Order is in production)
7. ❌ `completed` - **MISSING** (Order is completed)

---

## Impact Analysis

### ✅ Services Already Using Missing Statuses

#### 1. AdminCustomDesignService.getCustomDesignStats()
**File:** `lib/services/admin_custom_design_service.dart` (lines 263, 267, 268)

```dart
final stats = {
  'total': designs.length,
  'pending': designs.where((d) => d['status'] == 'pending').length,
  'reviewing': designs.where((d) => d['status'] == 'reviewing').length,  // ❌ Will fail
  'approved': designs.where((d) => d['status'] == 'approved').length,
  'rejected': designs.where((d) => d['status'] == 'rejected').length,
  'cancelled': designs.where((d) => d['status'] == 'cancelled').length,
  'in_production': designs.where((d) => d['status'] == 'in_production').length,  // ❌ Will fail
  'completed': designs.where((d) => d['status'] == 'completed').length,  // ❌ Will fail
};
```

**Impact:** Statistics will show 0 for these statuses, but queries won't fail (just won't find any records).

---

#### 2. AdminCustomDesignService.updateDesignStatus()
**File:** `lib/services/admin_custom_design_service.dart` (line 77)

```dart
Future<void> updateDesignStatus(
  String designId,
  String status, {  // Can be any of the 7 statuses
  String? adminNotes,
  double? estimatedPrice,
}) async {
  await _supabase.from('custom_designs').update({
    'status': status,  // ❌ Will fail if status is 'reviewing', 'in_production', or 'completed'
    // ...
  });
}
```

**Impact:** ❌ **CRITICAL** - Admin cannot update status to 'reviewing', 'in_production', or 'completed'. Database will reject the update.

---

#### 3. AdminCustomDesignService.getAllCustomDesigns()
**File:** `lib/services/admin_custom_design_service.dart` (line 8)

```dart
Future<List<Map<String, dynamic>>> getAllCustomDesigns({
  String? status,  // Can filter by any status
  String? searchQuery,
}) async {
  if (status != null) {
    query = query.eq('status', status);  // ❌ Will fail if filtering by missing statuses
  }
}
```

**Impact:** ❌ **CRITICAL** - Cannot filter by 'reviewing', 'in_production', or 'completed'. Queries will return empty results.

---

### ✅ UI Screens Already Using Missing Statuses

#### 1. CustomDesignsManagementScreen
**File:** `lib/screens/admin/custom_designs_management_screen.dart` (lines 111-117)

```dart
DropdownMenuItem(value: 'pending', child: Text('Pending')),
DropdownMenuItem(value: 'reviewing', child: Text('Reviewing')),  // ❌ Cannot be saved
DropdownMenuItem(value: 'approved', child: Text('Approved')),
DropdownMenuItem(value: 'rejected', child: Text('Rejected')),
DropdownMenuItem(value: 'cancelled', child: Text('Cancelled')),
DropdownMenuItem(value: 'in_production', child: Text('In Production')),  // ❌ Cannot be saved
DropdownMenuItem(value: 'completed', child: Text('Completed')),  // ❌ Cannot be saved
```

**Impact:** ❌ **CRITICAL** - Admin can select these statuses but cannot save them. Will cause errors.

---

#### 2. CustomDesignDetailScreen
**File:** `lib/screens/admin/custom_design_detail_screen.dart` (lines 989-996)

```dart
DropdownMenuItem(value: 'pending', child: Text('Pending')),
DropdownMenuItem(value: 'reviewing', child: Text('Reviewing')),  // ❌ Cannot be saved
DropdownMenuItem(value: 'approved', child: Text('Approved')),
DropdownMenuItem(value: 'rejected', child: Text('Rejected')),
DropdownMenuItem(value: 'cancelled', child: Text('Cancelled')),
DropdownMenuItem(value: 'in_production', child: Text('In Production')),  // ❌ Cannot be saved
DropdownMenuItem(value: 'completed', child: Text('Completed')),  // ❌ Cannot be saved
```

**Impact:** ❌ **CRITICAL** - Admin can select these statuses but cannot save them. Will cause errors.

---

## Users Affected

### 1. Admin Users
**Impact:** ❌ **HIGH**
- Cannot set status to 'reviewing' when reviewing designs
- Cannot set status to 'in_production' when order goes into production
- Cannot set status to 'completed' when order is completed
- Status updates will fail with database constraint violation

**Workaround:** Currently, admins must use only 'pending', 'approved', 'rejected', 'cancelled'

---

### 2. Customer Users
**Impact:** ⚠️ **MEDIUM**
- Cannot see accurate status progression
- Status will remain at 'approved' even when order is in production or completed
- Less visibility into order progress

---

### 3. System/Statistics
**Impact:** ⚠️ **LOW**
- Statistics for 'reviewing', 'in_production', 'completed' will always show 0
- No data can be stored with these statuses

---

## Solution

### Migration Required
Update the `custom_designs.status` CHECK constraint to include:
- `'reviewing'`
- `'in_production'`
- `'completed'`

### Migration File
Created: `add_custom_design_statuses_migration.sql`

### Status Flow After Migration

```
Customer submits design
  ↓
'pending' (initial status)
  ↓
Admin starts reviewing
  ↓
'reviewing' (NEW - admin is reviewing)
  ↓
Admin approves with price
  ↓
'approved' (design approved, waiting for customer payment)
  ↓
Customer accepts price & creates order
  ↓
'in_production' (NEW - order is in production)
  ↓
Order completed & delivered
  ↓
'completed' (NEW - final status)
```

Alternative paths:
- `'rejected'` - Can happen from 'pending' or 'reviewing'
- `'cancelled'` - Can happen at any stage

---

## Testing Checklist

After running the migration:

1. ✅ Test setting status to 'reviewing'
   ```sql
   UPDATE custom_designs SET status = 'reviewing' WHERE id = '...';
   ```

2. ✅ Test setting status to 'in_production'
   ```sql
   UPDATE custom_designs SET status = 'in_production' WHERE id = '...';
   ```

3. ✅ Test setting status to 'completed'
   ```sql
   UPDATE custom_designs SET status = 'completed' WHERE id = '...';
   ```

4. ✅ Test that invalid status is rejected
   ```sql
   UPDATE custom_designs SET status = 'invalid' WHERE id = '...';
   -- Should fail
   ```

5. ✅ Test admin UI status dropdown
   - Select 'reviewing' → Save → Should work
   - Select 'in_production' → Save → Should work
   - Select 'completed' → Save → Should work

6. ✅ Test statistics service
   - Check that stats count includes new statuses

7. ✅ Test filtering by new statuses
   - Filter by 'reviewing' → Should return designs
   - Filter by 'in_production' → Should return designs
   - Filter by 'completed' → Should return designs

---

## No Breaking Changes

✅ **Safe to Deploy**
- Existing statuses remain valid
- All existing data remains valid
- Code already expects these statuses
- Only adds new valid statuses, doesn't remove any

---

## Summary

**Issue:** Database constraint is missing 3 statuses that the UI and code already use.

**Impact:** Admin cannot update custom design status to 'reviewing', 'in_production', or 'completed'.

**Solution:** Run migration `add_custom_design_statuses_migration.sql` to add missing statuses.

**Risk:** ✅ **LOW** - Only adds new valid statuses, no breaking changes.































