-- ============================================================================
-- USER ID MISMATCH DIAGNOSTIC
-- This query helps identify if there's a mismatch between auth.users and public.users
-- ============================================================================

-- Step 1: Check if current authenticated user exists in public.users
SELECT 
    'Current Auth User ID' as check_type,
    auth.uid()::text as value,
    NULL::text as details
UNION ALL
SELECT 
    'User exists in public.users' as check_type,
    CASE 
        WHEN EXISTS (SELECT 1 FROM public.users WHERE id = auth.uid()) 
        THEN 'YES' 
        ELSE 'NO - THIS IS THE PROBLEM!' 
    END as value,
    (SELECT email FROM public.users WHERE id = auth.uid())::text as details
UNION ALL
SELECT 
    'Total addresses in database' as check_type,
    (SELECT COUNT(*)::text FROM public.addresses) as value,
    NULL::text as details
UNION ALL
SELECT 
    'Your addresses count' as check_type,
    (SELECT COUNT(*)::text FROM public.addresses WHERE user_id = auth.uid()) as value,
    NULL::text as details
UNION ALL
SELECT 
    'Addresses with different user_id' as check_type,
    (SELECT COUNT(DISTINCT user_id)::text FROM public.addresses WHERE user_id != auth.uid()) as value,
    (SELECT string_agg(DISTINCT user_id::text, ', ') FROM public.addresses WHERE user_id != auth.uid()) as details
UNION ALL
SELECT 
    'Total orders in database' as check_type,
    (SELECT COUNT(*)::text FROM public.orders) as value,
    NULL::text as details
UNION ALL
SELECT 
    'Your orders count' as check_type,
    (SELECT COUNT(*)::text FROM public.orders WHERE customer_id = auth.uid()) as value,
    NULL::text as details
UNION ALL
SELECT 
    'Orders with different customer_id' as check_type,
    (SELECT COUNT(DISTINCT customer_id)::text FROM public.orders WHERE customer_id != auth.uid()) as value,
    (SELECT string_agg(DISTINCT customer_id::text, ', ') FROM public.orders WHERE customer_id != auth.uid() LIMIT 5) as details
UNION ALL
SELECT 
    'Total custom_designs in database' as check_type,
    (SELECT COUNT(*)::text FROM public.custom_designs) as value,
    NULL::text as details
UNION ALL
SELECT 
    'Your custom_designs count' as check_type,
    (SELECT COUNT(*)::text FROM public.custom_designs WHERE customer_id = auth.uid()) as value,
    NULL::text as details
UNION ALL
SELECT 
    'Custom designs with different customer_id' as check_type,
    (SELECT COUNT(DISTINCT customer_id)::text FROM public.custom_designs WHERE customer_id != auth.uid()) as value,
    (SELECT string_agg(DISTINCT customer_id::text, ', ') FROM public.custom_designs WHERE customer_id != auth.uid() LIMIT 5) as details
UNION ALL
SELECT 
    'Total warranties in database' as check_type,
    (SELECT COUNT(*)::text FROM public.warranties) as value,
    NULL::text as details
UNION ALL
SELECT 
    'Your warranties count' as check_type,
    (SELECT COUNT(*)::text FROM public.warranties WHERE customer_id = auth.uid()) as value,
    NULL::text as details
UNION ALL
SELECT 
    'Warranties with different customer_id' as check_type,
    (SELECT COUNT(DISTINCT customer_id)::text FROM public.warranties WHERE customer_id != auth.uid()) as value,
    (SELECT string_agg(DISTINCT customer_id::text, ', ') FROM public.warranties WHERE customer_id != auth.uid() LIMIT 5) as details;

-- ============================================================================
-- Step 2: Check what user IDs exist in your data tables
-- ============================================================================

-- See all user_ids in addresses
SELECT 
    'Addresses User IDs' as table_name,
    user_id,
    COUNT(*) as record_count,
    MIN(created_at) as first_record,
    MAX(created_at) as last_record
FROM public.addresses
GROUP BY user_id
ORDER BY record_count DESC;

-- See all customer_ids in orders
SELECT 
    'Orders Customer IDs' as table_name,
    customer_id,
    COUNT(*) as record_count,
    MIN(created_at) as first_record,
    MAX(created_at) as last_record
FROM public.orders
GROUP BY customer_id
ORDER BY record_count DESC;

-- See all customer_ids in custom_designs
SELECT 
    'Custom Designs Customer IDs' as table_name,
    customer_id,
    COUNT(*) as record_count,
    MIN(created_at) as first_record,
    MAX(created_at) as last_record
