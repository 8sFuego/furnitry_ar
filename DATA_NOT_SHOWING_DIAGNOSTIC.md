# Data Not Showing - Diagnostic Guide

## Problem Summary
Data from the database is not showing in these screens:
1. **My Addresses** - Shows "No addresses yet"
2. **My Orders** - Shows "No orders yet"
3. **My Custom Designs** - Shows "No custom designs yet"
4. **My Warranties** - Shows "No warranties found"
5. **Rate & Review Products** - Shows "No Completed Orders"

## Root Cause Analysis

### How Data Fetching Works

All services use `_supabase.auth.currentUser?.id` to get the current authenticated user ID and filter data by:
- **Addresses**: `user_id = currentUserId`
- **Orders**: `customer_id = currentUserId`
- **Custom Designs**: `customer_id = currentUserId`
- **Warranties**: `customer_id = currentUserId`

### RLS (Row Level Security) Policies

The database has RLS policies that check:
- **addresses**: `auth.uid() = user_id`
- **orders**: `auth.uid() = customer_id`
- **warranties**: `auth.uid() = customer_id`
- **custom_designs**: `auth.uid() = customer_id`

## Most Likely Issues

### Issue 1: User ID Mismatch
The data in your database has `customer_id`/`user_id` values that **don't match** the currently authenticated user's `auth.uid()`.

**This happens when:**
- Data was inserted with a different user ID
- You're logged in with a different account than the one that created the data
- There's a mismatch between `auth.users` table ID and `public.users` table ID

### Issue 2: User Not Properly Authenticated
The `currentUserId` is `null`, meaning the user is not authenticated.

### Issue 3: RLS Policies Blocking Access
The RLS policies are too restrictive or there's an issue with the `auth.uid()` function.

## Diagnostic SQL Queries

Run these queries in your Supabase SQL Editor to diagnose the issue:

### 1. Check Current Authenticated User
```sql
-- This shows the current authenticated user (run this while logged in)
SELECT auth.uid() as current_user_id;
```

### 2. Check User IDs in Data Tables
```sql
-- Check what user_ids exist in addresses table
SELECT DISTINCT user_id, COUNT(*) as count 
FROM public.addresses 
GROUP BY user_id;

-- Check what customer_ids exist in orders table
SELECT DISTINCT customer_id, COUNT(*) as count 
FROM public.orders 
GROUP BY customer_id;

-- Check what customer_ids exist in custom_designs table
SELECT DISTINCT customer_id, COUNT(*) as count 
FROM public.custom_designs 
GROUP BY customer_id;

-- Check what customer_ids exist in warranties table
SELECT DISTINCT customer_id, COUNT(*) as count 
FROM public.warranties 
GROUP BY customer_id;
```

### 3. Check if Your User ID Matches Data
```sql
-- Replace 'YOUR_USER_ID_HERE' with the result from query #1
-- This checks if your user ID has any addresses
SELECT COUNT(*) as address_count 
FROM public.addresses 
WHERE user_id = auth.uid();

-- This checks if your user ID has any orders
SELECT COUNT(*) as order_count 
FROM public.orders 
WHERE customer_id = auth.uid();

-- This checks if your user ID has any custom designs
SELECT COUNT(*) as custom_design_count 
FROM public.custom_designs 
WHERE customer_id = auth.uid();

-- This checks if your user ID has any warranties
SELECT COUNT(*) as warranty_count 
FROM public.warranties 
WHERE customer_id = auth.uid();
```

### 4. Check if User Exists in public.users Table
```sql
-- Check if your authenticated user exists in public.users table
SELECT id, email, full_name, role 
FROM public.users 
WHERE id = auth.uid();
```

### 5. Check RLS Policies
```sql
-- Check if RLS is enabled on tables
SELECT tablename, rowsecurity 
FROM pg_tables 
WHERE schemaname = 'public' 
AND tablename IN ('addresses', 'orders', 'custom_designs', 'warranties');

-- Check existing RLS policies
SELECT tablename, policyname, cmd, qual 
FROM pg_policies 
WHERE schemaname = 'public' 
AND tablename IN ('addresses', 'orders', 'custom_designs', 'warranties')
ORDER BY tablename, policyname;
```

## Solutions

### Solution 1: Fix User ID Mismatch

If the data exists but has different user IDs, you need to update the data to match your current user ID:

