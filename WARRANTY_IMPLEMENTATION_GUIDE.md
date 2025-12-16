# Automatic Warranty Creation Implementation Guide

## Overview
This system automatically creates 4 warranty tiers for each order item when an order status changes to "delivered". Warranties are visible to both customers and admins.

## Warranty Tiers

### 1. 7-Day Replacement Warranty
- **Period**: 7 days from delivery date
- **Type**: `replacement`
- **Covers**: Item arrives damaged, visible factory defects, wrong item/missing parts, major scratches/dents/cracks, furniture doesn't match photos/specifications
- **Excludes**: Change of mind, damage from misuse or assembly error

### 2. 30-Day Functional Warranty
- **Period**: 30 days from delivery date
- **Type**: `functional`
- **Covers**: Wobbly/unstable legs, misaligned parts, drawer slide problems, loose screws/joints, early wood warping
- **Resolution**: Repair service or replacement

### 3. 6-Month Structural Warranty
- **Period**: 6 months from delivery date
- **Type**: `structural`
- **Covers**: Broken frame/joints, cracked/detached wood panels, damaged slats/support beams, hardware defects (hinges, slides, connectors)
- **Excludes**: Water/moisture/heat damage, overloading, natural wear and tear

### 4. 1-Year Manufacturer Warranty
- **Period**: 1 year from delivery date
- **Type**: `manufacturer`
- **Covers**: Structural failure under normal use, severe warping/cracking, rusting of metal parts, defective welding/joinery
- **Excludes**: Accidents, drops, improper handling, weather exposure, stains/discoloration from normal use

## Database Changes

### 1. Updated Warranty Type Constraint
The `warranties.warranty_type` constraint now includes:
- `replacement` (7-day)
- `functional` (30-day)
- `structural` (6-month)
- `manufacturer` (1-year)
- Plus existing: `standard`, `extended`, `premium`

### 2. Automatic Warranty Creation Trigger
- **Trigger**: `trigger_create_warranties_on_delivery`
- **Fires**: When `orders.status` changes to `'delivered'`
- **Function**: `create_warranties_for_delivered_order()`
- **Behavior**: Creates 4 warranty records per order item (if they don't already exist)

### 3. Warranty Start Date
- Uses `orders.delivered_at` if available
- Falls back to `CURRENT_DATE` if `delivered_at` is null
- Automatically sets `delivered_at` if missing

## How It Works

1. **Order Delivery**: When a driver marks delivery as complete:
   - `delivery_assignments.status` → `'delivered'`
   - Trigger `update_order_status_from_delivery()` fires
   - Updates `orders.status` → `'delivered'` and sets `orders.delivered_at`

2. **Warranty Creation**: When `orders.status` changes to `'delivered'`:
   - Trigger `trigger_create_warranties_on_delivery` fires
   - Function `create_warranties_for_delivered_order()` executes
   - For each order item, creates 4 warranty records (if they don't exist)
   - Each warranty has appropriate coverage description and terms

3. **Warranty Display**:
   - **Customers**: Can view warranties via `WarrantyService.getCustomerWarranties()`
   - **Admins**: Can view all warranties via `AdminWarrantyService.getAllWarranties()`
   - Warranties are automatically linked to orders, order items, and furniture

## Installation

1. **Run the migration**:
   ```sql
   -- Run this in Supabase SQL Editor
   -- File: auto_warranty_creation_migration.sql
   ```

2. **Verify trigger exists**:
   ```sql
   SELECT * FROM pg_trigger WHERE tgname = 'trigger_create_warranties_on_delivery';
   ```

3. **Test with a delivered order**:
   - Update an order status to 'delivered'
   - Check that 4 warranties per order item are created

## Backfilling Existing Orders (Optional)

If you have existing delivered orders without warranties, you can manually create them by:

1. Uncommenting the backfill section in the migration file
2. Running it once
3. Re-commenting it to prevent duplicate warranties

## Warranty Status

- **Active**: Warranty is valid (current date < warranty_end_date)
- **Expired**: Warranty has passed its end date
- **Voided**: Warranty was cancelled/voided
- **Cancelled**: Warranty was cancelled

## Warranty Claims

Customers can file warranty claims via:
- `WarrantyService.createWarrantyClaim()`
- UI: Warranty Claim Form Screen

Admins can manage claims via:
- `AdminWarrantyService.updateWarrantyClaimStatus()`
- UI: Warranties Management Screen

## Notes

- Warranties are created **once per order item** - the trigger checks for existing warranties to prevent duplicates
- Warranty start date is based on `orders.delivered_at` or current date
- All warranties are set to `status = 'active'` when created
- Warranty expiration is handled automatically by checking `warranty_end_date`

## Troubleshooting

### Warranties not being created
1. Check if trigger exists: `SELECT * FROM pg_trigger WHERE tgname = 'trigger_create_warranties_on_delivery';`
2. Verify order status is 'delivered': `SELECT status, delivered_at FROM orders WHERE id = '...';`
3. Check for existing warranties: `SELECT * FROM warranties WHERE order_id = '...';`
4. Review trigger logs in Supabase dashboard

### Duplicate warranties
- The trigger checks for existing warranties before creating new ones
- If duplicates exist, they were likely created before the trigger was added
- You can manually delete duplicates or add a unique constraint

## Related Files

- `auto_warranty_creation_migration.sql` - Main migration file
- `warranty_system_migration.sql` - Original warranty system setup
- `lib/services/warranty_service.dart` - Customer warranty service
- `lib/services/admin_warranty_service.dart` - Admin warranty service
- `lib/screens/warranty_detail_screen.dart` - Customer warranty view
- `lib/screens/admin/warranties_management_screen.dart` - Admin warranty management








































