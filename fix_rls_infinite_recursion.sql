-- ============================================================================
-- Fix RLS Infinite Recursion Error (42P17)
-- The issue: Policies on users table query users table, causing infinite loop
-- Solution: Use SECURITY DEFINER functions that bypass RLS
-- ============================================================================

-- Step 1: Drop the problematic policies
DROP POLICY IF EXISTS "Admins can view all users" ON public.users;
DROP POLICY IF EXISTS "Admins can update all users" ON public.users;

-- Step 2: Create a SECURITY DEFINER function to check if user is admin
-- This function bypasses RLS, so it won't cause recursion
CREATE OR REPLACE FUNCTION public.is_admin_user(check_user_id UUID DEFAULT auth.uid())
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    user_role TEXT;
BEGIN
    -- Bypass RLS by using SECURITY DEFINER
    SELECT role INTO user_role
    FROM public.users
    WHERE id = check_user_id AND is_active = true;
    
    RETURN user_role IN ('admin', 'super_admin');
END;
$$;

-- Step 3: Recreate the policies using the function (no recursion!)
CREATE POLICY "Admins can view all users"
    ON public.users FOR SELECT
    USING (
        auth.uid() = id  -- Users can always see themselves
        OR public.is_admin_user()  -- Admins can see everyone (uses function, no recursion)
    );

CREATE POLICY "Admins can update all users"
    ON public.users FOR UPDATE
    USING (
        auth.uid() = id  -- Users can update themselves
        OR public.is_admin_user()  -- Admins can update everyone (uses function, no recursion)
    );

-- Step 4: Also fix the helper functions to use SECURITY DEFINER properly
CREATE OR REPLACE FUNCTION public.get_user_role(user_id UUID DEFAULT auth.uid())
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    user_role TEXT;
BEGIN
    SELECT role INTO user_role
    FROM public.users
    WHERE id = user_id AND is_active = true;
    
    RETURN COALESCE(user_role, 'customer');
END;
$$;

CREATE OR REPLACE FUNCTION public.has_role(
    required_role TEXT,
    user_id UUID DEFAULT auth.uid()
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    user_role TEXT;
BEGIN
    SELECT role INTO user_role
    FROM public.users
    WHERE id = user_id AND is_active = true;
    
    IF required_role = 'admin' THEN
        RETURN user_role IN ('admin', 'super_admin');
    END IF;
    
    RETURN user_role = required_role;
END;
$$;

-- Step 5: Grant execute permissions
GRANT EXECUTE ON FUNCTION public.is_admin_user(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_user_role(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.has_role(TEXT, UUID) TO authenticated;

-- Step 6: Verify the fix
-- This query should work without infinite recursion
SELECT 
    id,
    email,
    full_name,
    role,
    is_active
FROM public.users
LIMIT 5;

