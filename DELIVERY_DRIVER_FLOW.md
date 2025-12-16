# Delivery Driver Flow Documentation

## Overview
This document describes the complete flow for delivery drivers in the FurniTry AR application, including UI screens, functionality, and data flow.

## Delivery Driver Flow

### 1. Login & Home Dashboard
**Screen:** `DeliveryDriverHomeScreen`

**Flow:**
- Delivery driver logs in with their credentials
- System authenticates and identifies the user as a delivery driver
- Home dashboard displays:
  - Welcome message with driver's name
  - Delivery statistics (Total, Ready, In Transit, Delivered)
  - Quick action buttons

**Features:**
- View delivery statistics
- Access assigned deliveries
- Navigate to different sections via sidebar (desktop) or bottom navigation (mobile)

**Data Loaded:**
- Driver profile from `users` table
- Delivery statistics from `delivery_assignments` table
- All assignments for the logged-in driver

---

### 2. View Assigned Deliveries
**Screen:** `DeliveryAssignmentsListScreen`

**Flow:**
- Driver navigates to "Assigned Deliveries" from dashboard
- System loads all delivery assignments for the driver
- Driver can filter by status:
  - All Status
  - Ready for Delivery
  - Out for Delivery
  - Delivered

**Features:**
- View list of all assigned deliveries
- Filter by delivery status
- Pull-to-refresh to reload assignments
- Click on any assignment to view details

**Data Displayed:**
- Order number
- Customer name and phone
- Delivery address
- Delivery date and time slot
- Order items summary
- Current delivery status

**Status Flow:**
- `ready_for_delivery` → Can update to `out_for_delivery`
- `out_for_delivery` → Can update to `delivered`
- `delivered` → Delivery complete (no further updates)

---

### 3. View Delivery Details & Update Status
**Screen:** `DeliveryAssignmentDetailScreen`

**Flow:**
- Driver clicks on an assignment from the list
- System loads complete delivery details
- Driver can:
  - View all customer information
  - View delivery address
  - View order items
  - Update delivery status
  - Add delivery notes

**Status Update Process:**
1. Driver selects next status from dropdown (if available)
2. Driver can add optional delivery notes
3. Driver clicks "Update Status" button
4. System validates status transition
5. System updates:
   - `orders` table (status, production_status, timestamps)
   - `delivery_assignments` table (status, timestamps, notes)
   - `shipping` table (status, delivery dates)

**Allowed Status Transitions:**
```
ready_for_delivery → out_for_delivery
out_for_delivery → delivered
delivered → completed (automatic)
```

**Validation:**
- Only allowed status transitions are permitted
- Assignment must belong to the logged-in driver
- All required fields are validated

---

### 4. Submit Proof of Delivery
**Screen:** (Can be integrated into detail screen or separate)

**Flow:**
- Driver completes delivery
- Driver can submit proof of delivery including:
  - Delivery photo(s)
  - Customer signature
  - Delivery notes
- System stores proof in `proof_of_delivery` JSONB field

**Data Stored:**
```json
{
  "type": "photo" | "signature",
  "photo_url": "url",
  "signature": "base64_data",
  "notes": "text",
  "submitted_at": "timestamp"
}
```

---

## Database Tables Used

### 1. `delivery_assignments`
- Stores driver assignments to orders
- Fields:
  - `id` - Assignment ID
  - `order_id` - Related order
  - `driver_id` - Assigned driver
  - `status` - Current status
  - `delivery_date` - Scheduled delivery date
  - `delivery_time_slot` - Time slot (morning/afternoon/evening)
  - `delivery_notes` - Driver notes
  - `proof_of_delivery` - JSONB proof data
  - `delivered_at` - Actual delivery timestamp

### 2. `orders`
- Main order information
- Updated when delivery status changes
- Fields:
  - `status` - Order status
  - `production_status` - Production/shipping status
  - `delivered_at` - Delivery timestamp

### 3. `shipping`
- Shipping information
- Updated with delivery status
- Fields:
  - `status` - Shipping status
  - `actual_delivery_date` - Actual delivery date

### 4. `users`
- User profiles (drivers and customers)
- Used for displaying customer information

---

## Status Flow Diagram

```
┌─────────────────────┐
│ ready_for_delivery  │
└──────────┬──────────┘
           │
           │ Update Status
           ▼
┌─────────────────────┐
│  out_for_delivery   │
└──────────┬──────────┘
           │
           │ Update Status
           ▼
┌─────────────────────┐
│     delivered       │
└──────────┬──────────┘
           │
           │ Automatic
           ▼
┌─────────────────────┐
│     completed       │
└─────────────────────┘
```