FROM public.custom_designs
GROUP BY customer_id
ORDER BY record_count DESC;

-- See all customer_ids in warranties
SELECT 
    'Warranties Customer IDs' as table_name,
    customer_id,
    COUNT(*) as record_count,
    MIN(created_at) as first_record,
    MAX(created_at) as last_record
FROM public.warranties
GROUP BY customer_id
ORDER BY record_count DESC;

-- ============================================================================
-- Step 3: Check if those user IDs exist in public.users table
-- ============================================================================

-- Check if user IDs from addresses exist in public.users
SELECT 
    a.user_id,
    COUNT(*) as address_count,
    CASE 
        WHEN u.id IS NOT NULL THEN 'EXISTS in public.users'
        ELSE 'MISSING from public.users - PROBLEM!'
    END as user_status,
    u.email,
    u.full_name
FROM public.addresses a
LEFT JOIN public.users u ON a.user_id = u.id
GROUP BY a.user_id, u.id, u.email, u.full_name
ORDER BY address_count DESC;

-- Check if customer IDs from orders exist in public.users
SELECT 
    o.customer_id,
    COUNT(*) as order_count,
    CASE 
        WHEN u.id IS NOT NULL THEN 'EXISTS in public.users'
        ELSE 'MISSING from public.users - PROBLEM!'
    END as user_status,
    u.email,
    u.full_name
FROM public.orders o
LEFT JOIN public.users u ON o.customer_id = u.id
GROUP BY o.customer_id, u.id, u.email, u.full_name
ORDER BY order_count DESC;

-- Check if customer IDs from custom_designs exist in public.users
SELECT 
    cd.customer_id,
    COUNT(*) as design_count,
    CASE 
        WHEN u.id IS NOT NULL THEN 'EXISTS in public.users'
        ELSE 'MISSING from public.users - PROBLEM!'
    END as user_status,
    u.email,
    u.full_name
FROM public.custom_designs cd
LEFT JOIN public.users u ON cd.customer_id = u.id
GROUP BY cd.customer_id, u.id, u.email, u.full_name
ORDER BY design_count DESC;

-- Check if customer IDs from warranties exist in public.users
SELECT 
    w.customer_id,
    COUNT(*) as warranty_count,
    CASE 
        WHEN u.id IS NOT NULL THEN 'EXISTS in public.users'
        ELSE 'MISSING from public.users - PROBLEM!'
    END as user_status,
    u.email,
    u.full_name
FROM public.warranties w
LEFT JOIN public.users u ON w.customer_id = u.id
GROUP BY w.customer_id, u.id, u.email, u.full_name
ORDER BY warranty_count DESC;

-- ============================================================================
-- Step 4: Check if your current auth user matches any data
-- ============================================================================

-- Find which user ID in the database matches your email (if you know it)
-- Replace 'your-email@example.com' with your actual email
SELECT 
    'User matching your email' as check_type,
    u.id::text as user_id,
    u.email,
    u.full_name,
    u.role,
    CASE 
        WHEN u.id = auth.uid() THEN 'MATCHES current auth user'
        ELSE 'DIFFERENT from current auth user'
    END as match_status
FROM public.users u
WHERE u.email = 'your-email@example.com';  -- REPLACE WITH YOUR EMAIL

-- ============================================================================
-- SOLUTION QUERIES (Only run if you've identified the issue)
-- ============================================================================

-- If your user doesn't exist in public.users, create it:
-- (Replace with your actual email and name)
/*
INSERT INTO public.users (id, email, full_name, role)
VALUES (
    auth.uid(),
    'your-email@example.com',
    'Your Name',
    'customer'
)
ON CONFLICT (id) DO UPDATE
SET email = EXCLUDED.email,
    full_name = EXCLUDED.full_name;
*/

-- If data exists with a different user_id, update it to your current user:
-- (Replace 'OLD_USER_ID' with the user_id from the diagnostic queries above)
/*
UPDATE public.addresses 
SET user_id = auth.uid() 
WHERE user_id = 'OLD_USER_ID';

UPDATE public.orders 
SET customer_id = auth.uid() 
WHERE customer_id = 'OLD_USER_ID';

UPDATE public.custom_designs 
SET customer_id = auth.uid() 
WHERE customer_id = 'OLD_USER_ID';

UPDATE public.warranties 
SET customer_id = auth.uid() 
WHERE customer_id = 'OLD_USER_ID';
*/


















