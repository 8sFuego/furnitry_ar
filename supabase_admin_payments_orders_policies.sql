-- ============================================================================
-- Admin Access Policies for Payments and Orders Tables
-- This migration adds RLS policies to allow admins to view and manage
-- all payments and orders in the system
-- ============================================================================

-- ============================================================================
-- ORDERS TABLE - Admin Policies
-- ============================================================================

-- Allow admins to view all orders
CREATE POLICY "Admins can view all orders"
    ON public.orders FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow admins to update all orders
CREATE POLICY "Admins can update all orders"
    ON public.orders FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow admins to insert orders
CREATE POLICY "Admins can insert orders"
    ON public.orders FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow admins to delete orders
CREATE POLICY "Admins can delete orders"
    ON public.orders FOR DELETE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- ============================================================================
-- ORDER ITEMS TABLE - Admin Policies
-- ============================================================================

-- Allow admins to view all order items
CREATE POLICY "Admins can view all order items"
    ON public.order_items FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow admins to update all order items
CREATE POLICY "Admins can update all order items"
    ON public.order_items FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow admins to insert order items
CREATE POLICY "Admins can insert order items"
    ON public.order_items FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow admins to delete order items
CREATE POLICY "Admins can delete order items"
    ON public.order_items FOR DELETE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- ============================================================================
-- PAYMENTS TABLE - Admin Policies
-- ============================================================================

-- Allow admins to view all payments
CREATE POLICY "Admins can view all payments"
    ON public.payments FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow admins to update all payments
CREATE POLICY "Admins can update all payments"
    ON public.payments FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow admins to insert payments
CREATE POLICY "Admins can insert payments"
    ON public.payments FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow admins to delete payments
CREATE POLICY "Admins can delete payments"
    ON public.payments FOR DELETE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- ============================================================================
-- NOTE: If you're using a unified users table (from migrate_to_role_based_system.sql),
-- make sure you have admin policies on the users table that allow viewing all users.
-- The orders and payments tables should reference the users table directly.
-- ============================================================================

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================


