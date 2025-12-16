# Warranty Claim Workflow - Complete Flow Explanation

## 📋 Overview

When a customer files a warranty claim for a product defect or damage, the system automatically manages the entire repair process from pickup to return delivery. This document explains the complete flow step-by-step.

---

## 🔄 Complete Workflow Flow (Step-by-Step)

### **Step 1: Customer Files Warranty Claim** 👤

**What Happens:**
- Customer submits a warranty claim via the app
- Includes: description, images, claim type (damage/defect/delivery_issue/other)
- Claim is created with status: `'submitted'`

**Database:**
- New record in `warranty_claims` table
- Status: `'submitted'`
- Links to: `warranty_id`, `order_id`, `order_item_id`, `customer_id`

**Who Sees It:**
- ✅ Customer: Can view their submitted claim
- ✅ Admin: Sees claim in warranty management dashboard

---

### **Step 2: Admin Reviews & Approves Claim** 👨‍💼

**What Happens:**
- Admin reviews the claim details, images, and customer information
- Admin decides: **Approve** (for repair) or **Reject**
- If approved, admin sets `resolution_type = 'repair'`

**Database Changes:**
- `warranty_claims.status` → `'approved'`
- `warranty_claims.resolution_type` → `'repair'`

**Automatic Actions (Triggered):**
- ✅ **Pickup Delivery Assignment Created**
  - New record in `delivery_assignments` table
  - Status: `'assigned'`
  - `shipping_method`: `'warranty_pickup'`
  - `warranty_claim_id`: Links to the claim
  - Driver will be assigned later by admin

**Who Sees It:**
- ✅ Admin: Can assign driver for pickup
- ✅ Customer: Receives notification (if implemented)
- ✅ Delivery Driver: Will see pickup assignment once driver is assigned

---

### **Step 3: Admin Assigns Driver for Pickup** 🚚

**What Happens:**
- Admin selects a delivery driver from available drivers
- Driver is assigned to the pickup assignment

**Database Changes:**
- `delivery_assignments.driver_id` → Set to selected driver
- `delivery_assignments.status` → Remains `'assigned'`

**Who Sees It:**
- ✅ Delivery Driver: Sees pickup assignment in their dashboard
- ✅ Admin: Can track assignment status

---

### **Step 4: Driver Picks Up Furniture** 📦

**What Happens:**
- Driver goes to customer's address
- Driver picks up the defective/damaged furniture
- Driver marks pickup as complete in the app

**Database Changes:**
- `delivery_assignments.status` → `'picked_up'`
- `delivery_assignments.picked_up_at` → Current timestamp

**Automatic Actions (Triggered):**
- ✅ **Production Workflow Created**
  - New record in `order_item_workflow` table
  - Status: `'approved'` (ready for production)
  - Priority: `'high'` (warranty repairs are high priority)
  - `warranty_claim_id`: Links to the claim
- ✅ **Production Order Created**
  - New record in `production_orders` table
  - Status: `'pending'`
  - Priority: `'high'`
  - `warranty_claim_id`: Links to the claim
- ✅ **Warranty Claim Status Updated**
  - `warranty_claims.status` → `'in_progress'`

**Who Sees It:**
- ✅ Production Team: Sees warranty repair work in their dashboard
- ✅ Admin: Can assign production team member
- ✅ Customer: Can track that furniture is being repaired

---

### **Step 5: Admin Assigns Production Team** 🔨

**What Happens:**
- Admin assigns a production team member to handle the repair
- Production team member sees the repair work in their dashboard

**Database Changes:**
- `production_orders.assigned_to` → Set to production team member
- `production_orders.status` → `'assigned'` or `'in_progress'`

**Who Sees It:**
- ✅ Production Team: Sees assigned repair work
- ✅ Admin: Can track repair progress

---

### **Step 6: Production Team Repairs Furniture** 🔧

**What Happens:**
- Production team member fixes/repairs the furniture
- When repair is complete, they mark it as done in the app

