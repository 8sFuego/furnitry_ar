-- ============================================================================
-- Create Admin Registration Function
-- This function bypasses RLS and handles admin registration securely
-- Run this in Supabase SQL Editor
-- ============================================================================

-- Create or replace the function
CREATE OR REPLACE FUNCTION public.create_admin_user(
    p_email TEXT,
    p_full_name TEXT,
    p_phone_number TEXT DEFAULT NULL,
    p_role TEXT DEFAULT 'admin'
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_user_id UUID;
BEGIN
    -- Get the current authenticated user's ID
    v_user_id := auth.uid();
    
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'User must be authenticated';
    END IF;
    
    -- Delete customer record if exists (created by trigger)
    DELETE FROM public.customers WHERE id = v_user_id;
    
    -- Convert empty string to NULL for phone_number
    IF p_phone_number = '' THEN
        p_phone_number := NULL;
    END IF;
    
    -- Insert or update admin record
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
GRANT EXECUTE ON FUNCTION public.create_admin_user(TEXT, TEXT, TEXT, TEXT) TO authenticated;

-- Verify the function was created
SELECT 
    routine_name,
    routine_type
FROM information_schema.routines
WHERE routine_schema = 'public'
  AND routine_name = 'create_admin_user';

