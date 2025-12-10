-- ============================================================================
-- Fix Production Orders RLS - Allow Production Team to Update Orders
-- This migration creates a trigger to automatically update orders table
-- when production_orders status changes, and adds RLS policy for updates
-- Uses unified users table with role column
-- ============================================================================

-- ============================================================================
-- 1. CREATE TRIGGER FUNCTION TO UPDATE ORDERS FROM PRODUCTION_ORDERS
-- ============================================================================

-- Function to update orders.status and orders.production_status based on production_orders.status
CREATE OR REPLACE FUNCTION public.update_order_status_from_production()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    order_status TEXT;
    production_status TEXT;
BEGIN
    -- Map production_orders.status to orders.status and orders.production_status
    CASE NEW.status
        WHEN 'in_progress' THEN
            order_status := 'in_production';
            production_status := 'in_progress';
        WHEN 'quality_check' THEN
            order_status := 'waiting_for_qc';
            production_status := 'quality_check';
        WHEN 'completed' THEN
            order_status := 'waiting_for_qc';
            production_status := 'quality_check';
        WHEN 'on_hold' THEN
            order_status := 'in_production';
            production_status := 'in_production';
        ELSE
            -- For other statuses, don't change order status
            RETURN NEW;
    END CASE;

    -- Update the orders table
    UPDATE public.orders
    SET 
        status = order_status,
        production_status = production_status,
        updated_at = NOW()
    WHERE id = NEW.order_id;

    RETURN NEW;
END;
$$;

-- Grant execute permission
GRANT EXECUTE ON FUNCTION public.update_order_status_from_production() TO authenticated;

-- ============================================================================
-- 2. CREATE TRIGGER
-- ============================================================================

-- Drop trigger if it exists
DROP TRIGGER IF EXISTS update_order_from_production_order ON public.production_orders;

-- DISABLED: Trigger causes loops with refreshOrderProductionStatus
-- We handle updates directly in the application code instead
-- CREATE TRIGGER update_order_from_production_order
--     AFTER UPDATE OF status ON public.production_orders
--     FOR EACH ROW
--     WHEN (OLD.status IS DISTINCT FROM NEW.status)
--     EXECUTE FUNCTION public.update_order_status_from_production();

-- ============================================================================
-- 3. ADD RLS POLICY FOR PRODUCTION TEAM TO UPDATE ORDERS
-- ============================================================================

-- Drop existing policy if it exists
DROP POLICY IF EXISTS "Orders: production team can update" ON public.orders;

-- Allow production team to update orders that have production_orders records
-- This allows any production team member to update orders in production workflow
CREATE POLICY "Orders: production team can update"
    ON public.orders FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'production_team'
            AND is_active = true
        )
        AND EXISTS (
            SELECT 1 FROM public.production_orders
            WHERE production_orders.order_id = orders.id
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'production_team'
            AND is_active = true
        )
        AND EXISTS (
            SELECT 1 FROM public.production_orders
            WHERE production_orders.order_id = orders.id
        )
    );

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