**Database Changes:**
- `production_orders.status` → `'completed'`
- `production_orders.actual_completion_date` → Current timestamp
- `order_item_workflow.status` → `'quality_check'`
- `order_item_workflow.production_completed_at` → Current timestamp

**Automatic Actions (Triggered):**
- ✅ **Quality Check Created**
  - New record in `quality_checks` table
  - Status: `'pending'`
  - `warranty_claim_id`: Links to the claim

**Who Sees It:**
- ✅ Quality Controller: Sees warranty repair QC item in dashboard
- ✅ Admin: Can track that repair is ready for QC

---

### **Step 7: Quality Controller Reviews Repair** ✅

**What Happens:**
- Quality controller inspects the repaired furniture
- They check if the repair meets quality standards
- They approve or fail the repair

**If Approved:**
- `quality_checks.status` → `'approved'`
- `order_item_workflow.status` → `'ready_to_ship'`
- `order_item_workflow.qc_completed_at` → Current timestamp

**Automatic Actions (Triggered):**
- ✅ **Return Delivery Assignment Created**
  - New record in `delivery_assignments` table
  - Status: `'assigned'`
  - `shipping_method`: `'warranty_return'`
  - `warranty_claim_id`: Links to the claim
  - Driver will be assigned later by admin

**If Failed:**
- `quality_checks.status` → `'failed'`
- `order_item_workflow.status` → `'qc_failed'`
- Repair goes back to production team for rework

**Who Sees It:**
- ✅ Admin: Can assign driver for return delivery
- ✅ Customer: Can track that repair is approved and ready for return

---

### **Step 8: Admin Assigns Driver for Return** 🚚

**What Happens:**
- Admin selects a delivery driver for the return delivery
- Driver is assigned to the return assignment

**Database Changes:**
- `delivery_assignments.driver_id` → Set to selected driver
- `delivery_assignments.status` → Remains `'assigned'`

**Who Sees It:**
- ✅ Delivery Driver: Sees return delivery assignment in dashboard
- ✅ Admin: Can track assignment status

---

### **Step 9: Driver Delivers Repaired Furniture** 📦

**What Happens:**
- Driver goes to customer's address
- Driver delivers the repaired furniture back to customer
- Driver marks delivery as complete in the app

**Database Changes:**
- `delivery_assignments.status` → `'delivered'`
- `delivery_assignments.delivered_at` → Current timestamp

**Automatic Actions (Triggered):**
- ✅ **Warranty Claim Resolved**
  - `warranty_claims.status` → `'resolved'`
  - `warranty_claims.resolved_at` → Current timestamp

**Who Sees It:**
- ✅ Customer: Sees claim marked as resolved
- ✅ Admin: Can close the claim
- ✅ All parties: Workflow complete! ✅

---

## 🎯 Key Points to Understand

### **1. Automatic Workflow Progression**
- The system automatically creates the next step when the current step is completed
- This happens via **database triggers** (automatic) and **service layer** (backup)
- No manual intervention needed for workflow progression

### **2. Two Types of Deliveries**
- **Pickup Delivery** (`shipping_method = 'warranty_pickup'`): Driver picks up defective furniture
- **Return Delivery** (`shipping_method = 'warranty_return'`): Driver returns repaired furniture

### **3. Original Order Status Unchanged**
- The original order that the warranty claim is based on remains `'completed'`
- Warranty repairs are tracked separately via `warranty_claim_id`
- This prevents conflicts with the original order workflow

### **4. High Priority for Warranty Repairs**
- Warranty repairs are automatically set to `priority = 'high'`
- This ensures they get attention faster than regular production work

### **5. Status Tracking**
- Each step updates the warranty claim status:
  - `'submitted'` → `'approved'` → `'in_progress'` → `'resolved'`
- Customers and admins can track progress at each stage

---

## 📊 Visual Flow Diagram

