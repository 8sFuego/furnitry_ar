-- Fix RLS policies for password reset function
-- This ensures the function can access the users table even with RLS enabled

-- First, check if users table exists and has RLS enabled
DO $$
BEGIN
    -- Check if users table exists
    IF EXISTS (
        SELECT 1 
        FROM information_schema.tables 
        WHERE table_schema = 'public' 
        AND table_name = 'users'
    ) THEN
        -- Check if RLS is enabled
        IF EXISTS (
            SELECT 1 
            FROM pg_tables 
            WHERE schemaname = 'public' 
            AND tablename = 'users'
            AND rowsecurity = true
        ) THEN
            -- Note: SECURITY DEFINER functions should bypass RLS
            -- If the function still fails, check Supabase logs for the actual error
            -- The function should work without additional policies if SECURITY DEFINER is set correctly
            RAISE NOTICE 'RLS is enabled on users table. SECURITY DEFINER function should bypass RLS.';
        ELSE
            RAISE NOTICE 'RLS is not enabled on users table';
        END IF;
    ELSE
        RAISE NOTICE 'Users table does not exist';
    END IF;
END $$;

-- Ensure the function has proper permissions
GRANT EXECUTE ON FUNCTION public.get_user_email_by_phone(TEXT) TO anon, authenticated;

-- Verify the function exists
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 
        FROM pg_proc p
        JOIN pg_namespace n ON p.pronamespace = n.oid
        WHERE n.nspname = 'public' 
        AND p.proname = 'get_user_email_by_phone'
    ) THEN
        RAISE NOTICE 'Function get_user_email_by_phone exists';
    ELSE
        RAISE NOTICE 'Function get_user_email_by_phone does not exist. Please run supabase_password_reset_function.sql first.';
    END IF;
END $$;

