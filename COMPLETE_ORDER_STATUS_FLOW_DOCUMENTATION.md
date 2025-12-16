# Complete Order Status Flow Documentation - FurniTry AR

## Overview

This document provides a comprehensive guide to the order status flow from customer creation through all roles (Admin, Production, QC, Driver) and back to customer. It includes database calls, functions, logic, and improvement suggestions.

---

## 📊 Database Tables Involved in Order Flow

### Primary Tables

1. **`orders`** - Main order record
   - `status` - Overall order status (customer-facing)
   - `production_status` - Production/QC workflow status
   - `payment_status` - Payment tracking

2. **`order_items`** - Individual items in an order
   - One order can have multiple order_items

3. **`order_item_workflow`** - Unified workflow tracking (NEW)
   - One record per order_item
   - Tracks production and QC status per item

4. **`delivery_assignments`** - Driver delivery tracking
   - Links to orders table
   - Tracks delivery status

5. **`shipping`** - Shipping information
   - Links to orders table

---

## 🔄 Complete Order Status Flow

### Visual Flow Diagram

```
CUSTOMER
  ↓
[1. Create Order]
  orders.status = 'pending_admin_approval'
  orders.production_status = 'pending' or 'not_required'
  ↓
ADMIN
  ↓
[2. Approve Order]
  orders.status = 'waiting_for_production' or 'waiting_for_qc'
  orders.production_status = 'pending' or 'quality_check'
  order_item_workflow records created (one per order_item)
  ↓
PRODUCTION TEAM (if requires_production = true)
  ↓
[3. Start Production]
  order_item_workflow.status = 'in_production'
  orders.status = 'in_production'
  orders.production_status = 'in_progress'
  ↓
[4. Mark Production Done]
  order_item_workflow.status = 'quality_check'
  orders.status = 'waiting_for_qc'
  orders.production_status = 'quality_check'
  ↓
QUALITY CONTROLLER
  ↓
[5. QC Check]
  order_item_workflow.status = 'qc_approved' or 'qc_failed'
  ↓
[6. All Items QC Approved]
  orders.status = 'ready_for_delivery'
  orders.production_status = 'ready_for_delivery'
  shipping.status = 'preparing' or 'ready_for_delivery'
  ↓
ADMIN (assigns driver)
  ↓
[7. Create Delivery Assignment]
  delivery_assignments.status = 'assigned'
  ↓
DELIVERY DRIVER
  ↓
[8. Pick Up]
  delivery_assignments.status = 'picked_up'
  ↓
[9. In Transit]
  delivery_assignments.status = 'in_transit' or 'out_for_delivery'
  orders.status = 'out_for_delivery'
  ↓
[10. Deliver]
  delivery_assignments.status = 'delivered'
  orders.status = 'delivered'
  orders.delivered_at = NOW()
  ↓
CUSTOMER
  ↓
[11. Confirm Delivery]
  orders.status = 'completed'
```

---

## 📝 Detailed Status Flow by Role

### 1. CUSTOMER - Order Creation

**File:** `lib/services/order_service.dart`  
**Method:** `createOrder()`

#### Database Calls:
```dart
// 1. Get cart
await _supabase.from('cart').select('id').eq('customer_id', userId).maybeSingle();

// 2. Get cart items with furniture
await _supabase.from('cart_items').select('*, furniture(*)').eq('cart_id', cartId);

// 3. Create order
await _supabase.from('orders').insert({
  'customer_id': userId,
  'status': 'pending_admin_approval',  // ← Initial status
  'production_status': requiresProduction ? 'pending' : 'not_required',
  'requires_production': requiresProduction,
  'requires_customization': requiresCustomization,
  'payment_status': 'pending',
  // ... other fields
});

// 4. Create order_items (one per cart item)
await _supabase.from('order_items').insert({
  'order_id': orderId,
  'furniture_id': furnitureId,
  'furniture_name': name,
  'quantity': quantity,
  // ... other fields
});

// 5. Create initial shipping record
await _supabase.from('shipping').insert({
  'order_id': orderId,
  'status': 'pending',
  // ... other fields
});
```

#### Status Set:
- `orders.status` = `'pending_admin_approval'`
- `orders.production_status` = `'pending'` (if needs production) or `'not_required'`
- `orders.payment_status` = `'pending'`

