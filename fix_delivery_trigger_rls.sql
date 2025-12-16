-- ============================================================================
-- FIX DELIVERY TRIGGER RLS ISSUES
-- ============================================================================
-- This migration ensures the trigger function can update orders status
-- regardless of RLS policies by:
-- 1. Ensuring the function is owned by a role with proper permissions
-- 2. Verifying SECURITY DEFINER is set correctly
-- 3. Adding/updating the delivery driver UPDATE policy if needed
-- ============================================================================

-- ============================================================================
-- 1. ENSURE TRIGGER FUNCTION HAS PROPER OWNERSHIP AND PERMISSIONS
-- ============================================================================

-- Recreate the function with explicit SECURITY DEFINER and proper ownership
CREATE OR REPLACE FUNCTION public.update_order_status_from_delivery()
RETURNS TRIGGER 
SECURITY DEFINER
SET search_path = public
LANGUAGE plpgsql
AS $$
DECLARE
    order_status_map TEXT;
BEGIN
    -- Map delivery assignment status to order status
    CASE NEW.status
        WHEN 'assigned' THEN
            order_status_map := 'ready_for_delivery';
        WHEN 'picked_up', 'in_transit', 'out_for_delivery' THEN
            order_status_map := 'out_for_delivery';
        WHEN 'delivered' THEN
            order_status_map := 'delivered';
        WHEN 'completed' THEN
            order_status_map := 'completed';
        WHEN 'failed' THEN
            order_status_map := 'failed';
        WHEN 'cancelled' THEN
            order_status_map := 'cancelled';
        ELSE
            order_status_map := NULL;
    END CASE;

    -- Update order status if mapping exists
    -- This runs with SECURITY DEFINER privileges, bypassing RLS
    IF order_status_map IS NOT NULL THEN
        UPDATE public.orders
        SET 
            status = order_status_map,
            updated_at = TIMEZONE('utc'::text, NOW()),
            delivered_at = CASE 
                WHEN NEW.status IN ('delivered', 'completed') AND delivered_at IS NULL 
                THEN TIMEZONE('utc'::text, NOW())
                ELSE delivered_at
            END,
            production_status = CASE
                WHEN NEW.status IN ('picked_up', 'in_transit', 'out_for_delivery') THEN 'shipped'
                WHEN NEW.status IN ('delivered', 'completed') THEN 'shipped'
                ELSE production_status
            END
        WHERE id = NEW.order_id;
    END IF;

    RETURN NEW;
END;
$$;

-- Grant execute permission to authenticated users
GRANT EXECUTE ON FUNCTION public.update_order_status_from_delivery() TO authenticated;

-- ============================================================================
-- 2. ENSURE DELIVERY DRIVER UPDATE POLICY EXISTS (for direct updates if needed)
-- ============================================================================
-- Note: This policy is for direct updates by drivers, but the trigger function
-- should handle most updates via SECURITY DEFINER. However, having this policy
-- ensures consistency and allows for direct updates if needed.

-- Drop existing policy if it exists
DROP POLICY IF EXISTS "Orders: delivery drivers can update" ON public.orders;

-- Create a more permissive policy that allows updates for assigned orders
-- This policy allows drivers to update orders they're assigned to, with
-- status transitions from ready_for_delivery -> out_for_delivery -> delivered -> completed
CREATE POLICY "Orders: delivery drivers can update"
    ON public.orders
    FOR UPDATE
    USING (
        EXISTS (
            SELECT 1
            FROM public.delivery_assignments da
            WHERE da.order_id = orders.id
              AND da.driver_id = auth.uid()
              AND EXISTS (
                  SELECT 1 FROM public.users
                  WHERE id = auth.uid()
                  AND role = 'delivery_driver'
                  AND is_active = true
              )
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1
            FROM public.delivery_assignments da
            WHERE da.order_id = orders.id
              AND da.driver_id = auth.uid()
              AND EXISTS (
                  SELECT 1 FROM public.users
                  WHERE id = auth.uid()
                  AND role = 'delivery_driver'
                  AND is_active = true
              )
        )
    );

-- ============================================================================
-- 3. VERIFY TRIGGER EXISTS AND IS CORRECTLY CONFIGURED
-- ============================================================================

-- Drop and recreate trigger to ensure it's properly configured
DROP TRIGGER IF EXISTS update_order_from_delivery_assignment ON public.delivery_assignments;

CREATE TRIGGER update_order_from_delivery_assignment
    AFTER UPDATE OF status ON public.delivery_assignments
    FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status)
    EXECUTE FUNCTION public.update_order_status_from_delivery();

-- ============================================================================
-- 4. ADD COMMENT FOR DOCUMENTATION
-- ============================================================================

COMMENT ON FUNCTION public.update_order_status_from_delivery() IS 
'Updates order status automatically when delivery assignment status changes. 
Uses SECURITY DEFINER to bypass RLS and ensure updates succeed regardless of 
the user executing the trigger.';

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================










