---

## Key Features

### 1. Real-time Updates
- All status updates are immediately reflected
- Pull-to-refresh on assignments list
- Auto-reload after status updates

### 2. Error Handling
- Comprehensive error messages
- Debug logging for troubleshooting
- User-friendly error displays

### 3. Data Validation
- Status transition validation
- Required field checks
- Driver assignment verification

### 4. Debug Logging
All operations include debug print statements:
- Loading assignments
- Updating status
- Error occurrences
- Data transformations

Debug format: `[ClassName] Message`

---

## API Methods

### DeliveryService Methods

1. **getAssignments({String? status})**
   - Loads all assignments for logged-in driver
   - Optional status filter
   - Returns list of assignments with order details

2. **updateDeliveryStatus({required String orderId, required String nextStatus, String? notes})**
   - Updates delivery status
   - Validates status transitions
   - Updates multiple tables atomically
   - Handles timestamps and production status

3. **getAssignmentsPendingProof()**
   - Gets assignments that need proof of delivery
   - Filters by assignments without proof

4. **submitProofOfDelivery({required String assignmentId, String? photoUrl, String? signature, String? notes})**
   - Submits proof of delivery
   - Stores proof in JSONB format
   - Updates all related statuses

5. **allowedNextStatuses(String? currentStatus)**
   - Returns list of allowed next statuses
   - Based on current status

6. **recommendedNextStatus(String? currentStatus)**
   - Returns the recommended next status
   - Usually the first allowed transition

---

## UI Components

### Home Dashboard
- Statistics cards (Total, Ready, In Transit, Delivered)
- Quick action buttons
- Sidebar navigation (desktop)
- Bottom navigation (mobile)

### Assignments List
- Filter dropdown
- Assignment cards with key information
- Status badges
- Refresh indicator
- Empty state handling

### Assignment Detail
- Customer information section
- Delivery address display
- Order items list
- Status update form
- Delivery notes input
- Proof of delivery display

---

## Error Handling

### Common Errors

1. **Authentication Error**
   - Driver not logged in
   - Session expired
   - Solution: Redirect to login

2. **Assignment Not Found**
   - Assignment ID invalid
   - Assignment not assigned to driver
   - Solution: Show error message, allow retry

3. **Invalid Status Transition**
   - Trying to skip statuses
   - Invalid next status
   - Solution: Show validation error, highlight allowed options

4. **Network Errors**
   - Connection timeout
   - API failures
   - Solution: Show error message, allow retry

All errors are logged with stack traces for debugging.

---

## Testing Checklist

- [X] Login as delivery driver
- [X] View dashboard statistics
- [X] Load assignments list
- [ ] Filter assignments by status
- [X] Update status from ready_for_delivery to out_for_delivery
- [ ] Update status from out_for_delivery to delivered
- [ ] Add delivery notes
- [ ] Submit proof of delivery
- [ ] Verify all tables updated correctly
- [ ] Test error handling (invalid transitions, network errors)
- [ ] Test refresh functionality
- [ ] Test on mobile and desktop layouts

---

## Future Enhancements

1. **GPS Tracking**
   - Track driver location
   - Show delivery route
   - Estimate arrival time

2. **Photo Upload**
   - Capture delivery photos
   - Upload to storage
   - Display in proof

3. **Signature Capture**
   - Digital signature pad
   - Store signature image
   - Customer confirmation

4. **Delivery History**
   - View past deliveries
   - Delivery statistics
   - Performance metrics

5. **Push Notifications**
   - New assignment alerts
   - Status update confirmations
   - Important messages

---

## Debug Logging

All operations log debug information:
- Method entry/exit
- Parameters received
- Database queries
- Status changes
- Errors with stack traces

Example log format:
```
[DeliveryService] Loading assignments for driver: {driver_id}
[DeliveryService] Found 5 assignments
[DeliveryService] Updating order {order_id} -> out_for_delivery
[DeliveryService] Status updated successfully
```

---

## Navigation Flow

```
Home Dashboard
    ├── Assigned Deliveries List
    │   └── Assignment Detail
    │       ├── Update Status
    │       └── Submit Proof
    ├── Update Delivery Status (redirects to list)
    └── Submit Proof (redirects to list)
```

---

## Summary

The delivery driver flow provides a complete solution for drivers to:
1. View their assigned deliveries
2. Track delivery status
3. Update delivery progress
4. Submit proof of delivery
5. Manage delivery information

All operations include comprehensive error handling and debug logging for troubleshooting and development.











































