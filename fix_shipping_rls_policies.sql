-- ============================================================================
-- Fix Shipping Table RLS Policies
-- This migration adds INSERT, UPDATE, and DELETE policies for admins
-- on the shipping table to allow the trigger to create shipping records
-- Uses unified users table with role column instead of separate admins table
-- ============================================================================

-- Drop existing policies if they exist (to avoid conflicts)
DROP POLICY IF EXISTS "Admins can insert shipping" ON public.shipping;
DROP POLICY IF EXISTS "Admins can update shipping" ON public.shipping;
DROP POLICY IF EXISTS "Admins can delete shipping" ON public.shipping;

-- Allow admins to insert shipping records (needed for the trigger)
CREATE POLICY "Admins can insert shipping"
    ON public.shipping FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
        )
    );

-- Allow admins to update shipping records
CREATE POLICY "Admins can update shipping"
    ON public.shipping FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
        )
    );

-- Allow admins to delete shipping records
CREATE POLICY "Admins can delete shipping"
    ON public.shipping FOR DELETE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
        )
    );

-- Also update the existing SELECT policy to use users table instead of admins table
-- Drop the old policy first
DROP POLICY IF EXISTS "Admins and drivers can view shipping" ON public.shipping;

-- Recreate with users table
CREATE POLICY "Admins and drivers can view shipping"
    ON public.shipping FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
        )
        OR EXISTS (
            SELECT 1 FROM public.delivery_assignments da
            JOIN public.users u ON u.id = da.driver_id
            WHERE da.shipping_id = shipping.id
            AND u.id = auth.uid()
            AND u.role = 'delivery_driver'
        )
    );

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