```
┌─────────────────────────────────────────────────────────────┐
│ 1. Customer Files Claim                                      │
│    Status: 'submitted'                                       │
└──────────────────┬──────────────────────────────────────────┘
                   │
                   ▼
┌─────────────────────────────────────────────────────────────┐
│ 2. Admin Approves Claim                                      │
│    Status: 'approved'                                        │
│    ✅ Pickup Assignment Created                              │
└──────────────────┬──────────────────────────────────────────┘
                   │
                   ▼
┌─────────────────────────────────────────────────────────────┐
│ 3. Admin Assigns Driver                                      │
│    Driver sees pickup assignment                             │
└──────────────────┬──────────────────────────────────────────┘
                   │
                   ▼
┌─────────────────────────────────────────────────────────────┐
│ 4. Driver Picks Up Furniture                                │
│    Status: 'picked_up'                                       │
│    ✅ Production Workflow Created                            │
│    ✅ Production Order Created                               │
│    Claim Status: 'in_progress'                               │
└──────────────────┬──────────────────────────────────────────┘
                   │
                   ▼
┌─────────────────────────────────────────────────────────────┐
│ 5. Admin Assigns Production Team                             │
│    Production team sees repair work                          │
└──────────────────┬──────────────────────────────────────────┘
                   │
                   ▼
┌─────────────────────────────────────────────────────────────┐
│ 6. Production Team Repairs Furniture                        │
│    Status: 'completed'                                       │
│    ✅ Quality Check Created                                  │
└──────────────────┬──────────────────────────────────────────┘
                   │
                   ▼
┌─────────────────────────────────────────────────────────────┐
│ 7. Quality Controller Reviews Repair                        │
│    Status: 'approved'                                        │
│    ✅ Return Delivery Assignment Created                     │
└──────────────────┬──────────────────────────────────────────┘
                   │
                   ▼
┌─────────────────────────────────────────────────────────────┐
│ 8. Admin Assigns Driver                                      │
│    Driver sees return delivery assignment                    │
└──────────────────┬──────────────────────────────────────────┘
                   │
                   ▼
┌─────────────────────────────────────────────────────────────┐
│ 9. Driver Delivers Repaired Furniture                       │
│    Status: 'delivered'                                      │
│    ✅ Warranty Claim Resolved                                │
│    Claim Status: 'resolved'                                  │
└─────────────────────────────────────────────────────────────┘
```

---

## 🔍 What Each User Role Sees

### **Customer** 👤
- Can file warranty claims
- Can view claim status and progress
- Receives notifications at key stages (if implemented)
- Sees when claim is resolved

### **Admin** 👨‍💼
- Reviews and approves/rejects claims
- Assigns drivers for pickup and return
- Assigns production team for repairs
- Tracks entire workflow progress
- Can view all warranty claims and their status

### **Delivery Driver** 🚚
- Sees pickup assignments (warranty pickups)
- Sees return delivery assignments (warranty returns)
- Can mark pickup/delivery as complete
- Can view assignment details

### **Production Team** 🔨
- Sees warranty repair work in dashboard
- Can mark repair as complete
- Sees repair details and warranty claim information

### **Quality Controller** ✅
- Sees warranty repair QC items
- Can approve or fail warranty repairs
- Sees warranty claim details in QC view

---

## ⚠️ Important Notes

### **Resolution Types**
The workflow described above is for `resolution_type = 'repair'`. Other resolution types:
- `'replacement'` - Different workflow (not implemented yet)
- `'refund'` - Different workflow (not implemented yet)
- `'partial_refund'` - Different workflow (not implemented yet)
- `'denied'` - Claim is rejected, no workflow

### **Error Handling**
- If any step fails, the system logs the error
- Database triggers provide backup automation
- Existing workflows continue to work even if warranty workflow fails

### **Duplicate Prevention**
- System checks for existing records before creating new ones
- Prevents duplicate assignments, workflows, or QC checks

---

## ✅ Summary

The warranty claim workflow is a **fully automated process** that:
1. Starts when customer files a claim
2. Progresses automatically through each stage
3. Involves multiple user roles (admin, driver, production, QC)
4. Ends when repaired furniture is delivered back to customer
5. Tracks everything via warranty claim status

**The entire process is tracked and automated** - no manual coordination needed between steps!





























