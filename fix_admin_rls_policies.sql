-- ============================================================================
-- Fix RLS Policies for Admin Registration
-- Run this script in Supabase SQL Editor
-- ============================================================================

-- Step 1: Drop existing policies if they exist
DROP POLICY IF EXISTS "Admins can view all admins" ON public.admins;
DROP POLICY IF EXISTS "Admins can update own admin profile" ON public.admins;
DROP POLICY IF EXISTS "Users can insert own admin record" ON public.admins;

-- Step 2: Ensure RLS is enabled
ALTER TABLE public.admins ENABLE ROW LEVEL SECURITY;

-- Step 3: Create policy to allow users to insert their own admin record
-- This is needed for registration
CREATE POLICY "Users can insert own admin record"
    ON public.admins FOR INSERT
    WITH CHECK (auth.uid() = id);

-- Step 4: Recreate view policy
CREATE POLICY "Admins can view all admins"
    ON public.admins FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.admins
            WHERE id = auth.uid()
        )
    );

-- Step 5: Recreate update policy
CREATE POLICY "Admins can update own admin profile"
    ON public.admins FOR UPDATE
    USING (auth.uid() = id);

-- ============================================================================
-- Alternative: Use a database function with SECURITY DEFINER
-- This is more secure and recommended for production
-- ============================================================================

-- Create function to handle admin registration
CREATE OR REPLACE FUNCTION public.create_admin_user(
    p_email TEXT,
    p_full_name TEXT,
    p_phone_number TEXT DEFAULT NULL,
    p_role TEXT DEFAULT 'admin'
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_user_id UUID;
BEGIN
    -- Get the current authenticated user's ID
    v_user_id := auth.uid();
    
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'User must be authenticated';
    END IF;
    
    -- Delete customer record if exists
    DELETE FROM public.customers WHERE id = v_user_id;
    
    -- Insert admin record
    INSERT INTO public.admins (id, email, full_name, phone_number, role, is_active)
    VALUES (v_user_id, p_email, p_full_name, p_phone_number, p_role, true)
    ON CONFLICT (id) DO UPDATE
    SET 
        email = EXCLUDED.email,
        full_name = EXCLUDED.full_name,
        phone_number = EXCLUDED.phone_number,
        role = EXCLUDED.role,
        is_active = true,
        updated_at = NOW();
    
    RETURN v_user_id;
END;
$$;

-- Grant execute permission to authenticated users
GRANT EXECUTE ON FUNCTION public.create_admin_user TO authenticated;

