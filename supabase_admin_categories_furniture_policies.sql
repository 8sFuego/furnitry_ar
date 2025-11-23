-- ============================================================================
-- Supabase SQL Migration - Admin Policies for Categories and Furniture
-- This migration adds RLS policies to allow admins to manage categories and furniture
-- 
-- NOTE: This assumes you're using a unified users table (from migrate_to_role_based_system.sql)
-- with a 'role' column. If you're using separate admin tables, you'll need to modify these policies.
-- ============================================================================

-- ============================================================================
-- CATEGORIES TABLE POLICIES
-- ============================================================================

-- Allow admins to insert categories
CREATE POLICY "Admins can insert categories"
    ON public.categories FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow admins to update categories
CREATE POLICY "Admins can update categories"
    ON public.categories FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow admins to delete categories
CREATE POLICY "Admins can delete categories"
    ON public.categories FOR DELETE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- ============================================================================
-- FURNITURE TABLE POLICIES
-- ============================================================================

-- Allow admins to view all furniture (including inactive)
CREATE POLICY "Admins can view all furniture"
    ON public.furniture FOR SELECT
    USING (
        is_active = true
        OR EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow admins to insert furniture
CREATE POLICY "Admins can insert furniture"
    ON public.furniture FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow admins to update furniture
CREATE POLICY "Admins can update furniture"
    ON public.furniture FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow admins to delete furniture
CREATE POLICY "Admins can delete furniture"
    ON public.furniture FOR DELETE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================
