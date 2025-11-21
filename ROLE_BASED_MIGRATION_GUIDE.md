# Role-Based System Migration Guide

This guide explains how to migrate from separate user tables (`customers`, `admins`, etc.) to a unified role-based `users` table.

## Benefits of Role-Based System

1. **Simplified Architecture**: One table instead of five
2. **Easier Role Management**: Change roles without moving data
3. **Unified Queries**: Single source of truth for all users
4. **Better RLS Policies**: Role-based access control is cleaner
5. **Easier Maintenance**: Less code duplication

## Migration Steps

### Step 1: Run the Migration SQL

Run `migrate_to_role_based_system.sql` in Supabase SQL Editor. This will:

1. Create the unified `users` table
2. Migrate all existing data from separate tables
3. Set up RLS policies
4. Create helper functions
5. Update foreign key references

### Step 2: Update Your Flutter Code

The code has been updated to use the new `UserService`:

- ✅ `lib/services/user_service.dart` - Unified user service
- ✅ `lib/services/admin_service.dart` - Now uses `UserService`

### Step 3: Update Other Services

You'll need to update any services that reference the old tables:

**Before:**
```dart
final customer = await _supabase
    .from('customers')
    .select()
    .eq('id', userId)
    .single();
```

**After:**
```dart
final user = await _supabase
    .from('users')
    .select()
    .eq('id', userId)
    .eq('role', 'customer')
    .single();
```

### Step 4: Update Foreign Key Queries

Any queries that join with user tables need to be updated:

**Before:**
```dart
final orders = await _supabase
    .from('orders')
    .select('*, customers(*)')
    .eq('customer_id', userId);
```

**After:**
```dart
final orders = await _supabase
    .from('orders')
    .select('*, users!orders_customer_id_fkey(*)')
    .eq('customer_id', userId);
```

### Step 5: Test Everything

1. Test customer registration and login
2. Test admin registration and login
3. Test role checks
4. Test profile updates
5. Test all features that reference users

### Step 6: Clean Up (Optional)

Once everything works, you can drop the old tables:

```sql
DROP TABLE IF EXISTS public.customers CASCADE;
DROP TABLE IF EXISTS public.admins CASCADE;
DROP TABLE IF EXISTS public.quality_controllers CASCADE;
DROP TABLE IF EXISTS public.production_team CASCADE;
DROP TABLE IF EXISTS public.delivery_drivers CASCADE;
```

## Role Values

The system supports these roles:

- `customer` - Regular customers (default)
- `admin` - Administrators
- `super_admin` - Super administrators
- `quality_controller` - Quality control staff
- `production_team` - Production staff
- `delivery_driver` - Delivery drivers

## Role-Specific Data

Role-specific fields are stored in the `role_data` JSONB column:

**Admin:**
```json
{
  "admin_role": "admin" // or "super_admin"
}
```

**Production Team:**
```json
{
  "department": "woodworking" // or "upholstery", "finishing"
}
```

**Delivery Driver:**
```json
{
  "license_number": "DL123456",
  "vehicle_info": {
    "type": "truck",
    "plate_number": "ABC-123",
    "capacity": "1000kg"
  }
}
```

## Helper Functions

The migration creates two helper functions:

### `get_user_role(user_id UUID)`
Returns the role of a user.

### `has_role(required_role TEXT, user_id UUID)`
Checks if a user has a specific role. For `admin`, it also returns true for `super_admin`.

## RLS Policies

The migration sets up these RLS policies:

1. **Users can view own profile** - Users can see their own data
2. **Users can update own profile** - Users can update their own data
3. **Users can insert own profile** - For registration
4. **Admins can view all users** - Admins can see all users
5. **Admins can update all users** - Admins can update any user

## Troubleshooting

### Error: "relation users does not exist"
- Make sure you ran the migration SQL script

### Error: "permission denied for table users"
- Check that RLS policies are set up correctly
- Verify the user is authenticated

### Error: "foreign key constraint fails"
- Make sure all foreign key references were updated
- Check that the referenced user exists in the `users` table

### Data not showing up
- Verify data was migrated correctly
- Check RLS policies aren't blocking access
- Ensure role filters are correct in queries

## Rollback Plan

If you need to rollback:

1. The old tables still exist (unless you dropped them)
2. You can restore data from backups
3. Revert the Flutter code changes
4. The migration script uses `ON CONFLICT DO NOTHING`, so running it multiple times is safe

