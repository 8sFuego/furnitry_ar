-- ============================================================================
-- FIX DELIVERY DRIVER ORDERS VIEW POLICY
-- ============================================================================
-- The current policy only allows viewing orders with specific statuses,
-- but it's missing 'delivered' status. This causes order details to not
-- show after status is updated to 'delivered'.
-- ============================================================================

-- Drop existing policy
DROP POLICY IF EXISTS "Orders: delivery drivers can view" ON public.orders;

-- Create updated policy that includes all relevant delivery statuses
CREATE POLICY "Orders: delivery drivers can view"
    ON public.orders
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
              AND role = 'delivery_driver'
              AND is_active = true
        )
        AND EXISTS (
            SELECT 1 FROM public.delivery_assignments
            WHERE delivery_assignments.order_id = orders.id
              AND delivery_assignments.driver_id = auth.uid()
        )
    );

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================










































