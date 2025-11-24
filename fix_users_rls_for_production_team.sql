-- ============================================================================
-- Fix Users Table RLS Policies for Production Team and Other Roles
-- This migration adds policies to allow production team, QC, and drivers
-- to view customer information (users with role='customer') when accessing orders
-- Uses unified users table with role column
-- Uses SECURITY DEFINER functions to avoid infinite recursion
-- ============================================================================

-- Check if users table has RLS enabled, if not enable it
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;

-- Drop existing policies if they exist (to avoid conflicts)
DROP POLICY IF EXISTS "Production team can view customers in orders" ON public.users;
DROP POLICY IF EXISTS "Quality controllers can view customers in orders" ON public.users;
DROP POLICY IF EXISTS "Delivery drivers can view customers in orders" ON public.users;
DROP POLICY IF EXISTS "Admins can view all users" ON public.users;

-- Create SECURITY DEFINER function to check if user has a specific role
-- This bypasses RLS to avoid infinite recursion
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
    -- Bypass RLS by using SECURITY DEFINER
    SELECT role INTO user_role
    FROM public.users
    WHERE id = user_id AND is_active = true;
    
    IF required_role = 'admin' THEN
        RETURN user_role IN ('admin', 'super_admin');
    END IF;
    
    RETURN user_role = required_role;
END;
$$;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION public.has_role(TEXT, UUID) TO authenticated;

-- Allow production team to view customer info (users with role='customer')
-- This is needed for the foreign key join to work in order queries
CREATE POLICY "Production team can view customers in orders"
    ON public.users FOR SELECT
    USING (
        -- Allow viewing users who are customers
        role = 'customer'
        AND public.has_role('production_team')  -- Uses function, no recursion
    );

-- Allow quality controllers to view customer info
CREATE POLICY "Quality controllers can view customers in orders"
    ON public.users FOR SELECT
    USING (
        role = 'customer'
        AND public.has_role('quality_controller')  -- Uses function, no recursion
    );

-- Allow delivery drivers to view customer info
CREATE POLICY "Delivery drivers can view customers in orders"
    ON public.users FOR SELECT
    USING (
        role = 'customer'
        AND public.has_role('delivery_driver')  -- Uses function, no recursion
    );

-- Allow admins to view all users (also allow users to view themselves)
CREATE POLICY "Admins can view all users"
    ON public.users FOR SELECT
    USING (
        auth.uid() = id  -- Users can always see themselves
        OR public.has_role('admin')  -- Admins can see everyone (uses function, no recursion)
    );

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