#### Logic:
- Checks stock availability
- Determines if production is required
- Deducts stock immediately if in-stock and no customization
- Creates shipping record for future use

---

### 2. ADMIN - Order Approval

**File:** `lib/services/admin_order_service.dart`  
**Method:** `approveOrder()`

#### Database Calls:
```dart
// 1. Get order details
await _supabase.from('orders')
  .select('requires_production, requires_customization')
  .eq('id', orderId)
  .maybeSingle();

// 2. Update order status
await _supabase.from('orders').update({
  'status': requiresProduction ? 'waiting_for_production' : 'waiting_for_qc',
  'production_status': requiresProduction ? 'pending' : 'quality_check',
  'updated_at': DateTime.now().toIso8601String(),
}).eq('id', orderId);

// 3. Sync workflow pipeline (creates order_item_workflow records)
await _workflowService.syncOrderPipeline(orderId);
```

#### Status Transitions:
- `orders.status`: `'pending_admin_approval'` → `'waiting_for_production'` or `'waiting_for_qc'`
- `orders.production_status`: `'pending'` or `'not_required'` → `'pending'` or `'quality_check'`

#### Workflow Service Call:
**File:** `lib/services/order_workflow_service.dart`  
**Method:** `syncOrderPipeline()`

```dart
// Creates order_item_workflow records for all order_items
for (final item in orderItems) {
  final nextStatus = shouldSkipProduction ? 'quality_check' : 'approved';
  
  await _supabase.from('order_item_workflow').insert({
    'order_id': orderId,
    'order_item_id': itemId,
    'status': nextStatus,  // 'approved' or 'quality_check'
    'priority': shouldSkipProduction ? 'normal' : 'high',
  });
}

// Refresh aggregated production_status
await refreshOrderProductionStatus(orderId);
```

#### Logic:
- If order needs production → Creates workflow with status `'approved'` (ready for production)
- If order has stock → Creates workflow with status `'quality_check'` (skip production)
- Creates one workflow record per order_item

---

### 3. PRODUCTION TEAM - Start Production

**File:** `lib/services/production_service.dart`  
**Method:** `startProduction()`

#### Database Calls:
```dart
// Updates all workflow records for the order
await _supabase.from('order_item_workflow').update({
  'status': 'in_production',
  'production_started_at': DateTime.now().toIso8601String(),
  'updated_at': DateTime.now().toIso8601String(),
}).eq('order_id', orderId).inFilter('status', ['approved']);

// Updates order status
await _supabase.from('orders').update({
  'status': 'in_production',
  'updated_at': DateTime.now().toIso8601String(),
}).eq('id', orderId);

// Refreshes aggregated production_status
await _workflowService.refreshOrderProductionStatus(orderId);
```

#### Status Transitions:
- `order_item_workflow.status`: `'approved'` → `'in_production'`
- `orders.status`: `'waiting_for_production'` → `'in_production'`
- `orders.production_status`: `'pending'` → `'in_progress'` (via refreshOrderProductionStatus)

---

### 4. PRODUCTION TEAM - Mark Production Done

**File:** `lib/services/production_service.dart`  
**Method:** `markProductionDone()`

#### Database Calls:
```dart
// Update all workflow records to quality_check
await _supabase.from('order_item_workflow').update({
  'status': 'quality_check',
  'production_completed_at': DateTime.now().toIso8601String(),
  'updated_at': DateTime.now().toIso8601String(),
}).eq('order_id', orderId).eq('status', 'in_production');

// Update order status
await _supabase.from('orders').update({
  'status': 'waiting_for_qc',
  'updated_at': DateTime.now().toIso8601String(),
}).eq('id', orderId);

// Refresh production status
await _workflowService.refreshOrderProductionStatus(orderId);
```

#### Status Transitions:
- `order_item_workflow.status`: `'in_production'` → `'quality_check'`
- `orders.status`: `'in_production'` → `'waiting_for_qc'`
- `orders.production_status`: `'in_progress'` → `'quality_check'` (via refreshOrderProductionStatus)

---

### 5. QUALITY CONTROLLER - QC Check

**File:** `lib/services/quality_controller_service.dart`  
**Method:** `updateQualityStatus()`

