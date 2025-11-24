-- ============================================================================
-- Fix Orders Table RLS Policies for Production Team
-- This migration adds policies to allow production team to view orders
-- with production_status = 'pending' or 'in_production'
-- Uses unified users table with role column
-- ============================================================================

-- Drop existing policies if they exist (to avoid conflicts)
DROP POLICY IF EXISTS "Production team can view production orders" ON public.orders;
DROP POLICY IF EXISTS "Quality controllers can view QC orders" ON public.orders;
DROP POLICY IF EXISTS "Delivery drivers can view shipped orders" ON public.orders;

-- Allow production team to view orders that need production
CREATE POLICY "Production team can view production orders"
    ON public.orders FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'production_team'
        )
        AND production_status IN ('pending', 'in_production')
    );

-- Allow quality controllers to view orders that need quality check
CREATE POLICY "Quality controllers can view QC orders"
    ON public.orders FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'quality_controller'
        )
        AND production_status = 'quality_check'
    );

-- Allow delivery drivers to view orders that are shipped
CREATE POLICY "Delivery drivers can view shipped orders"
    ON public.orders FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'delivery_driver'
        )
        AND status = 'shipped'
    );

-- Also allow admins to view all orders (if not already covered)
-- Check if admin policy exists, if not create it
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'public' 
        AND tablename = 'orders' 
        AND policyname = 'Admins can view all orders'
    ) THEN
        CREATE POLICY "Admins can view all orders"
            ON public.orders FOR SELECT
            USING (
                EXISTS (
                    SELECT 1 FROM public.users
                    WHERE id = auth.uid()
                    AND role IN ('admin', 'super_admin')
                )
            );
    END IF;
END $$;

-- Also fix order_items RLS policies to allow production team to view items
DROP POLICY IF EXISTS "Production team can view production order items" ON public.order_items;
DROP POLICY IF EXISTS "Quality controllers can view QC order items" ON public.order_items;
DROP POLICY IF EXISTS "Delivery drivers can view shipped order items" ON public.order_items;

-- Allow production team to view order items for orders in production
CREATE POLICY "Production team can view production order items"
    ON public.order_items FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'production_team'
        )
        AND EXISTS (
            SELECT 1 FROM public.orders
            WHERE orders.id = order_items.order_id
            AND orders.production_status IN ('pending', 'in_production')
        )
    );

-- Allow quality controllers to view order items for orders in quality check
CREATE POLICY "Quality controllers can view QC order items"
    ON public.order_items FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'quality_controller'
        )
        AND EXISTS (
            SELECT 1 FROM public.orders
            WHERE orders.id = order_items.order_id
            AND orders.production_status = 'quality_check'
        )
    );

-- Allow delivery drivers to view order items for shipped orders
CREATE POLICY "Delivery drivers can view shipped order items"
    ON public.order_items FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'delivery_driver'
        )
        AND EXISTS (
            SELECT 1 FROM public.orders
            WHERE orders.id = order_items.order_id
            AND orders.status = 'shipped'
        )
    );

-- Allow admins to view all order items
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'public' 
        AND tablename = 'order_items' 
        AND policyname = 'Admins can view all order items'
    ) THEN
        CREATE POLICY "Admins can view all order items"
            ON public.order_items FOR SELECT
            USING (
                EXISTS (
                    SELECT 1 FROM public.users
                    WHERE id = auth.uid()
                    AND role IN ('admin', 'super_admin')
                )
            );
    END IF;
END $$;

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