```sql
-- ⚠️ WARNING: Only run this if you're sure you want to reassign data to your current user
-- Replace 'OLD_USER_ID' with the user_id/customer_id from your data

-- Update addresses
UPDATE public.addresses 
SET user_id = auth.uid() 
WHERE user_id = 'OLD_USER_ID';

-- Update orders
UPDATE public.orders 
SET customer_id = auth.uid() 
WHERE customer_id = 'OLD_USER_ID';

-- Update custom_designs
UPDATE public.custom_designs 
SET customer_id = auth.uid() 
WHERE customer_id = 'OLD_USER_ID';

-- Update warranties
UPDATE public.warranties 
SET customer_id = auth.uid() 
WHERE customer_id = 'OLD_USER_ID';
```

### Solution 2: Ensure User Exists in public.users Table

If your authenticated user doesn't exist in `public.users`, create it:

```sql
-- Insert user if doesn't exist (replace with your actual user details)
INSERT INTO public.users (id, email, full_name, role)
VALUES (
    auth.uid(),
    'your-email@example.com',  -- Replace with your email
    'Your Name',              -- Replace with your name
    'customer'                -- Replace with your role
)
ON CONFLICT (id) DO NOTHING;
```

### Solution 3: Check Authentication in App

Add debug logging to verify the user is authenticated:

1. Open `lib/services/address_service.dart`
2. Add this at the start of `getUserAddresses()`:
```dart
print('Current User ID: ${currentUserId}');
if (currentUserId == null) {
  print('ERROR: User not authenticated!');
}
```

3. Do the same for other services (order_service, custom_design_service, warranty_service)

### Solution 4: Verify RLS Policies

If RLS policies are missing or incorrect, recreate them:

```sql
-- Addresses RLS
ALTER TABLE public.addresses ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own addresses" ON public.addresses;
CREATE POLICY "Users can view own addresses"
    ON public.addresses FOR SELECT
    USING (auth.uid() = user_id);

-- Orders RLS
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own orders" ON public.orders;
CREATE POLICY "Users can view own orders"
    ON public.orders FOR SELECT
    USING (auth.uid() = customer_id);

-- Custom Designs RLS
ALTER TABLE public.custom_designs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own custom designs" ON public.custom_designs;
CREATE POLICY "Users can view own custom designs"
    ON public.custom_designs FOR SELECT
    USING (auth.uid() = customer_id);

-- Warranties RLS
ALTER TABLE public.warranties ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Customers can view own warranties" ON public.warranties;
CREATE POLICY "Customers can view own warranties"
    ON public.warranties FOR SELECT
    USING (auth.uid() = customer_id);
```

## Quick Test

Run this complete diagnostic query:

```sql
-- Complete diagnostic query
SELECT 
    'Current Auth User' as check_type,
    auth.uid()::text as value,
    NULL::bigint as count
UNION ALL
SELECT 
    'Addresses Count' as check_type,
    NULL as value,
    (SELECT COUNT(*) FROM public.addresses WHERE user_id = auth.uid()) as count
UNION ALL
SELECT 
    'Orders Count' as check_type,
    NULL as value,
    (SELECT COUNT(*) FROM public.orders WHERE customer_id = auth.uid()) as count
UNION ALL
SELECT 
    'Custom Designs Count' as check_type,
    NULL as value,
    (SELECT COUNT(*) FROM public.custom_designs WHERE customer_id = auth.uid()) as count
UNION ALL
SELECT 
    'Warranties Count' as check_type,
    NULL as value,
    (SELECT COUNT(*) FROM public.warranties WHERE customer_id = auth.uid()) as count
UNION ALL
SELECT 
    'User in public.users' as check_type,
    CASE WHEN EXISTS (SELECT 1 FROM public.users WHERE id = auth.uid()) 
         THEN 'YES' ELSE 'NO' END as value,
    NULL as count;
```

## Next Steps

1. **Run the diagnostic queries** to identify the exact issue
2. **Check the console logs** in your Flutter app for any error messages
3. **Verify authentication** - make sure you're logged in with the correct account
4. **Apply the appropriate solution** based on the diagnostic results

## Common Scenarios

### Scenario 1: Data exists but user ID doesn't match
- **Symptom**: Diagnostic shows data exists but count queries return 0
- **Solution**: Update data to use your current user ID (Solution 1)

### Scenario 2: User not in public.users table
- **Symptom**: "User in public.users" returns NO
- **Solution**: Insert user into public.users table (Solution 2)

### Scenario 3: Not authenticated
- **Symptom**: "Current Auth User" returns NULL
- **Solution**: Log out and log back in, check authentication flow

### Scenario 4: RLS policies missing
- **Symptom**: Data exists, user ID matches, but still can't see data
- **Solution**: Recreate RLS policies (Solution 4)


