#### Database Calls:
```dart
// 1. Update workflow record
await _supabase.from('order_item_workflow').update({
  'status': workflowStatus,  // 'qc_approved' or 'qc_failed'
  'qc_notes': notes,
  'qc_defects': defects,
  'qc_images': images,
  'qc_started_at': DateTime.now().toIso8601String(),
  'qc_completed_at': workflowStatus == 'qc_approved' ? DateTime.now().toIso8601String() : null,
  'quality_controller_id': controllerId,
  'updated_at': DateTime.now().toIso8601String(),
}).eq('id', qualityCheckId);

// 2. Refresh production status
await _workflowService.refreshOrderProductionStatus(orderId);

// 3. Check if all items are QC approved
final allWorkflows = await _supabase
  .from('order_item_workflow')
  .select('status')
  .eq('order_id', orderId);

final allApproved = allWorkflows.every((wf) => 
  wf['status'] == 'qc_approved' || wf['status'] == 'ready_to_ship'
);

// 4. If all approved, update order to ready_for_delivery
if (allApproved) {
  await _supabase.from('orders').update({
    'status': 'ready_for_delivery',
    'updated_at': DateTime.now().toIso8601String(),
  }).eq('id', orderId);
}

// 5. Ensure shipping record exists and update
await _ensureShippingRecordAndSync(orderId);
```

#### Status Transitions:
- `order_item_workflow.status`: `'quality_check'` → `'qc_approved'` or `'qc_failed'`
- If all items approved:
  - `orders.status`: `'waiting_for_qc'` → `'ready_for_delivery'`
  - `orders.production_status`: `'quality_check'` → `'ready_for_delivery'`
  - `shipping.status`: `'pending'` → `'preparing'` or `'ready_for_delivery'`

#### Logic:
- Updates individual workflow item status
- Checks if ALL workflow items for the order are approved
- Only updates order status when ALL items pass QC
- Creates/updates shipping record

---

### 6. ADMIN - Assign Driver

**File:** `lib/services/delivery_service.dart` (or admin service)  
**Note:** Driver assignment logic may be in admin service

#### Database Calls:
```dart
// Create delivery assignment
await _supabase.from('delivery_assignments').insert({
  'order_id': orderId,
  'driver_id': driverId,
  'status': 'assigned',
  'assigned_at': DateTime.now().toIso8601String(),
  'shipping_address': shippingAddress,
  'shipping_cost': shippingCost,
  // ... other fields
});
```

#### Status Set:
- `delivery_assignments.status` = `'assigned'`
- Order status remains `'ready_for_delivery'` until driver picks up

---

### 7. DELIVERY DRIVER - Pick Up & Deliver

**File:** `lib/services/delivery_service.dart`  
**Method:** `updateDeliveryStatus()`

#### Database Calls:
```dart
// 1. Get assignment
final assignment = await _supabase
  .from('delivery_assignments')
  .select('id, status, order_id')
  .eq('order_id', orderId)
  .eq('driver_id', driverId)
  .maybeSingle();

// 2. Update delivery assignment
await _supabase.from('delivery_assignments').update({
  'status': nextStatus,  // 'picked_up', 'in_transit', 'out_for_delivery', 'delivered'
  'picked_up_at': nextStatus == 'picked_up' ? DateTime.now().toIso8601String() : null,
  'shipped_at': ['in_transit', 'out_for_delivery'].contains(nextStatus) ? DateTime.now().toIso8601String() : null,
  'delivered_at': nextStatus == 'delivered' ? DateTime.now().toIso8601String() : null,
  'updated_at': DateTime.now().toIso8601String(),
}).eq('id', assignment['id']);

// Note: Order status updated via database trigger (if exists)
```

#### Status Transitions:
- `delivery_assignments.status`: `'assigned'` → `'picked_up'` → `'in_transit'` → `'out_for_delivery'` → `'delivered'`
- `orders.status`: Should update to `'out_for_delivery'` when driver starts delivery, `'delivered'` when completed
- **Note:** Currently relies on database trigger - may need explicit update

