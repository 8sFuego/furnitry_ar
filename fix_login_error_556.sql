-- Fix Login Error 556 - Diagnostic and Fix Script
-- This error typically occurs when:
-- 1. The users table doesn't exist
-- 2. The handle_new_user trigger is failing
-- 3. RLS policies are blocking access
-- 4. The user profile doesn't exist in the users table

-- Step 1: Check if users table exists
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'users') THEN
        RAISE NOTICE 'ERROR: users table does not exist!';
        RAISE NOTICE 'Please run migrate_to_role_based_system.sql first.';
    ELSE
        RAISE NOTICE '✓ users table exists';
    END IF;
END $$;

-- Step 2: Create trigger if it doesn't exist (using dynamic SQL)
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_trigger 
        WHERE tgname = 'on_auth_user_created'
    ) THEN
        RAISE NOTICE 'WARNING: on_auth_user_created trigger does not exist!';
        RAISE NOTICE 'Creating trigger...';
        
        -- Use EXECUTE for dynamic DDL
        EXECUTE 'CREATE TRIGGER on_auth_user_created
            AFTER INSERT ON auth.users
            FOR EACH ROW EXECUTE FUNCTION public.handle_new_user()';
            
        RAISE NOTICE '✓ Trigger created';
    ELSE
        RAISE NOTICE '✓ Trigger exists';
    END IF;
END $$;

-- Step 3: Check if handle_new_user function exists
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_proc 
        WHERE proname = 'handle_new_user' 
        AND pronamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public')
    ) THEN
        RAISE NOTICE 'ERROR: handle_new_user function does not exist!';
        RAISE NOTICE 'Please run migrate_to_role_based_system.sql to create it.';
    ELSE
        RAISE NOTICE '✓ handle_new_user function exists';
    END IF;
END $$;

-- Step 4: Ensure RLS is enabled on users table
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_tables 
        WHERE schemaname = 'public' 
        AND tablename = 'users' 
        AND rowsecurity = true
    ) THEN
        RAISE NOTICE '✓ RLS is enabled on users table';
    ELSE
        RAISE NOTICE 'WARNING: RLS is not enabled on users table';
        RAISE NOTICE 'Enabling RLS...';
        EXECUTE 'ALTER TABLE public.users ENABLE ROW LEVEL SECURITY';
        RAISE NOTICE '✓ RLS enabled';
    END IF;
END $$;

-- Step 5: Create RLS policies if they don't exist
DO $$
BEGIN
    -- Check and create SELECT policy
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'public' 
        AND tablename = 'users'
        AND policyname = 'Users can view own profile'
    ) THEN
        RAISE NOTICE 'Creating SELECT policy...';
        EXECUTE 'CREATE POLICY "Users can view own profile"
            ON public.users
            FOR SELECT
            USING (auth.uid() = id)';
        RAISE NOTICE '✓ SELECT policy created';
    ELSE
        RAISE NOTICE '✓ SELECT policy exists';
    END IF;
    
    -- Check and create UPDATE policy
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'public' 
        AND tablename = 'users'
        AND policyname = 'Users can update own profile'
    ) THEN
        RAISE NOTICE 'Creating UPDATE policy...';
        EXECUTE 'CREATE POLICY "Users can update own profile"
            ON public.users
            FOR UPDATE
            USING (auth.uid() = id)';
        RAISE NOTICE '✓ UPDATE policy created';
    ELSE
        RAISE NOTICE '✓ UPDATE policy exists';
    END IF;
END $$;

-- Step 6: Fix missing user profiles for existing users
-- This creates profiles for users who can log in but don't have a profile
DO $$
DECLARE
    missing_user RECORD;
    user_count INTEGER := 0;
BEGIN
    -- Find auth users without a profile in users table
    FOR missing_user IN
        SELECT au.id, au.email, COALESCE(au.raw_user_meta_data->>'full_name', '') as full_name, COALESCE(au.raw_user_meta_data->>'role', 'customer') as role
        FROM auth.users au
        LEFT JOIN public.users u ON au.id = u.id
        WHERE u.id IS NULL
    LOOP
        -- Insert missing profile
        INSERT INTO public.users (id, email, full_name, role, is_active, created_at, updated_at)
        VALUES (
            missing_user.id,
            missing_user.email,
            missing_user.full_name,
            missing_user.role::TEXT,
            true,
            NOW(),
            NOW()
        )
        ON CONFLICT (id) DO NOTHING;
        
        user_count := user_count + 1;
    END LOOP;
    
    IF user_count > 0 THEN
        RAISE NOTICE '✓ Created % missing user profile(s)', user_count;
    ELSE
        RAISE NOTICE '✓ All users have profiles';
    END IF;
END $$;

-- Step 7: Recreate handle_new_user function with SECURITY DEFINER
-- This ensures it always has the correct security settings
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
DECLARE
    user_role TEXT;
    user_full_name TEXT;
    user_phone TEXT;
BEGIN
    -- Get role from metadata, default to 'customer'
    user_role := COALESCE(NEW.raw_user_meta_data->>'role', 'customer');
    user_full_name := COALESCE(NEW.raw_user_meta_data->>'full_name', '');
    user_phone := NEW.raw_user_meta_data->>'phone_number';
    
    -- Insert into unified users table with all available data
    INSERT INTO public.users (id, email, full_name, phone_number, role)
    VALUES (
        NEW.id,
        NEW.email,
        user_full_name,
        user_phone,
        user_role
    )
    ON CONFLICT (id) DO UPDATE
    SET 
        email = EXCLUDED.email,
        full_name = COALESCE(EXCLUDED.full_name, users.full_name),
        phone_number = COALESCE(EXCLUDED.phone_number, users.phone_number),
        role = COALESCE(EXCLUDED.role, users.role);
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Step 8: Grant necessary permissions
GRANT SELECT, INSERT, UPDATE ON public.users TO authenticated;
GRANT EXECUTE ON FUNCTION public.handle_new_user() TO authenticated;

-- Final summary
DO $$
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Diagnostic and fix complete!';
    RAISE NOTICE 'If errors persist, check Supabase logs for detailed error messages.';
    RAISE NOTICE '========================================';
END $$;
