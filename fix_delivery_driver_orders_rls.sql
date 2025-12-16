-- ============================================================================
-- Fix delivery-driver order workflow permissions
-- ============================================================================
-- 1. Allow the "delivered" status in the orders.status check constraint.
-- 2. Tighten + expand the delivery driver update policy so they can move
--    orders through out_for_delivery -> delivered -> completed provided the
--    assignment belongs to them.
-- ============================================================================

DO $$BEGIN
    -- Ensure the delivered status is permitted by the check constraint.
    ALTER TABLE public.orders
        DROP CONSTRAINT IF EXISTS orders_status_check;

    ALTER TABLE public.orders
        ADD CONSTRAINT orders_status_check CHECK (status IN (
            'pending_admin_approval',
            'pending',
            'waiting_for_production',
            'in_production',
            'waiting_for_qc',
            'ready_for_delivery',
            'out_for_delivery',
            'delivered',
            'completed',
            'rejected',
            'cancelled'
        ));
END$$;

-- ============================================================================
-- Delivery driver order update policy
-- ============================================================================

DROP POLICY IF EXISTS "Orders: delivery drivers can update" ON public.orders;

CREATE POLICY "Orders: delivery drivers can update"
    ON public.orders
    FOR UPDATE
    USING (
        EXISTS (
            SELECT 1
            FROM public.delivery_assignments da
            WHERE da.order_id = orders.id
              AND da.driver_id = auth.uid()
        )
        AND status IN ('ready_for_delivery', 'out_for_delivery', 'delivered')
    )
    WITH CHECK (
        EXISTS (
            SELECT 1
            FROM public.delivery_assignments da
            WHERE da.order_id = orders.id
              AND da.driver_id = auth.uid()
        )
        AND status IN ('out_for_delivery', 'delivered', 'completed')
    );

-- ============================================================================
-- END
-- ============================================================================






















