#### Submit Proof of Delivery:
```dart
await _supabase.from('delivery_assignments').update({
  'proof_of_delivery': {
    'type': photoUrl != null ? 'photo' : 'signature',
    'photo_url': photoUrl,
    'signature': signature,
    'notes': notes,
    'submitted_at': DateTime.now().toIso8601String(),
  },
  'status': 'delivered',
  'delivered_at': DateTime.now().toIso8601String(),
}).eq('id', assignmentId);
```

---

### 8. CUSTOMER - Confirm Delivery

**File:** `lib/services/order_service.dart`  
**Method:** `markOrderAsComplete()`

#### Database Calls:
```dart
// Verify order is delivered
final order = await _supabase
  .from('orders')
  .select('id, customer_id, status')
  .eq('id', orderId)
  .eq('customer_id', currentUserId!)
  .maybeSingle();

// Update to completed
await _supabase.from('orders').update({
  'status': 'completed',
  'updated_at': DateTime.now().toIso8601String(),
}).eq('id', orderId).eq('customer_id', currentUserId!);
```

#### Status Transitions:
- `orders.status`: `'delivered'` → `'completed'`

---

## 🔍 Status Synchronization Logic

### Key Function: `refreshOrderProductionStatus()`

**File:** `lib/services/order_workflow_service.dart`

#### Purpose:
Aggregates all `order_item_workflow` statuses to update `orders.production_status`

#### Database Calls:
```dart
// Get all workflow statuses for the order
final workflows = await _supabase
  .from('order_item_workflow')
  .select('status')
  .eq('order_id', orderId);

// Derive aggregated status
final aggregated = _deriveProductionStatus(workflowStatuses);

// Update orders.production_status
await _supabase.from('orders').update({
  'production_status': aggregated,
  'updated_at': DateTime.now().toIso8601String(),
}).eq('id', orderId);
```

#### Status Derivation Logic:
```dart
String _deriveProductionStatus(List<String> workflowStatuses) {
  // If all ready to ship → ready_for_delivery
  if (workflowStatuses.every((s) => s == 'ready_to_ship')) {
    return 'ready_for_delivery';
  }
  
  // If all QC approved → ready_for_delivery
  if (workflowStatuses.every((s) => s == 'qc_approved')) {
    return 'ready_for_delivery';
  }
  
  // If any in production → in_progress
  if (workflowStatuses.any((s) => s == 'in_production')) {
    return 'in_progress';
  }
  
  // If any in QC → quality_check
  if (workflowStatuses.any((s) => s == 'quality_check' || s == 'qc_failed')) {
    return 'quality_check';
  }
  
  // If all approved → pending
  if (workflowStatuses.every((s) => s == 'approved')) {
    return 'pending';
  }
  
  return 'pending';
}
```

---

## ⚠️ Current Issues & Problems

### 1. **Status Synchronization Issues**

**Problem:**
- `orders.status` and `orders.production_status` can get out of sync
- `order_item_workflow.status` and `orders.production_status` need manual refresh
- Multiple status fields can have conflicting values

**Example:**
```dart
// Production marks done
order_item_workflow.status = 'quality_check'
orders.status = 'waiting_for_qc'
// But orders.production_status might still be 'in_progress' if refreshOrderProductionStatus() not called
```

**Impact:**
- Customers see wrong status
- Production team sees outdated status
- QC team doesn't see items that need checking

---

### 2. **Missing Status Updates**

**Problem:**
- Driver status updates don't always update `orders.status`
- Relies on database triggers that may not exist
- No explicit update when driver picks up or delivers

**Current Code:**
```dart
// delivery_service.dart - updateDeliveryStatus()
// Updates delivery_assignments.status but NOT orders.status
await _supabase.from('delivery_assignments').update({
  'status': nextStatus,
  // ...
});
// Comment says: "Order status will be updated automatically via database trigger"
// But trigger may not exist!
```

**Impact:**
- Customer doesn't see order is out for delivery
- Customer doesn't see order is delivered
- Order tracking shows wrong status

---

### 3. **Inconsistent Status Values**

**Problem:**
- Different services use different status values
- Status mapping is scattered across multiple files
- No centralized status constants

**Examples:**
```dart
// admin_order_service.dart
status = 'waiting_for_production'  // For orders table

// production_service.dart  
workflowStatus = 'approved'  // For workflow table
orderStatus = 'in_production'  // For orders table

// quality_controller_service.dart
workflowStatus = 'qc_approved'  // For workflow table
// But maps to 'approved' or 'passed' in old quality_checks table
```

