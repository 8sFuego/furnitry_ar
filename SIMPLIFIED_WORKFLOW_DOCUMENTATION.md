# Simplified Production & Quality Control Workflow

## Overview

This document describes the new **unified workflow table** structure that simplifies tracking orders through production and quality control processes.

## Problem Solved

**Before:** The system used multiple tables (`production_orders` and `quality_checks`) with complex status synchronization, making it difficult to track order progress.

**After:** A single unified table (`order_item_workflow`) tracks the entire lifecycle from admin approval to ready-to-ship, making status tracking simple and straightforward.

---

## New Table Structure

### `order_item_workflow` Table

This table replaces both `production_orders` and `quality_checks` tables.

#### Key Fields:

- **`id`** - Primary key
- **`order_id`** - Reference to orders table
- **`order_item_id`** - Reference to order_items table (UNIQUE constraint - one workflow per item)
- **`status`** - Unified status tracking the entire workflow
- **`assigned_to`** - Production team member assigned
- **`quality_controller_id`** - QC person assigned
- **`priority`** - Priority level (low, normal, high, urgent)
- **Production fields:** `production_started_at`, `production_completed_at`, `production_notes`
- **QC fields:** `qc_started_at`, `qc_completed_at`, `qc_notes`, `qc_defects`, `qc_images`

---

## Status Flow

The unified status field tracks the entire workflow lifecycle:

```
pending_approval → approved → in_production → quality_check → qc_approved → ready_to_ship
                                                      ↓
                                                 qc_failed (needs rework)
```

### Status Descriptions:

1. **`pending_approval`** - Waiting for admin to approve the order
2. **`approved`** - Admin approved, ready for production assignment
3. **`in_production`** - Production team is working on the item
4. **`quality_check`** - Production completed, needs quality control
5. **`qc_approved`** - Quality control passed, ready to ship
6. **`qc_failed`** - Quality control failed, needs rework
7. **`on_hold`** - Temporarily paused/hold
8. **`ready_to_ship`** - All done, ready for shipping
9. **`cancelled`** - Cancelled

---

## Workflow Examples

### Example 1: In-Stock Furniture (No Production Needed)

```
Customer orders → Admin approves → status: 'quality_check' → QC approves → status: 'qc_approved' → Ready to ship
```

### Example 2: Customized Furniture (Production Required)

```
Customer orders → Admin approves → status: 'approved' → Production starts → status: 'in_production' 
→ Production done → status: 'quality_check' → QC approves → status: 'qc_approved' → Ready to ship
```

### Example 3: QC Failure (Rework Needed)

```
Production done → status: 'quality_check' → QC fails → status: 'qc_failed' → Back to production 
→ status: 'in_production' → Production done → status: 'quality_check' → QC approves → status: 'qc_approved'
```

---

## How to Use

### 1. Admin Approves Order

When admin approves an order, the system automatically creates workflow records:

```dart
await adminOrderService.approveOrder(orderId);
// This calls syncOrderPipeline() which creates workflow records for all order items
```

### 2. Production Team Views Orders

Production team can view orders assigned to them:

```dart
final orders = await productionService.getProductionOrders(
  productionStatus: 'waiting_for_production', // or 'in_production'
);
```

### 3. Production Team Starts Production

```dart
await productionService.startProduction(orderId);
// Updates workflow status from 'approved' to 'in_production'
```

### 4. Production Team Marks Done

```dart
await productionService.markProductionDone(orderId);
// Updates workflow status from 'in_production' to 'quality_check'
```

### 5. Quality Controller Views Items

```dart
final items = await qualityControllerService.getQualityItems(
  status: 'quality_check', // or 'qc_failed'
);
```

### 6. Quality Controller Approves/Rejects

```dart
await qualityControllerService.updateQualityStatus(
  qualityCheckId: workflowId,
  status: 'approved', // or 'failed'
  notes: 'All checks passed',
);
// Updates workflow status to 'qc_approved' or 'qc_failed'
```

---

## Migration Steps

### Step 1: Run SQL Migration

1. Run `SIMPLIFIED_PRODUCTION_QC_WORKFLOW.sql` to create the new table
2. Run `MIGRATE_TO_UNIFIED_WORKFLOW.sql` to migrate existing data

### Step 2: Update Application Code

All service files have been updated:
- ✅ `order_workflow_service.dart` - Uses unified table
- ✅ `production_service.dart` - Uses unified table
- ✅ `quality_controller_service.dart` - Uses unified table
- ✅ `admin_order_service.dart` - Uses unified table

### Step 3: Test

1. Test admin order approval
2. Test production workflow
3. Test quality control workflow
4. Verify status transitions

### Step 4: Cleanup (Optional)

After verifying everything works, you can optionally drop the old tables:

```sql
DROP TABLE IF EXISTS public.quality_checks CASCADE;
DROP TABLE IF EXISTS public.production_orders CASCADE;
```

---

## Benefits

1. **Simplified Tracking** - One table instead of two
2. **Single Source of Truth** - One status field per order item
3. **Easier Queries** - No need to join multiple tables
4. **Clear Status Flow** - Linear progression through statuses
5. **Less Complexity** - No complex status synchronization logic
6. **Better Performance** - Fewer joins, faster queries

---

## Database Views

For easier querying, two views are available:

### `production_workflow_view`

Shows all workflow items relevant to production team:

```sql
SELECT * FROM production_workflow_view 
WHERE status IN ('approved', 'in_production', 'quality_check');
```

### `qc_workflow_view`

Shows all workflow items relevant to quality controllers:

```sql
SELECT * FROM qc_workflow_view 
WHERE status IN ('quality_check', 'qc_failed');
```

---

## RLS Policies

Row Level Security policies ensure:
- **Admins** can view and update all workflow records
- **Production Team** can view and update assigned workflow records
- **Quality Controllers** can view and update QC workflow records

---

## Troubleshooting

### Issue: Workflow records not created

**Solution:** Ensure `syncOrderPipeline()` is called when admin approves order.

### Issue: Status not updating

**Solution:** Check that `refreshOrderProductionStatus()` is called after status updates.

### Issue: Duplicate workflow records

**Solution:** The table has a UNIQUE constraint on `order_item_id`, preventing duplicates.

---

## Support

For questions or issues, refer to:
- `CODEBASE_FLOW_DOCUMENTATION.md` - General codebase documentation
- Service files in `lib/services/` - Implementation details

---

**Last Updated:** Based on simplified workflow implementation
**Maintained By:** Development Team


































