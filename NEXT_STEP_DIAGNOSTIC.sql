-- ============================================================================
-- NEXT STEP: Verify App Authentication vs Database User ID
-- ============================================================================
-- Your user exists in public.users and has data, but the app shows empty screens.
-- This means the app's authenticated user ID doesn't match your database user ID.
-- ============================================================================

-- Step 1: Check what your current authenticated user ID is
SELECT 
    'Current Auth User ID (from Supabase)' as check_type,
    auth.uid()::text as value,
    'This is what the app sees' as description;

-- Step 2: Check what user ID your data belongs to
SELECT 
    'Your Data User ID' as check_type,
    '553e76f8-380d-4484-a28d-17c9d30effc2'::text as value,
    'This is where your data is stored' as description;

-- Step 3: Check if they match
SELECT 
    CASE 
        WHEN auth.uid() = '553e76f8-380d-4484-a28d-17c9d30effc2'::uuid
        THEN 'MATCH - IDs are the same'
        ELSE 'MISMATCH - IDs are different (THIS IS THE PROBLEM!)'
    END as match_status,
    auth.uid()::text as app_user_id,
    '553e76f8-380d-4484-a28d-17c9d30effc2' as data_user_id;

-- Step 4: Check all user IDs in your database that have data
SELECT 
    'Addresses' as table_name,
    user_id,
    COUNT(*) as count
FROM public.addresses
GROUP BY user_id
UNION ALL
SELECT 
    'Orders' as table_name,
    customer_id::text,
    COUNT(*) as count
FROM public.orders
GROUP BY customer_id
UNION ALL
SELECT 
    'Custom Designs' as table_name,
    customer_id::text,
    COUNT(*) as count
FROM public.custom_designs
GROUP BY customer_id
UNION ALL
SELECT 
    'Warranties' as table_name,
    customer_id::text,
    COUNT(*) as count
FROM public.warranties
GROUP BY customer_id
ORDER BY table_name, count DESC;

-- Step 5: Check what email is associated with your current auth user
SELECT 
    'Current Auth User Email' as check_type,
    (SELECT email FROM auth.users WHERE id = auth.uid()) as email,
    (SELECT created_at FROM auth.users WHERE id = auth.uid()) as created_at;

-- Step 6: Check what email is associated with your data user ID
SELECT 
    'Data User Email' as check_type,
    (SELECT email FROM public.users WHERE id = '553e76f8-380d-4484-a28d-17c9d30effc2'::uuid) as email,
    (SELECT created_at FROM public.users WHERE id = '553e76f8-380d-4484-a28d-17c9d30effc2'::uuid) as created_at;

-- Step 7: List all auth users and their corresponding public.users records
SELECT 
    au.id as auth_user_id,
    au.email as auth_email,
    pu.id as public_user_id,
    pu.email as public_email,
    pu.full_name,
    CASE 
        WHEN pu.id IS NULL THEN 'MISSING in public.users'
        WHEN au.id = pu.id THEN 'MATCHES'
        ELSE 'DIFFERENT ID'
    END as status
FROM auth.users au
LEFT JOIN public.users pu ON au.id = pu.id
ORDER BY au.created_at DESC
LIMIT 10;

-- ============================================================================
-- SOLUTION: If IDs don't match, you have two options:
-- ============================================================================

-- OPTION 1: Update your data to use the current auth user ID
-- (Only run this if you want to move data to your current logged-in account)
-- Replace '553e76f8-380d-4484-a28d-17c9d30effc2' with the user ID from Step 4
/*
UPDATE public.addresses 
SET user_id = auth.uid() 
WHERE user_id = '553e76f8-380d-4484-a28d-17c9d30effc2'::uuid;

UPDATE public.orders 
SET customer_id = auth.uid() 
WHERE customer_id = '553e76f8-380d-4484-a28d-17c9d30effc2'::uuid;

UPDATE public.custom_designs 
SET customer_id = auth.uid() 
WHERE customer_id = '553e76f8-380d-4484-a28d-17c9d30effc2'::uuid;

UPDATE public.warranties 
SET customer_id = auth.uid() 
WHERE customer_id = '553e76f8-380d-4484-a28d-17c9d30effc2'::uuid;

UPDATE public.payments 
SET customer_id = auth.uid() 
WHERE customer_id = '553e76f8-380d-4484-a28d-17c9d30effc2'::uuid;
*/

-- OPTION 2: Log in with the account that owns the data
-- (The account with email: charisseuy92@gmail.com)
-- This is the safer option - just log out and log back in with that email


