**Impact:**
- Hard to maintain
- Easy to introduce bugs
- Difficult to debug status issues

---

### 4. **No Status Validation**

**Problem:**
- No validation that status transitions are valid
- Can skip statuses (e.g., go from 'pending' to 'delivered')
- No rollback mechanism

**Example:**
```dart
// No validation - can set any status
await _supabase.from('orders').update({
  'status': 'delivered',  // Can skip all intermediate statuses!
}).eq('id', orderId);
```

**Impact:**
- Invalid status transitions
- Data integrity issues
- Confusing order history

---

### 5. **Missing Workflow Records**

**Problem:**
- Workflow records may not be created for all order items
- If `syncOrderPipeline()` fails, no workflow records exist
- No validation that workflow records exist before status updates

**Example:**
```dart
// Production tries to update workflow
await _supabase.from('order_item_workflow').update({...})
  .eq('order_id', orderId);
// But if workflow records don't exist, nothing happens - no error!
```

**Impact:**
- Production team can't see orders
- QC team can't see items
- Status updates silently fail

---

## ✅ Improvement Suggestions

### 1. **Centralized Status Management**

**Create:** `lib/utils/order_status_constants.dart`

```dart
class OrderStatus {
  // Order statuses (orders.status)
  static const String pendingAdminApproval = 'pending_admin_approval';
  static const String waitingForProduction = 'waiting_for_production';
  static const String inProduction = 'in_production';
  static const String waitingForQc = 'waiting_for_qc';
  static const String readyForDelivery = 'ready_for_delivery';
  static const String outForDelivery = 'out_for_delivery';
  static const String delivered = 'delivered';
  static const String completed = 'completed';
  static const String rejected = 'rejected';
  static const String cancelled = 'cancelled';
  
  // Production statuses (orders.production_status)
  static const String notRequired = 'not_required';
  static const String pending = 'pending';
  static const String inProgress = 'in_progress';
  static const String qualityCheck = 'quality_check';
  static const String readyForDeliveryProd = 'ready_for_delivery';
  static const String shipped = 'shipped';
  
  // Workflow statuses (order_item_workflow.status)
  static const String pendingApproval = 'pending_approval';
  static const String approved = 'approved';
  static const String inProductionWorkflow = 'in_production';
  static const String qualityCheckWorkflow = 'quality_check';
  static const String qcApproved = 'qc_approved';
  static const String qcFailed = 'qc_failed';
  static const String readyToShip = 'ready_to_ship';
  static const String onHold = 'on_hold';
  static const String cancelledWorkflow = 'cancelled';
  
  // Delivery statuses (delivery_assignments.status)
  static const String assigned = 'assigned';
  static const String pickedUp = 'picked_up';
  static const String inTransit = 'in_transit';
  static const String outForDeliveryDel = 'out_for_delivery';
  static const String deliveredDel = 'delivered';
  static const String completedDel = 'completed';
  static const String failed = 'failed';
  static const String cancelledDel = 'cancelled';
  
  // Valid status transitions
  static final Map<String, List<String>> validTransitions = {
    pendingAdminApproval: [waitingForProduction, waitingForQc, rejected, cancelled],
    waitingForProduction: [inProduction, cancelled],
    inProduction: [waitingForQc, cancelled],
    waitingForQc: [readyForDelivery, cancelled],
    readyForDelivery: [outForDelivery, cancelled],
    outForDelivery: [delivered, cancelled],
    delivered: [completed],
  };
  
  // Validate status transition
  static bool isValidTransition(String from, String to) {
    return validTransitions[from]?.contains(to) ?? false;
  }
}
```

**Benefits:**
- Single source of truth for status values
- Prevents typos
- Easy to refactor
- Type-safe status handling

---

### 2. **Status Update Service**

**Create:** `lib/services/order_status_service.dart`

