-- Admin RLS Policies for Custom Designs
-- This adds policies to allow admins to view and manage all custom designs
-- Run this migration in your Supabase SQL editor

-- Drop existing policies if they exist (to avoid conflicts)
DROP POLICY IF EXISTS "Admins can view all custom designs" ON public.custom_designs;
DROP POLICY IF EXISTS "Admins can update all custom designs" ON public.custom_designs;

-- Add admin policies for custom_designs table
-- Check which table structure you're using and uncomment the appropriate section

-- OPTION 1: If using unified users table (with role column)
-- Uncomment the following if you have a unified users table:

CREATE POLICY "Admins can view all custom designs"
    ON public.custom_designs FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

CREATE POLICY "Admins can update all custom designs"
    ON public.custom_designs FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- OPTION 2: If using separate admins table
-- If the above doesn't work, comment it out and uncomment the following:

-- CREATE POLICY "Admins can view all custom designs"
--     ON public.custom_designs FOR SELECT
--     USING (
--         EXISTS (
--             SELECT 1 FROM public.admins
--             WHERE id = auth.uid()
--             AND is_active = true
--         )
--     );
--
-- CREATE POLICY "Admins can update all custom designs"
--     ON public.custom_designs FOR UPDATE
--     USING (
--         EXISTS (
--             SELECT 1 FROM public.admins
--             WHERE id = auth.uid()
--             AND is_active = true
--         )
--     );

