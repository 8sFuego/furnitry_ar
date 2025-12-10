# Custom Design Order Flow - Complete Analysis

## Overview
This document provides a comprehensive analysis of the custom design submission flow, order status management, and how orders transfer between different user roles (Customer → Admin → Production → QC → Delivery Driver).

---

## 📋 Table of Contents
1. [Custom Design Submission Flow](#custom-design-submission-flow)
2. [Order Status System](#order-status-system)
3. [Role-Based Order Transfers](#role-based-order-transfers)
4. [Database Relationships](#database-relationships)
5. [Status Transition Logic](#status-transition-logic)
6. [Key Functions & Services](#key-functions--services)

---

## 1. Custom Design Submission Flow

### 1.1 Customer Submits Design

**File:** `lib/services/custom_design_service.dart`  
**Method:** `submitCustomDesign()`

#### Database Call:
```dart
await _supabase.from('custom_designs').insert({
  'customer_id': currentUserId,
  'title': title,
  'description': description,
  'design_files': designFileUrls,  // JSONB array of image URLs
  'specifications': specifications, // JSONB with dimensions, materials, etc.
  'status': 'pending',              // Initial status
  'estimated_price': estimatedPrice,
  'payment_status': 'pending',
});
```

#### Initial Status:
- `custom_designs.status` = `'pending'`
- `custom_designs.payment_status` = `'pending'`

---

### 1.2 Admin Reviews & Approves Design

**Admin Actions:**
1. Reviews design specifications
2. Sets `final_price` (negotiation may occur)
3. Updates `status` to `'approved'`

#### Status Flow:
```
pending → approved (admin sets final price)
```

#### Negotiation Flow (if needed):
- Customer can negotiate: `payment_status` → `'negotiating'`
- Admin responds with new price
- Customer accepts: `payment_status` → `'accepted'`
- Customer declines: `payment_status` → `'declined'`

---

### 1.3 Customer Creates Order from Approved Design

**File:** `lib/services/custom_design_service.dart`  
**Method:** `createCustomDesignPayment()`

#### Database Calls:

**Step 1: Create Order**
```dart
await _supabase.from('orders').insert({
  'customer_id': currentUserId,
  'order_type': 'custom_design',           // Identifies as custom design order
  'custom_design_id': designId,           // Links to custom_designs table
  'status': 'pending_admin_approval',      // Initial order status
  'subtotal': finalPrice,
  'total_amount': finalPrice,
  'shipping_address': address,
  'payment_status': 'pending',
  'requires_customization': true,          // Always true for custom designs
  'requires_production': true,             // Always true for custom designs
  'production_status': 'pending',          // Initial production status
});
```

**Step 2: Create Payment Record**
```dart
await _supabase.from('payments').insert({
  'order_id': orderId,                     // Links to orders table
  'customer_id': currentUserId,
  'amount': finalPrice,
  'payment_method': paymentMethod,
  'payment_type': paymentType,             // 'full' or 'installment'
  'payment_status': 'submitted',           // If proof uploaded, else 'pending'
  'reference_number': referenceNumber,
  'proof_image_url': proofImageUrl,
});
```

**Step 3: Create Installments (if installment plan)**
```dart
// For each installment month
await _supabase.from('payment_installments').insert({
  'payment_id': paymentId,
  'order_id': orderId,
  'installment_number': i,
  'amount': installmentAmount,
  'due_date': dueDate,
  'status': 'pending',                     // First installment may be 'submitted'
});
```

**Step 4: Update Design Payment Status**
```dart
await _supabase.from('custom_designs').update({
  'payment_id': paymentId,
  'payment_status': 'payment_pending',
});
```

#### Order Status After Creation:
- `orders.status` = `'pending_admin_approval'`
- `orders.production_status` = `'pending'`
- `orders.payment_status` = `'pending'` or `'submitted'`
- `orders.requires_production` = `true`
- `orders.requires_customization` = `true`

---

## 2. Order Status System

### 2.1 Order Statuses (`orders.status`)

The main order status field that customers see:

| Status | Description | Next Possible Statuses |
|--------|-------------|------------------------|
| `pending_admin_approval` | Initial status, waiting for admin | `waiting_for_production`, `waiting_for_qc`, `rejected`, `cancelled` |
| `waiting_for_production` | Admin approved, ready for production | `in_production`, `cancelled` |
| `in_production` | Production team working | `waiting_for_qc`, `cancelled` |
| `waiting_for_qc` | Production done, needs QC | `ready_for_delivery`, `cancelled` |
| `ready_for_delivery` | All QC passed, ready to ship | `out_for_delivery`, `cancelled` |
| `out_for_delivery` | Driver delivering | `delivered`, `cancelled` |
| `delivered` | Delivered to customer | `completed` |
| `completed` | Final state | None |
| `rejected` | Admin rejected | None |
| `cancelled` | Cancelled | None |

### 2.2 Production Status (`orders.production_status`)

Tracks production/QC workflow state:

| Status | Description | When Set |
|--------|-------------|----------|
| `not_required` | No production needed | Stock available, no customization |
| `pending` | Waiting for production | Admin approved, needs production |
| `in_progress` | Production in progress | Production team started |
| `quality_check` | In QC | Production completed |
| `ready_for_delivery` | All QC passed | All items QC approved |
| `ready_to_ship` | Ready to ship | All items ready |
| `shipped` | Shipped | Delivery started |
| `on_hold` | Paused | On hold |

### 2.3 Workflow Status (`order_item_workflow.status`)

Per-item workflow tracking (one record per order item):

| Status | Description | Next Possible Statuses |
|--------|-------------|------------------------|
| `pending_approval` | Waiting for admin | `approved`, `quality_check`, `cancelled` |
| `approved` | Ready for production | `in_production`, `quality_check`, `cancelled` |
| `in_production` | Production working | `quality_check`, `on_hold`, `cancelled` |
| `quality_check` | In QC | `qc_approved`, `qc_failed`, `cancelled` |
| `qc_approved` | QC passed | `ready_to_ship`, `cancelled` |
| `qc_failed` | QC failed, needs rework | `in_production` (rework), `cancelled` |
| `ready_to_ship` | Ready to ship | None (final) |
| `on_hold` | Paused | `in_production`, `approved`, `cancelled` |
| `cancelled` | Cancelled | None (final) |

### 2.4 Delivery Status (`delivery_assignments.status`)

Driver delivery tracking:

| Status | Description | Next Possible Statuses |
|--------|-------------|------------------------|
| `assigned` | Driver assigned | `picked_up`, `cancelled` |
| `picked_up` | Driver picked up | `in_transit`, `out_for_delivery`, `cancelled` |
| `in_transit` | In transit | `out_for_delivery`, `cancelled` |
| `out_for_delivery` | Out for delivery | `delivered`, `failed`, `cancelled` |
| `delivered` | Delivered | `completed` |
| `completed` | Final state | None |
| `failed` | Delivery failed | None |
| `cancelled` | Cancelled | None |

---

## 3. Role-Based Order Transfers

### 3.1 Customer → Admin

**Trigger:** Customer submits custom design and creates order

**Status Change:**
- `orders.status`: `'pending_admin_approval'`
- `custom_designs.status`: `'pending'` → `'approved'` (after admin review)

**Admin Actions:**
- Review design specifications
- Set final price
- Approve or reject order

**File:** `lib/services/admin_order_service.dart`  
**Method:** `approveOrder()`

```dart
// Admin approves order
await _supabase.from('orders').update({
  'status': requiresProduction ? 'waiting_for_production' : 'waiting_for_qc',
  'production_status': requiresProduction ? 'pending' : 'quality_check',
});

// Create workflow records for all order items
await _workflowService.syncOrderPipeline(orderId);
```

**Workflow Creation:**
- Creates `order_item_workflow` records (one per order item)
- Initial status depends on stock availability:
  - If stock available + no customization → `'quality_check'`
  - If needs production → `'approved'`

---

### 3.2 Admin → Production Team

**Trigger:** Admin approves order that requires production

**Status Change:**
- `orders.status`: `'waiting_for_production'` → `'in_production'`
- `order_item_workflow.status`: `'approved'` → `'in_production'`
- `orders.production_status`: `'pending'` → `'in_progress'`

**Production Team Actions:**
- View orders with `order_item_workflow.status` = `'approved'` or `'in_production'`
- Start production: Update workflow status to `'in_production'`
- Mark production done: Update workflow status to `'quality_check'`

**File:** `lib/services/production_service.dart`

**Get Production Orders:**
```dart
// Query workflow records for production team
await _supabase.from('order_item_workflow').select('''
  *,
  orders(*, users(full_name, email)),
  order_items(*)
''').inFilter('status', ['approved', 'in_production', 'quality_check', 'qc_failed']);
```

**Start Production:**
```dart
await _supabase.from('order_item_workflow').update({
  'status': 'in_production',
  'production_started_at': now,
  'assigned_to': productionTeamMemberId,
}).eq('order_id', orderId);
```

**Mark Production Done:**
```dart
await _supabase.from('order_item_workflow').update({
  'status': 'quality_check',
  'production_completed_at': now,
}).eq('order_id', orderId).eq('status', 'in_production');

// Update order status
await _supabase.from('orders').update({
  'status': 'waiting_for_qc',
});
```

---

### 3.3 Production → Quality Control

**Trigger:** Production team marks production as done

**Status Change:**
- `order_item_workflow.status`: `'in_production'` → `'quality_check'`
- `orders.status`: `'in_production'` → `'waiting_for_qc'`
- `orders.production_status`: `'in_progress'` → `'quality_check'`

**QC Team Actions:**
- View orders with `order_item_workflow.status` = `'quality_check'` or `'qc_failed'`
- Perform quality check
- Approve: `'quality_check'` → `'qc_approved'`
- Fail: `'quality_check'` → `'qc_failed'` (sends back to production)

**File:** `lib/services/quality_controller_service.dart`

**Get QC Items:**
```dart
await _supabase.from('order_item_workflow').select('''
  *,
  order_items(*, furniture(*)),
  orders(id, order_number, status, users(full_name, email))
''').inFilter('status', ['quality_check', 'qc_failed']);
```

**Approve QC:**
```dart
await _supabase.from('order_item_workflow').update({
  'status': 'qc_approved',
  'qc_started_at': now,
  'qc_completed_at': now,
  'quality_controller_id': qcUserId,
  'qc_notes': notes,
}).eq('id', workflowId);

// Check if all items are approved
final allWorkflows = await _supabase
    .from('order_item_workflow')
    .select('status')
    .eq('order_id', orderId);

final allApproved = allWorkflows.every((wf) => 
    wf['status'] == 'qc_approved' || wf['status'] == 'ready_to_ship');

// If all approved, update order status
if (allApproved) {
  await _supabase.from('orders').update({
    'status': 'ready_for_delivery',
    'production_status': 'ready_for_delivery',
  });
}
```

**Fail QC (Rework):**
```dart
await _supabase.from('order_item_workflow').update({
  'status': 'qc_failed',
  'qc_notes': notes,
  'qc_defects': defects,
  'qc_images': images,
}).eq('id', workflowId);

// Item goes back to production for rework
// Production team can see items with status 'qc_failed'
```

---

### 3.4 QC → Admin (Driver Assignment)

**Trigger:** All order items pass QC

**Status Change:**
- `orders.status`: `'waiting_for_qc'` → `'ready_for_delivery'`
- `orders.production_status`: `'quality_check'` → `'ready_for_delivery'`
- `order_item_workflow.status`: `'qc_approved'` → `'ready_to_ship'`

**Admin Actions:**
- Assign delivery driver
- Create delivery assignment

**File:** `lib/services/admin_shipping_service.dart`  
**Method:** `assignDriver()`

```dart
await _supabase.from('delivery_assignments').insert({
  'order_id': orderId,
  'driver_id': driverId,
  'status': 'assigned',
  'shipping_address': shippingAddress,
  'shipping_cost': shippingCost,
  'delivery_date': deliveryDate,
  'delivery_time_slot': timeSlot,
  'assigned_at': now,
});
```

---

### 3.5 Admin → Delivery Driver

**Trigger:** Admin assigns driver

**Status Change:**
- `delivery_assignments.status`: `'assigned'`
- `orders.status`: Remains `'ready_for_delivery'` until driver picks up

**Driver Actions:**
- View assigned deliveries
- Update delivery status as they progress

**File:** `lib/services/delivery_service.dart`

**Get Assignments:**
```dart
await _supabase.from('delivery_assignments').select('''
  *,
  orders(
    id, order_number, status, shipping_address, total_amount,
    users(full_name, email, phone_number),
    order_items(id, furniture_name, quantity, furniture_price)
  )
''').eq('driver_id', driverId);
```

**Update Delivery Status:**
```dart
// Driver picks up
await _supabase.from('delivery_assignments').update({
  'status': 'picked_up',
  'picked_up_at': now,
}).eq('id', assignmentId);

// Driver in transit
await _supabase.from('delivery_assignments').update({
  'status': 'in_transit',
  'shipped_at': now,
}).eq('id', assignmentId);

// Driver out for delivery
await _supabase.from('delivery_assignments').update({
  'status': 'out_for_delivery',
}).eq('id', assignmentId);

// Order status automatically updated via database trigger
// orders.status → 'out_for_delivery'
```

**Deliver Order:**
```dart
await _supabase.from('delivery_assignments').update({
  'status': 'delivered',
  'delivered_at': now,
  'proof_of_delivery': {
    'type': 'photo',
    'photo_url': photoUrl,
    'signature': signature,
    'notes': notes,
    'submitted_at': now,
  },
}).eq('id', assignmentId);

// Order status automatically updated via database trigger
// orders.status → 'delivered'
// orders.delivered_at → now
```

---

### 3.6 Delivery Driver → Customer (Completion)

**Trigger:** Driver marks delivery as completed

**Status Change:**
- `delivery_assignments.status`: `'delivered'` → `'completed'`
- `orders.status`: `'delivered'` → `'completed'` (may be manual or automatic)

**Customer Actions:**
- View order status
- Confirm delivery
- Leave review

---

## 4. Database Relationships

### 4.1 Key Tables

```
custom_designs
  ├── id (PK)
  ├── customer_id (FK → users.id)
  ├── status ('pending', 'approved', 'rejected', 'cancelled')
  ├── payment_status ('pending', 'negotiating', 'accepted', 'declined', 'payment_pending', 'paid')
  ├── payment_id (FK → payments.id)
  └── final_price

orders
  ├── id (PK)
  ├── customer_id (FK → users.id)
  ├── custom_design_id (FK → custom_designs.id) [for custom design orders]
  ├── order_type ('regular', 'custom_design')
  ├── status (main order status)
  ├── production_status (production/QC status)
  ├── payment_status ('pending', 'submitted', 'paid', 'failed', 'refunded')
  ├── requires_production (boolean)
  ├── requires_customization (boolean)
  └── order_number (unique)

order_items
  ├── id (PK)
  ├── order_id (FK → orders.id)
  ├── furniture_id (FK → furniture.id) [nullable for custom designs]
  ├── furniture_name
  ├── quantity
  └── subtotal

order_item_workflow
  ├── id (PK)
  ├── order_id (FK → orders.id)
  ├── order_item_id (FK → order_items.id) [UNIQUE - one per item]
  ├── status (workflow status)
  ├── assigned_to (FK → users.id) [production team member]
  ├── quality_controller_id (FK → users.id) [QC person]
  ├── production_started_at
  ├── production_completed_at
  ├── qc_started_at
  ├── qc_completed_at
  └── qc_notes, qc_defects, qc_images

delivery_assignments
  ├── id (PK)
  ├── order_id (FK → orders.id)
  ├── driver_id (FK → users.id)
  ├── status (delivery status)
  ├── shipping_address (JSONB)
  ├── proof_of_delivery (JSONB)
  └── delivered_at

payments
  ├── id (PK)
  ├── order_id (FK → orders.id)
  ├── custom_design_id (FK → custom_designs.id) [nullable]
  ├── customer_id (FK → users.id)
  ├── payment_status
  └── payment_type ('full', 'installment')

payment_installments
  ├── id (PK)
  ├── payment_id (FK → payments.id)
  ├── order_id (FK → orders.id)
  ├── custom_design_id (FK → custom_designs.id) [nullable]
  ├── installment_number
  ├── amount
  ├── due_date
  └── status
```

### 4.2 Relationship Flow

```
Customer submits design
  ↓
custom_designs (status: 'pending')
  ↓
Admin approves & sets price
  ↓
custom_designs (status: 'approved', payment_status: 'accepted')
  ↓
Customer creates order
  ↓
orders (status: 'pending_admin_approval', custom_design_id: designId)
  ↓
payments (order_id: orderId)
  ↓
Admin approves order
  ↓
orders (status: 'waiting_for_production')
  ↓
order_item_workflow created (one per order_item)
  ↓
Production team starts
  ↓
order_item_workflow (status: 'in_production')
  ↓
Production team completes
  ↓
order_item_workflow (status: 'quality_check')
  ↓
QC team approves
  ↓
order_item_workflow (status: 'qc_approved')
  ↓
All items approved → orders (status: 'ready_for_delivery')
  ↓
Admin assigns driver
  ↓
delivery_assignments (status: 'assigned')
  ↓
Driver picks up
  ↓
delivery_assignments (status: 'picked_up')
  ↓
Driver delivers
  ↓
delivery_assignments (status: 'delivered')
  ↓
orders (status: 'delivered')
  ↓
orders (status: 'completed')
```

---

## 5. Status Transition Logic

### 5.1 Order Status Transitions

**File:** `lib/utils/order_status_constants.dart`

```dart
static final Map<String, List<String>> orderStatusTransitions = {
  'pending_admin_approval': [
    'waiting_for_production',
    'waiting_for_qc',
    'rejected',
    'cancelled',
  ],
  'waiting_for_production': [
    'in_production',
    'cancelled',
  ],
  'in_production': [
    'waiting_for_qc',
    'cancelled',
  ],
  'waiting_for_qc': [
    'ready_for_delivery',
    'cancelled',
  ],
  'ready_for_delivery': [
    'out_for_delivery',
    'cancelled',
  ],
  'out_for_delivery': [
    'delivered',
    'cancelled',
  ],
  'delivered': [
    'completed',
  ],
  'completed': [], // Final state
  'rejected': [], // Final state
  'cancelled': [], // Final state
};
```

### 5.2 Workflow Status Transitions

```dart
static final Map<String, List<String>> workflowStatusTransitions = {
  'pending_approval': [
    'approved',
    'quality_check',
    'cancelled',
  ],
  'approved': [
    'in_production',
    'quality_check',
    'cancelled',
  ],
  'in_production': [
    'quality_check',
    'on_hold',
    'cancelled',
  ],
  'quality_check': [
    'qc_approved',
    'qc_failed',
    'cancelled',
  ],
  'qc_failed': [
    'in_production', // Rework
    'cancelled',
  ],
  'qc_approved': [
    'ready_to_ship',
    'cancelled',
  ],
  'ready_to_ship': [], // Final state
  'on_hold': [
    'in_production',
    'approved',
    'cancelled',
  ],
  'cancelled': [], // Final state
};
```

### 5.3 Status Validation

**File:** `lib/services/order_status_service.dart`

All status transitions are validated before updating:

```dart
if (!OrderStatus.isValidOrderStatusTransition(currentStatus, newStatus)) {
  throw Exception('Invalid status transition: $currentStatus → $newStatus');
}
```

---

## 6. Key Functions & Services

### 6.1 Custom Design Service

**File:** `lib/services/custom_design_service.dart`

| Method | Purpose | Database Calls |
|--------|---------|----------------|
| `submitCustomDesign()` | Customer submits design | `INSERT INTO custom_designs` |
| `createCustomDesignPayment()` | Create order from approved design | `INSERT INTO orders`, `INSERT INTO payments`, `INSERT INTO payment_installments` |
| `negotiatePrice()` | Customer negotiates price | `UPDATE custom_designs SET negotiation_price, payment_status` |
| `acceptPrice()` | Customer accepts final price | `UPDATE custom_designs SET payment_status = 'accepted'` |

### 6.2 Admin Order Service

**File:** `lib/services/admin_order_service.dart`

| Method | Purpose | Database Calls |
|--------|---------|----------------|
| `approveOrder()` | Admin approves order | `UPDATE orders SET status, production_status`, `syncOrderPipeline()` |
| `rejectOrder()` | Admin rejects order | `UPDATE orders SET status = 'rejected'` |
| `updateOrderStatus()` | Update order status | `UPDATE orders SET status, production_status` |

### 6.3 Order Workflow Service

**File:** `lib/services/order_workflow_service.dart`

| Method | Purpose | Database Calls |
|--------|---------|----------------|
| `syncOrderPipeline()` | Create/update workflow records | `INSERT/UPDATE order_item_workflow` |
| `refreshOrderProductionStatus()` | Aggregate workflow statuses to order | `UPDATE orders SET production_status` |

**Logic:**
- Creates one `order_item_workflow` record per `order_item`
- Determines initial status based on:
  - Stock availability
  - `requires_production` flag
  - `requires_customization` flag
- Aggregates all workflow statuses to determine `orders.production_status`

### 6.4 Production Service

**File:** `lib/services/production_service.dart`

| Method | Purpose | Database Calls |
|--------|---------|----------------|
| `getProductionOrders()` | Get orders for production team | `SELECT FROM order_item_workflow WHERE status IN ('approved', 'in_production', 'quality_check', 'qc_failed')` |
| `markProductionDone()` | Mark production complete | `UPDATE order_item_workflow SET status = 'quality_check'`, `UPDATE orders SET status = 'waiting_for_qc'` |

### 6.5 Quality Controller Service

**File:** `lib/services/quality_controller_service.dart`

| Method | Purpose | Database Calls |
|--------|---------|----------------|
| `getQualityItems()` | Get items for QC | `SELECT FROM order_item_workflow WHERE status IN ('quality_check', 'qc_failed')` |
| `updateQualityStatus()` | Approve/fail QC | `UPDATE order_item_workflow SET status = 'qc_approved'/'qc_failed'`, Check if all approved → `UPDATE orders SET status = 'ready_for_delivery'` |

### 6.6 Delivery Service

**File:** `lib/services/delivery_service.dart`

| Method | Purpose | Database Calls |
|--------|---------|----------------|
| `getAssignments()` | Get driver assignments | `SELECT FROM delivery_assignments WHERE driver_id = ?` |
| `updateDeliveryStatus()` | Update delivery status | `UPDATE delivery_assignments SET status, timestamps` |
| `submitProofOfDelivery()` | Submit delivery proof | `UPDATE delivery_assignments SET proof_of_delivery, status = 'delivered'` |

### 6.7 Order Status Service

**File:** `lib/services/order_status_service.dart`

Centralized service for status updates with validation:

| Method | Purpose |
|--------|---------|
| `updateOrderStatus()` | Update order status with validation |
| `updateWorkflowStatus()` | Update workflow status with validation |
| `updateDeliveryStatus()` | Update delivery status with validation |

All methods:
- Validate status transitions
- Update timestamps
- Sync related statuses
- Create status history (if table exists)

---

## 7. Important Notes

### 7.1 Custom Design Orders

- Always have `order_type = 'custom_design'`
- Always have `requires_production = true`
- Always have `requires_customization = true`
- Linked to `custom_designs` table via `custom_design_id`

### 7.2 Workflow Records

- One `order_item_workflow` record per `order_item`
- Status is tracked per item, not per order
- Order status is derived from all workflow items
- If all items are `qc_approved`, order becomes `ready_for_delivery`

### 7.3 Status Synchronization

- `orders.production_status` is automatically calculated from `order_item_workflow.status`
- `orders.status` is updated when:
  - All workflow items pass QC → `ready_for_delivery`
  - Driver picks up → `out_for_delivery` (via trigger or service)
  - Driver delivers → `delivered` (via trigger or service)

### 7.4 Stock-Based Routing

If order item has sufficient stock and no customization:
- Workflow status starts at `'quality_check'` (skips production)
- Goes directly to QC team

If order item needs production:
- Workflow status starts at `'approved'`
- Goes to production team first

---

## 8. Summary

### Complete Flow for Custom Design Order:

1. **Customer** submits design → `custom_designs.status = 'pending'`
2. **Admin** reviews & approves → `custom_designs.status = 'approved'`, sets `final_price`
3. **Customer** creates order → `orders.status = 'pending_admin_approval'`, creates payment
4. **Admin** approves order → `orders.status = 'waiting_for_production'`, creates workflow records
5. **Production Team** starts work → `order_item_workflow.status = 'in_production'`
6. **Production Team** completes → `order_item_workflow.status = 'quality_check'`
7. **QC Team** approves → `order_item_workflow.status = 'qc_approved'`
8. **All items approved** → `orders.status = 'ready_for_delivery'`
9. **Admin** assigns driver → `delivery_assignments.status = 'assigned'`
10. **Driver** picks up → `delivery_assignments.status = 'picked_up'`
11. **Driver** delivers → `delivery_assignments.status = 'delivered'`, `orders.status = 'delivered'`
12. **Order completed** → `orders.status = 'completed'`

---

## 9. Database Queries Reference

### Get Custom Design with Order Status

```sql
SELECT 
  cd.*,
  o.id as order_id,
  o.status as order_status,
  o.production_status,
  o.payment_status as order_payment_status,
  p.payment_status as payment_status
FROM custom_designs cd
LEFT JOIN orders o ON o.custom_design_id = cd.id
LEFT JOIN payments p ON p.order_id = o.id
WHERE cd.id = ?
```

### Get Order with Workflow Status

```sql
SELECT 
  o.*,
  json_agg(
    json_build_object(
      'workflow_id', wf.id,
      'order_item_id', wf.order_item_id,
      'status', wf.status,
      'assigned_to', wf.assigned_to,
      'quality_controller_id', wf.quality_controller_id
    )
  ) as workflow_items
FROM orders o
LEFT JOIN order_item_workflow wf ON wf.order_id = o.id
WHERE o.id = ?
GROUP BY o.id
```

### Get Delivery Assignment with Order

```sql
SELECT 
  da.*,
  o.order_number,
  o.status as order_status,
  o.shipping_address,
  u.full_name as customer_name,
  u.email as customer_email
FROM delivery_assignments da
JOIN orders o ON o.id = da.order_id
JOIN users u ON u.id = o.customer_id
WHERE da.driver_id = ?
```

---

---

## 10. Critical Issues & Recommendations

### 10.1 ⚠️ CRITICAL: Missing Order Items for Custom Designs

**Issue:** When creating a custom design order, the code does NOT create an `order_item` record.

**Location:** `lib/services/custom_design_service.dart` → `createCustomDesignPayment()`

**Problem:**
- The `order_item_workflow` table requires an `order_item_id` (FK to `order_items`)
- When admin approves the order, `syncOrderPipeline()` is called, which tries to create workflow records for each order_item
- If there are no order_items, no workflow records will be created
- The order cannot proceed through production/QC workflow

**Current Code:**
```dart
// ❌ MISSING: No order_item is created for custom design orders
final order = await _supabase.from('orders').insert({...});
final payment = await _supabase.from('payments').insert({...});
// No order_items.insert() call!
```

**Recommended Fix:**
```dart
// After creating order, create at least one order_item for the custom design
final orderItem = await _supabase.from('order_items').insert({
  'order_id': orderId,
  'furniture_id': null,  // Nullable - custom designs don't have furniture_id
  'furniture_name': design['title'] ?? 'Custom Design',
  'furniture_price': finalPrice.toDouble(),
  'quantity': 1,
  'subtotal': finalPrice.toDouble(),
}).select().single();
```

**Impact:** High - This prevents custom design orders from entering the production workflow.

---

### 10.2 Status Synchronization

**Issue:** Multiple status fields need to stay in sync:
- `orders.status` (main order status)
- `orders.production_status` (aggregated from workflow)
- `order_item_workflow.status` (per-item status)
- `delivery_assignments.status` (delivery status)

**Current Solution:**
- `OrderWorkflowService.refreshOrderProductionStatus()` aggregates workflow statuses
- `OrderStatusService` provides centralized status updates
- Database triggers may update order status from delivery assignments

**Recommendation:**
- Ensure all status updates go through `OrderStatusService` for consistency
- Add database triggers to auto-sync order status from delivery assignments
- Document all status dependencies clearly

---

### 10.3 Custom Design Order Item Handling

**Issue:** Custom design orders may not have a `furniture_id` in order_items.

**Current Behavior:**
- `order_items.furniture_id` is nullable (allows NULL)
- Workflow service checks `item['furniture']` which may be null for custom designs
- Stock checking logic may fail for custom designs

**Recommendation:**
- Update `OrderWorkflowService.syncOrderPipeline()` to handle NULL furniture_id:
  ```dart
  final furniture = item['furniture'] as Map<String, dynamic>?;
  if (furniture == null) {
    // Custom design - always requires production
    nextStatus = 'approved';
    priority = 'high';
    productionNotes = 'Custom design order. Requires production.';
  } else {
    // Regular order - check stock
    // ... existing logic
  }
  ```

---

## End of Document

This analysis covers the complete flow from custom design submission through order fulfillment, including all status transitions and role transfers.

**⚠️ IMPORTANT:** The critical issue in Section 10.1 must be addressed before custom design orders can properly flow through the production/QC workflow.