```dart
class OrderStatusService {
  final SupabaseClient _supabase = Supabase.instance.client;
  final OrderWorkflowService _workflowService = OrderWorkflowService();
  
  /// Update order status with validation and automatic sync
  Future<void> updateOrderStatus({
    required String orderId,
    required String newStatus,
    String? reason,
    bool validateTransition = true,
  }) async {
    // 1. Get current status
    final order = await _supabase
      .from('orders')
      .select('status, production_status')
      .eq('id', orderId)
      .maybeSingle();
    
    if (order == null) throw Exception('Order not found');
    
    final currentStatus = order['status'] as String;
    
    // 2. Validate transition
    if (validateTransition && !OrderStatus.isValidTransition(currentStatus, newStatus)) {
      throw Exception('Invalid status transition: $currentStatus → $newStatus');
    }
    
    // 3. Update order status
    await _supabase.from('orders').update({
      'status': newStatus,
      'updated_at': DateTime.now().toIso8601String(),
      if (reason != null) 'notes': reason,
    }).eq('id', orderId);
    
    // 4. Auto-sync production_status if needed
    if (newStatus == OrderStatus.waitingForProduction ||
        newStatus == OrderStatus.inProduction ||
        newStatus == OrderStatus.waitingForQc ||
        newStatus == OrderStatus.readyForDelivery) {
      await _workflowService.refreshOrderProductionStatus(orderId);
    }
    
    // 5. Create status history record (optional)
    await _createStatusHistory(orderId, currentStatus, newStatus, reason);
  }
  
  /// Update workflow status and sync order status
  Future<void> updateWorkflowStatus({
    required String workflowId,
    required String newStatus,
    String? notes,
  }) async {
    // Update workflow
    await _supabase.from('order_item_workflow').update({
      'status': newStatus,
      'updated_at': DateTime.now().toIso8601String(),
      if (notes != null) 'production_notes': notes,
    }).eq('id', workflowId);
    
    // Get order_id
    final workflow = await _supabase
      .from('order_item_workflow')
      .select('order_id')
      .eq('id', workflowId)
      .maybeSingle();
    
    if (workflow != null) {
      final orderId = workflow['order_id'] as String;
      
      // Refresh production status
      await _workflowService.refreshOrderProductionStatus(orderId);
      
      // Auto-update order status based on workflow status
      await _syncOrderStatusFromWorkflow(orderId);
    }
  }
  
  /// Sync order status based on all workflow items
  Future<void> _syncOrderStatusFromWorkflow(String orderId) async {
    final workflows = await _supabase
      .from('order_item_workflow')
      .select('status')
      .eq('order_id', orderId);
    
    final statuses = workflows.map((w) => w['status'] as String).toList();
    
    // Determine order status from workflow statuses
    String? newOrderStatus;
    
    if (statuses.every((s) => s == OrderStatus.qcApproved || s == OrderStatus.readyToShip)) {
      newOrderStatus = OrderStatus.readyForDelivery;
    } else if (statuses.any((s) => s == OrderStatus.inProductionWorkflow)) {
      newOrderStatus = OrderStatus.inProduction;
    } else if (statuses.any((s) => s == OrderStatus.qualityCheckWorkflow || s == OrderStatus.qcFailed)) {
      newOrderStatus = OrderStatus.waitingForQc;
    } else if (statuses.every((s) => s == OrderStatus.approved)) {
      newOrderStatus = OrderStatus.waitingForProduction;
    }
    
    if (newOrderStatus != null) {
      final currentOrder = await _supabase
        .from('orders')
        .select('status')
        .eq('id', orderId)
        .maybeSingle();
      
      final currentStatus = currentOrder?['status'] as String?;
      
      // Only update if different and valid transition
      if (currentStatus != newOrderStatus && 
          (currentStatus == null || OrderStatus.isValidTransition(currentStatus, newOrderStatus))) {
        await _supabase.from('orders').update({
          'status': newOrderStatus,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', orderId);
      }
    }
  }
  
  /// Create status history record
  Future<void> _createStatusHistory(
    String orderId,
    String fromStatus,
    String toStatus,
    String? reason,
  ) async {
    // Optional: Create order_status_history table
    // await _supabase.from('order_status_history').insert({...});
  }
}
```

**Benefits:**
- Centralized status update logic
- Automatic validation
- Automatic synchronization
- Status history tracking

---

### 3. **Explicit Driver Status Updates**

**Update:** `lib/services/delivery_service.dart`

