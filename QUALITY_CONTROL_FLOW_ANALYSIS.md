# Quality Control Flow Analysis - Complete Implementation Review

## Executive Summary

This document provides a comprehensive analysis of how the Quality Control (QC) system handles orders approved from production, including:
- **Regular Orders** (in-stock items)
- **Customized Orders** (custom design orders)
- **Warranty Claim Repairs** (completed orders with warranty claims)

---

## 📋 Table of Contents

1. [Quality Control Database Schema](#1-quality-control-database-schema)
2. [How Items Reach Quality Control](#2-how-items-reach-quality-control)
3. [Quality Control Query Flow](#3-quality-control-query-flow)
4. [Quality Control Status Updates](#4-quality-control-status-updates)
5. [Order Type Handling](#5-order-type-handling)
6. [Warranty Claim Handling](#6-warranty-claim-handling)
7. [Issues & Optimization Opportunities](#7-issues--optimization-opportunities)

---

## 1. Quality Control Database Schema

### 1.1 Primary Table: `quality_checks`

**Purpose:** Tracks quality check records for each order item that needs QC inspection.

**Key Fields:**
```sql
CREATE TABLE quality_checks (
  id UUID PRIMARY KEY,
  order_id UUID REFERENCES orders(id),
  order_item_id UUID REFERENCES order_items(id),
  quality_controller_id UUID REFERENCES users(id),
  warranty_claim_id UUID REFERENCES warranty_claims(id),  -- ⚠️ For warranty repairs
  status TEXT CHECK (status IN ('pending', 'in_progress', 'approved', 'passed', 'failed')),
  check_date TIMESTAMP,
  notes TEXT,
  defects JSONB,
  images TEXT[],
  created_at TIMESTAMP,
  updated_at TIMESTAMP
)
```

**Key Relationships:**
- `order_id` → Links to `orders` table
- `order_item_id` → Links to `order_items` table (one QC record per order item)
- `warranty_claim_id` → **Links to warranty claims (if this is a warranty repair)**
- `quality_controller_id` → Links to QC user who performed the check

---

## 2. How Items Reach Quality Control

### 2.1 Regular Orders (In-Stock Items)

**Flow:**
```
Admin Approves Order
  ↓
OrderWorkflowService.syncOrderPipeline()
  ↓
Checks stock availability
  ↓
If in stock: order_item_workflow.status = 'quality_check'
  ↓
ProductionService.markProductionDone() (if production was needed)
  OR
Directly creates quality_checks record
  ↓
Quality Control receives item
```

**Database Operations:**
```dart
// In OrderWorkflowService.syncOrderPipeline()
if (shouldSkipProduction) {
  // Has stock and no customization/production needed - go straight to QC
  nextStatus = 'quality_check';
  priority = 'normal';
  productionNotes = 'Ready stock detected. Routed directly to quality control.';
}

// Creates order_item_workflow with status = 'quality_check'
await _supabase.from('order_item_workflow').insert({
  'order_id': orderId,
  'order_item_id': itemId,
  'status': 'quality_check',
  'priority': 'normal',
});
```

**Quality Check Creation:**
- Quality checks are created **automatically** when:
  1. Production marks production as done (`ProductionService.markProductionDone()`)
  2. Database trigger fires when `production_orders.status` changes to `'quality_check'`

---

### 2.2 Customized Orders (Custom Design Orders)

**Flow:**
```
Customer Submits Custom Design
  ↓
Admin Approves Design
  ↓
Customer Creates Order (order_type = 'custom_design')
  ↓
Admin Approves Order
  ↓
OrderWorkflowService.syncOrderPipeline()
  ↓
Detects isCustomDesign = true (furniture_id is NULL)
  ↓
order_item_workflow.status = 'approved' (requires production)
  ↓
Production Team Works on Item
  ↓
ProductionService.markProductionDone()
  ↓
Creates quality_checks record
  ↓
Quality Control receives item
```

**Database Operations:**
```dart
// In OrderWorkflowService.syncOrderPipeline()
if (isCustomDesign) {
  // Custom design - always requires production
  nextStatus = 'approved';
  priority = 'high';
  productionNotes = 'Custom design order. Requires production.';
}

// Production marks done
await ProductionService.markProductionDone(orderId);
// This creates quality_checks records
```

**Key Difference:**
- Custom design orders **always go through production** (never skip to QC)
- `furniture_id` is `NULL` in `order_items` table (identifies custom design)

---

### 2.3 Warranty Claim Repairs

**Flow:**
```
Customer Files Warranty Claim
  ↓
Admin Approves Claim (resolution_type = 'repair')
  ↓
WarrantyWorkflowService.handleClaimApproval()
  ↓
Creates pickup delivery_assignment (shipping_method = 'warranty_pickup')
  ↓
Driver Picks Up Item
  ↓
WarrantyWorkflowService.handleWarrantyPickup()
  ↓
Creates/Updates order_item_workflow with warranty_claim_id
  ↓
Production Team Repairs Item
  ↓
ProductionService.markProductionDone()
  ↓
Creates quality_checks record (with warranty_claim_id)
  ↓
Quality Control receives item
```

**Database Operations:**
```dart
// In WarrantyWorkflowService.handleWarrantyPickup()
await _supabase.from('order_item_workflow').insert({
  'order_id': orderId,
  'order_item_id': orderItemId,
  'status': 'approved',  // Ready for production
  'warranty_claim_id': warrantyClaimId,  // ⚠️ KEY FIELD
});

// Production marks done
await ProductionService.markProductionDone(orderId);
// This creates quality_checks record
// Database trigger should link warranty_claim_id if available
```

**Key Difference:**
- Warranty repairs have `warranty_claim_id` in `order_item_workflow` table
- Quality checks should also have `warranty_claim_id` (if properly linked)

---

## 3. Quality Control Query Flow

### 3.1 Current Implementation

**File:** `lib/services/quality_controller_service.dart`  
**Method:** `getQualityItems()`

**Current Query:**
```dart
var query = _supabase.from('quality_checks').select('''
  *,
  order_items (
    *,
    furniture (*)
  ),
  orders (
    id,
    order_number,
    status,
    users!orders_customer_id_fkey (
      full_name,
      email
    )
  )
''');
```

**Status Filtering:**
```dart
// Default: Shows pending, in_progress, failed
final List<String> statusFilters = status != null && status.isNotEmpty
    ? [status]
    : (allowedStatuses ?? ['pending', 'in_progress', 'failed']);

// Apply filter
if (statusFilters.isNotEmpty) {
  query = query.inFilter('status', statusFilters);
}
```

**Deduplication Logic:**
```dart
// Deduplicates quality checks by order_item_id
// Priority: pending/in_progress/failed > approved/passed
final Map<String, Map<String, dynamic>> uniqueChecks = {};

for (final record in recordsList) {
  final orderItemId = record['order_item_id'] as String?;
  if (orderItemId == null) continue;
  
  // Keep non-approved items over approved items
  if (!uniqueChecks.containsKey(orderItemId)) {
    uniqueChecks[orderItemId] = record;
  } else {
    // Priority logic: non-approved > approved
    // ...
  }
}
```

---

### 3.2 What Quality Control Sees

**Regular Orders:**
- ✅ Order items with `quality_checks.status` = `'pending'`, `'in_progress'`, or `'failed'`
- ✅ Order information (order_number, customer name, email)
- ✅ Order item information (furniture_name, quantity)
- ✅ Furniture details (if available)

**Customized Orders:**
- ✅ Same as regular orders
- ⚠️ `furniture` join may return `NULL` (because `furniture_id` is NULL)
- ✅ Order item still has `furniture_name` (snapshot from order creation)

**Warranty Claim Repairs:**
- ✅ Same as regular orders
- ⚠️ **Currently NOT distinguished** - QC doesn't know it's a warranty repair
- ⚠️ `warranty_claim_id` field exists but may not be populated in `quality_checks` table

---

## 4. Quality Control Status Updates

### 4.1 Approve Quality Check

**File:** `lib/services/quality_controller_service.dart`  
**Method:** `updateQualityStatus()`

**Database Operations:**
```dart
// 1. Update quality_checks record
await _supabase.from('quality_checks').update({
  'status': 'approved',
  'notes': notes,
  'check_date': DateTime.now().toIso8601String(),
  'quality_controller_id': controllerId,
  'updated_at': DateTime.now().toIso8601String(),
}).eq('id', qualityCheckId);

// 2. Update production_orders status
await _supabase.from('production_orders').update({
  'status': 'completed',
  'actual_completion_date': DateTime.now().toIso8601String(),
  'updated_at': DateTime.now().toIso8601String(),
}).eq('order_item_id', orderItemId);

// 3. Refresh production status
await _workflowService.refreshOrderProductionStatus(orderId);

// 4. Check if all quality checks are approved
final allQualityChecks = await _supabase
    .from('quality_checks')
    .select('status')
    .eq('order_id', orderId);

final allApproved = allQualityChecks.every((qc) => 
    qc['status'] == 'approved' || qc['status'] == 'passed');

// 5. If all approved, update order status
if (allApproved) {
  await _supabase.from('orders').update({
    'status': 'ready_for_delivery',
    'updated_at': now,
  }).eq('id', orderId);
}

// 6. Ensure shipping record exists
await _ensureShippingRecordAndSync(orderId);
```

**Status Transitions:**
- `quality_checks.status`: `'pending'` → `'approved'`
- `production_orders.status`: `'quality_check'` → `'completed'`
- `orders.status`: `'waiting_for_qc'` → `'ready_for_delivery'` (if all items approved)

---

### 4.2 Fail Quality Check

**Database Operations:**
```dart
await _supabase.from('quality_checks').update({
  'status': 'failed',
  'notes': notes,
  'defects': defects,
  'images': images,
  'check_date': DateTime.now().toIso8601String(),
  'quality_controller_id': controllerId,
  'updated_at': DateTime.now().toIso8601String(),
}).eq('id', qualityCheckId);

// Update production_orders status
await _supabase.from('production_orders').update({
  'status': 'on_hold',
  'updated_at': DateTime.now().toIso8601String(),
}).eq('order_item_id', orderItemId);
```

**Status Transitions:**
- `quality_checks.status`: `'pending'` → `'failed'`
- `production_orders.status`: `'quality_check'` → `'on_hold'`
- Item goes back to production for rework

---

### 4.3 Special Handling for Warranty Claims

**Current Implementation:** ⚠️ **NO SPECIAL HANDLING**

When QC approves a warranty repair:
- Order status changes to `'ready_for_delivery'` (same as regular orders)
- **Should change to:** `'warranty_ready_for_return'` (for warranty returns)

**Missing Logic:**
```dart
// Should check if this is a warranty repair
final qualityCheck = await _supabase
    .from('quality_checks')
    .select('warranty_claim_id')
    .eq('id', qualityCheckId)
    .maybeSingle();

if (qualityCheck?['warranty_claim_id'] != null) {
  // This is a warranty repair
  // Update order status to warranty_ready_for_return
  await _supabase.from('orders').update({
    'status': 'warranty_ready_for_return',
    'updated_at': now,
  }).eq('id', orderId);
  
  // Create return delivery assignment
  // (handled by admin or automatic trigger)
} else {
  // Regular order - proceed as normal
  await _supabase.from('orders').update({
    'status': 'ready_for_delivery',
    'updated_at': now,
  }).eq('id', orderId);
}
```

---

## 5. Order Type Handling

### 5.1 Regular Orders

**Identification:**
- `orders.order_type` = `'regular'` (or NULL)
- `order_items.furniture_id` is NOT NULL
- `order_item_workflow.warranty_claim_id` is NULL

**QC Flow:**
1. Item appears in QC queue (status = `'pending'`)
2. QC performs check
3. QC approves → Order status = `'ready_for_delivery'`
4. Admin assigns driver for delivery

---

### 5.2 Customized Orders

**Identification:**
- `orders.order_type` = `'custom_design'`
- `orders.custom_design_id` is NOT NULL
- `order_items.furniture_id` is NULL (custom design has no furniture_id)

**QC Flow:**
1. Item appears in QC queue (status = `'pending'`)
2. QC performs check
3. QC approves → Order status = `'ready_for_delivery'`
4. Admin assigns driver for delivery

**Current Issue:**
- ⚠️ QC cannot distinguish custom design from regular order in the query
- ⚠️ `furniture` join returns NULL, but this is handled gracefully

---

### 5.3 Warranty Claim Repairs

**Identification:**
- `order_item_workflow.warranty_claim_id` is NOT NULL
- `quality_checks.warranty_claim_id` should be NOT NULL (but may not be populated)
- `orders.status` may be `'warranty_in_repair'`

**QC Flow:**
1. Item appears in QC queue (status = `'pending'`)
2. QC performs check
3. QC approves → **Should set order status = `'warranty_ready_for_return'`**
4. Admin assigns driver for **return delivery** (not regular delivery)

**Current Issue:**
- ⚠️ **QC cannot distinguish warranty repairs from regular orders**
- ⚠️ `warranty_claim_id` field exists but may not be populated in `quality_checks`
- ⚠️ Order status incorrectly changes to `'ready_for_delivery'` instead of `'warranty_ready_for_return'`

---

## 6. Warranty Claim Handling

### 6.1 How Warranty Claims Reach QC

**Step 1: Warranty Pickup**
```dart
// WarrantyWorkflowService.handleWarrantyPickup()
await _supabase.from('order_item_workflow').insert({
  'order_id': orderId,
  'order_item_id': orderItemId,
  'status': 'approved',  // Ready for production
  'warranty_claim_id': warrantyClaimId,  // ⚠️ Links to warranty claim
});
```

**Step 2: Production Repairs**
```dart
// ProductionService.markProductionDone()
await _supabase.from('production_orders').update({
  'status': 'quality_check',
  ...
}).eq('order_id', orderId);

// Database trigger creates quality_checks record
// ⚠️ BUT: warranty_claim_id may not be copied from order_item_workflow
```

**Step 3: Quality Check Creation**
```sql
-- Database trigger: create_quality_checks_on_production_done()
-- Creates quality_checks record when production_orders.status = 'quality_check'
-- ⚠️ ISSUE: Does NOT copy warranty_claim_id from order_item_workflow
```

---

### 6.2 Missing Link: warranty_claim_id in quality_checks

**Current Problem:**
- `order_item_workflow` has `warranty_claim_id` ✅
- `quality_checks` has `warranty_claim_id` field ✅
- **BUT:** Database trigger does NOT copy `warranty_claim_id` from `order_item_workflow` to `quality_checks` ❌

**Solution Needed:**
```sql
-- Update trigger to copy warranty_claim_id
CREATE OR REPLACE FUNCTION public.create_quality_checks_on_production_done()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.status = 'quality_check' 
       AND (OLD.status IS NULL OR OLD.status != 'quality_check')
    THEN
        -- Get warranty_claim_id from order_item_workflow
        DECLARE
            claim_id UUID;
        BEGIN
            SELECT warranty_claim_id INTO claim_id
            FROM public.order_item_workflow
            WHERE order_item_id = NEW.order_item_id
              AND order_id = NEW.order_id;
            
            IF NOT EXISTS (
                SELECT 1 FROM public.quality_checks
                WHERE order_item_id = NEW.order_item_id
                  AND order_id = NEW.order_id
            ) THEN
                INSERT INTO public.quality_checks (
                    order_id,
                    order_item_id,
                    warranty_claim_id,  -- ⚠️ Copy from workflow
                    status
                ) VALUES (
                    NEW.order_id,
                    NEW.order_item_id,
                    claim_id,  -- ⚠️ Use warranty_claim_id from workflow
                    'pending'
                );
            END IF;
        END;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
```

---

## 7. Issues & Optimization Opportunities

### 7.1 Current Issues

#### Issue 1: Warranty Claims Not Distinguished in QC
**Problem:**
- QC cannot identify warranty repairs vs regular orders
- Order status incorrectly changes to `'ready_for_delivery'` for warranty repairs
- Should change to `'warranty_ready_for_return'`

**Impact:**
- Warranty returns may not be properly tracked
- Admin may assign wrong delivery type

**Solution:**
1. Fix database trigger to copy `warranty_claim_id` to `quality_checks`
2. Update `QualityControllerService.updateQualityStatus()` to check for warranty claims
3. Set order status to `'warranty_ready_for_return'` for warranty repairs

---

#### Issue 2: Custom Design Orders Not Explicitly Identified
**Problem:**
- QC cannot distinguish custom design orders from regular orders
- `furniture` join returns NULL, but this is handled gracefully

**Impact:**
- Low impact - system works, but QC cannot prioritize custom designs

**Solution:**
- Add `orders.order_type` to QC query
- Display custom design indicator in QC UI

---

#### Issue 3: Quality Checks Query Doesn't Include Warranty Info
**Problem:**
- Current query doesn't join `warranty_claims` table
- QC cannot see warranty claim details

**Solution:**
```dart
var query = _supabase.from('quality_checks').select('''
  *,
  order_items (
    *,
    furniture (*)
  ),
  orders (
    id,
    order_number,
    status,
    order_type,  -- ⚠️ Add order_type
    users!orders_customer_id_fkey (
      full_name,
      email
    )
  ),
  warranty_claims (  -- ⚠️ Add warranty_claims join
    id,
    claim_number,
    claim_type,
    description,
    status
  )
''');
```

---

### 7.2 Optimization Opportunities

#### Optimization 1: Add Order Type Filter
```dart
Future<List<Map<String, dynamic>>> getQualityItems({
  String? status,
  List<String>? allowedStatuses,
  String? orderType,  // ⚠️ Add filter: 'regular', 'custom_design', 'warranty'
}) async {
  // ...
  if (orderType != null) {
    query = query.eq('orders.order_type', orderType);
  }
  // ...
}
```

#### Optimization 2: Prioritize Warranty Repairs
```dart
// Sort warranty repairs first
final records = await query
    .order('warranty_claim_id', ascending: false)  // Warranty repairs first (NOT NULL)
    .order('created_at', ascending: false);
```

#### Optimization 3: Display Warranty Claim Info in QC UI
- Show warranty claim number
- Show claim type (damage, defect, etc.)
- Show original order number
- Show customer's issue description

---

## 8. Summary

### 8.1 Current Flow

**Regular Orders:**
```
Production Done → quality_checks created → QC approves → ready_for_delivery
```

**Customized Orders:**
```
Production Done → quality_checks created → QC approves → ready_for_delivery
```

**Warranty Repairs:**
```
Production Done → quality_checks created → QC approves → ready_for_delivery ⚠️ WRONG
Should be: → warranty_ready_for_return
```

### 8.2 Key Findings

✅ **Working:**
- QC receives items from production correctly
- QC can approve/fail items
- Order status updates when all items approved
- Deduplication logic prevents duplicate QC records

⚠️ **Issues:**
- Warranty repairs not distinguished in QC
- `warranty_claim_id` not copied to `quality_checks` table
- Order status incorrectly set for warranty repairs
- Custom design orders not explicitly identified

### 8.3 Recommended Fixes

1. **Fix Database Trigger:** Copy `warranty_claim_id` from `order_item_workflow` to `quality_checks`
2. **Update QC Service:** Check for warranty claims when approving
3. **Update Order Status:** Set `'warranty_ready_for_return'` for warranty repairs
4. **Enhance Query:** Include warranty_claims and order_type in QC query
5. **Add UI Indicators:** Show warranty claim info and order type in QC dashboard

---

**Last Updated:** Based on comprehensive codebase analysis  
**Files Analyzed:**
- `lib/services/quality_controller_service.dart`
- `lib/services/production_service.dart`
- `lib/services/warranty_workflow_service.dart`
- `lib/services/order_workflow_service.dart`
















