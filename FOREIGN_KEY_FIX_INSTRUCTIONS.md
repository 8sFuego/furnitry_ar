# Fix Foreign Key Error 42P17 - Instructions

## Problem
Error code 42P17 occurs when foreign key constraints reference tables that don't exist or have incorrect relationships. This happens because:
- Foreign keys still reference old tables (`customers`, `admins`, `quality_controllers`, etc.)
- The unified `users` table exists but foreign keys haven't been updated
- Constraint names or column types don't match

## Solution

### Step 1: Run the Fix Script
Run `fix_all_foreign_keys.sql` in Supabase SQL Editor. This script will:
1. Drop all existing foreign key constraints that reference old tables
2. Recreate them pointing to the `users` table
3. Verify all foreign keys were created correctly

### Step 2: Verify the Fix
After running the script, check the output. You should see:
- Multiple "Created FK" notices
- A list of all foreign keys pointing to `users` table

### Step 3: Test Your Application
1. Try creating a new order
2. Try creating a payment
3. Try accessing admin features
4. Check if any errors still occur

## What Tables Are Updated

### Customer-Related Tables:
- `cart` → `customer_id` → `users.id`
- `orders` → `customer_id` → `users.id`
- `payments` → `customer_id` → `users.id`
- `custom_designs` → `customer_id` → `users.id`
- `stock_requests` → `customer_id` → `users.id`
- `returns` → `customer_id` → `users.id`
- `reviews` → `customer_id` → `users.id`
- `conversations` → `customer_id` → `users.id`
- `user_preferences` → `customer_id` → `users.id`

### Role-Specific Tables:
- `quality_checks` → `quality_controller_id` → `users.id`
- `production_orders` → `assigned_to` → `users.id`
- `material_requests` → `requested_by` → `users.id`
- `delivery_assignments` → `driver_id` → `users.id`

## Troubleshooting

### If the script fails:
1. Check if the `users` table exists
2. Verify all referenced columns exist
3. Check if there's data that violates the foreign key constraint
4. Look at the specific error message for details

### If foreign keys still don't work:
1. Check the constraint names in the verification query
2. Ensure the `users` table has the correct structure
3. Verify that user IDs in related tables exist in `users` table

### Common Issues:
- **Missing users table**: Run `migrate_to_role_based_system.sql` first
- **Data mismatch**: Ensure all user IDs in related tables exist in `users` table
- **Column type mismatch**: UUID columns must match exactly

## Next Steps
After fixing foreign keys:
1. Test all features that use these relationships
2. Verify data integrity
3. Consider dropping old tables if no longer needed (after thorough testing)