```dart
Future<void> updateDeliveryStatus({
  required String orderId,
  required String nextStatus,
  String? notes,
}) async {
  // ... existing code ...
  
  // Update delivery assignment
  await _supabase.from('delivery_assignments').update({
    'status': nextStatus,
    // ... timestamps ...
  }).eq('id', assignment['id']);
  
  // EXPLICITLY update order status (don't rely on trigger)
  String? orderStatus;
  switch (nextStatus) {
    case 'picked_up':
      orderStatus = OrderStatus.readyForDelivery;  // Still ready, just picked up
      break;
    case 'in_transit':
    case 'out_for_delivery':
      orderStatus = OrderStatus.outForDelivery;
      break;
    case 'delivered':
      orderStatus = OrderStatus.delivered;
      await _supabase.from('orders').update({
        'delivered_at': DateTime.now().toIso8601String(),
      }).eq('id', orderId);
      break;
  }
  
  if (orderStatus != null) {
    await _supabase.from('orders').update({
      'status': orderStatus,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', orderId);
  }
}
```

**Benefits:**
- Guaranteed status updates
- No dependency on database triggers
- Clear status flow

---

### 4. **Workflow Record Validation**

**Update:** `lib/services/order_workflow_service.dart`

```dart
Future<void> syncOrderPipeline(String orderId) async {
  // ... existing code ...
  
  // VALIDATE: Ensure all order items have workflow records
  final orderItems = await _supabase
    .from('order_items')
    .select('id')
    .eq('order_id', orderId);
  
  final workflows = await _supabase
    .from('order_item_workflow')
    .select('order_item_id')
    .eq('order_id', orderId);
  
  final workflowItemIds = workflows
    .map((w) => w['order_item_id'] as String)
    .toSet();
  
  // Create missing workflow records
  for (final item in orderItems) {
    final itemId = item['id'] as String;
    if (!workflowItemIds.contains(itemId)) {
      // Create workflow record
      await _supabase.from('order_item_workflow').insert({
        'order_id': orderId,
        'order_item_id': itemId,
        'status': 'pending_approval',
      });
    }
  }
  
  // ... rest of code ...
}

/// Validate workflow records exist before operations
Future<void> ensureWorkflowRecordsExist(String orderId) async {
  final orderItems = await _supabase
    .from('order_items')
    .select('id')
    .eq('order_id', orderId);
  
  for (final item in orderItems) {
    final itemId = item['id'] as String;
    final existing = await _supabase
      .from('order_item_workflow')
      .select('id')
      .eq('order_item_id', itemId)
      .maybeSingle();
    
    if (existing == null) {
      throw Exception('Workflow record missing for order_item $itemId. Run syncOrderPipeline() first.');
    }
  }
}
```

**Benefits:**
- Prevents missing workflow records
- Clear error messages
- Automatic creation if missing

---

### 5. **Status History Table**

**Create:** `order_status_history` table

```sql
CREATE TABLE IF NOT EXISTS public.order_status_history (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
    from_status TEXT,
    to_status TEXT NOT NULL,
    changed_by UUID REFERENCES public.users(id),
    reason TEXT,
    metadata JSONB,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT TIMEZONE('utc'::text, NOW())
);

CREATE INDEX idx_order_status_history_order_id ON public.order_status_history(order_id);
CREATE INDEX idx_order_status_history_created_at ON public.order_status_history(created_at);
```

**Benefits:**
- Complete audit trail
- Debug status issues
- Show status history to customers
- Track who changed status and when

---

### 6. **Database Triggers for Status Sync**

**Create:** Database triggers to auto-sync statuses

```sql
-- Trigger: Auto-update orders.status when delivery_assignments.status changes
CREATE OR REPLACE FUNCTION public.sync_order_status_from_delivery()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.status = 'out_for_delivery' OR NEW.status = 'in_transit' THEN
        UPDATE public.orders
        SET status = 'out_for_delivery',
            updated_at = NOW()
        WHERE id = NEW.order_id;
    ELSIF NEW.status = 'delivered' THEN
        UPDATE public.orders
        SET status = 'delivered',
            delivered_at = NEW.delivered_at,
            updated_at = NOW()
        WHERE id = NEW.order_id;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_sync_order_status_from_delivery
    AFTER UPDATE OF status ON public.delivery_assignments
    FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status)
    EXECUTE FUNCTION public.sync_order_status_from_delivery();

-- Trigger: Auto-update orders.production_status when workflow statuses change
CREATE OR REPLACE FUNCTION public.sync_production_status_from_workflow()
RETURNS TRIGGER AS $$
DECLARE
    v_order_id UUID;
    v_aggregated_status TEXT;
BEGIN
    v_order_id = COALESCE(NEW.order_id, OLD.order_id);
    
    -- Call the refresh function
    PERFORM public.refresh_order_production_status(v_order_id);
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_sync_production_status_from_workflow
    AFTER INSERT OR UPDATE OF status ON public.order_item_workflow
    FOR EACH ROW
    EXECUTE FUNCTION public.sync_production_status_from_workflow();
```

**Benefits:**
- Automatic synchronization
- No manual refresh calls needed
- Database-level consistency

---

## 📋 Implementation Priority

### High Priority (Fix Immediately)

1. ✅ **Explicit Driver Status Updates** - Customers can't see delivery status
2. ✅ **Workflow Record Validation** - Prevents silent failures
3. ✅ **Centralized Status Constants** - Prevents bugs and typos

### Medium Priority (Improve Soon)

4. ✅ **Status Update Service** - Better code organization
5. ✅ **Status History Table** - Audit trail and debugging

### Low Priority (Nice to Have)

6. ✅ **Database Triggers** - Automatic sync (but can cause issues if not careful)

---

## 🔧 Quick Fixes to Apply Now

### Fix 1: Update Delivery Service

**File:** `lib/services/delivery_service.dart`

Add explicit order status update:

```dart
// After updating delivery_assignments
if (nextStatus == 'out_for_delivery' || nextStatus == 'in_transit') {
  await _supabase.from('orders').update({
    'status': 'out_for_delivery',
    'updated_at': DateTime.now().toIso8601String(),
  }).eq('id', orderId);
} else if (nextStatus == 'delivered') {
  await _supabase.from('orders').update({
    'status': 'delivered',
    'delivered_at': DateTime.now().toIso8601String(),
    'updated_at': DateTime.now().toIso8601String(),
  }).eq('id', orderId);
}
```

### Fix 2: Add Status Constants

**Create:** `lib/utils/order_status_constants.dart`

Use constants instead of string literals throughout codebase.

### Fix 3: Validate Workflow Records

**Update:** All production/QC services

Add check at start of methods:
```dart
await _workflowService.ensureWorkflowRecordsExist(orderId);
```

---

## 📊 Status Flow Summary Table

| Role | Action | orders.status | orders.production_status | order_item_workflow.status | delivery_assignments.status |
|------|--------|---------------|-------------------------|---------------------------|----------------------------|
| Customer | Create Order | `pending_admin_approval` | `pending` or `not_required` | (none yet) | (none) |
| Admin | Approve | `waiting_for_production` or `waiting_for_qc` | `pending` or `quality_check` | `approved` or `quality_check` | (none) |
| Production | Start | `in_production` | `in_progress` | `in_production` | (none) |
| Production | Done | `waiting_for_qc` | `quality_check` | `quality_check` | (none) |
| QC | Approve | `ready_for_delivery` | `ready_for_delivery` | `qc_approved` | (none) |
| Admin | Assign Driver | `ready_for_delivery` | `ready_for_delivery` | `qc_approved` | `assigned` |
| Driver | Pick Up | `ready_for_delivery` | `ready_for_delivery` | `qc_approved` | `picked_up` |
| Driver | Out for Delivery | `out_for_delivery` | `ready_for_delivery` | `qc_approved` | `out_for_delivery` |
| Driver | Deliver | `delivered` | `ready_for_delivery` | `qc_approved` | `delivered` |
| Customer | Confirm | `completed` | `ready_for_delivery` | `qc_approved` | `delivered` |

---

## 🎯 Key Takeaways

1. **Status synchronization is critical** - Multiple status fields must stay in sync
2. **Explicit updates are better than triggers** - More control, easier to debug
3. **Validation prevents bugs** - Check status transitions and workflow records
4. **Centralized constants prevent typos** - Single source of truth
5. **Status history provides audit trail** - Essential for debugging and customer support

---

**Last Updated:** Based on current codebase analysis
**Next Steps:** Implement high-priority fixes first, then medium-priority improvements


































