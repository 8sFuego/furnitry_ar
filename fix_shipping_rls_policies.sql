-- ============================================================================
-- Shipping RLS rewrite (admins, customers, QC, drivers)
-- ============================================================================

-- Remove all existing policies so we can recreate them deterministically
DO $$
DECLARE policy_record RECORD;
BEGIN
    FOR policy_record IN
        SELECT policyname FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'shipping'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS "%s" ON public.shipping', policy_record.policyname);
    END LOOP;
END $$;

ALTER TABLE public.shipping ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- Admins / Super Admins : full control
-- ============================================================================

CREATE POLICY "Shipping: admins full access"
    ON public.shipping
    FOR ALL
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

-- ============================================================================
-- Customers : read / insert their own shipping records
-- ============================================================================

CREATE POLICY "Shipping: customers can view own"
    ON public.shipping
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1
            FROM public.orders
            WHERE orders.id = shipping.order_id
              AND orders.customer_id = auth.uid()
        )
    );

CREATE POLICY "Shipping: customers can insert own"
    ON public.shipping
    FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1
            FROM public.orders
            WHERE orders.id = shipping.order_id
              AND orders.customer_id = auth.uid()
        )
    );

-- ============================================================================
-- Quality Control team : manage shipments while packaging
-- ============================================================================

CREATE POLICY "Shipping: QC team can view"
    ON public.shipping
    FOR SELECT
    USING (
        (
            EXISTS (
                SELECT 1 FROM public.users
                WHERE id = auth.uid()
                  AND role IN ('quality_controller', 'admin', 'super_admin')
            )
            OR EXISTS (
                SELECT 1
                FROM public.quality_checks qc
                WHERE qc.order_id = shipping.order_id
                  AND qc.quality_controller_id = auth.uid()
            )
        )
        AND EXISTS (
            SELECT 1 FROM public.orders
            WHERE orders.id = shipping.order_id
              AND orders.status IN ('waiting_for_qc', 'ready_for_delivery')
        )
    );

CREATE POLICY "Shipping: QC team can insert"
    ON public.shipping
    FOR INSERT
    WITH CHECK (
        (
            EXISTS (
                SELECT 1 FROM public.users
                WHERE id = auth.uid()
                  AND role IN ('quality_controller', 'admin', 'super_admin')
            )
            OR EXISTS (
                SELECT 1
                FROM public.quality_checks qc
                WHERE qc.order_id = shipping.order_id
                  AND qc.quality_controller_id = auth.uid()
            )
        )
        AND EXISTS (
            SELECT 1 FROM public.orders
            WHERE orders.id = shipping.order_id
              AND orders.status IN ('waiting_for_qc', 'ready_for_delivery')
        )
    );

CREATE POLICY "Shipping: QC team can update"
    ON public.shipping
    FOR UPDATE
    USING (
        (
            EXISTS (
                SELECT 1 FROM public.users
                WHERE id = auth.uid()
                  AND role IN ('quality_controller', 'admin', 'super_admin')
            )
            OR EXISTS (
                SELECT 1
                FROM public.quality_checks qc
                WHERE qc.order_id = shipping.order_id
                  AND qc.quality_controller_id = auth.uid()
            )
        )
        AND EXISTS (
            SELECT 1 FROM public.orders
            WHERE orders.id = shipping.order_id
              AND orders.status IN ('waiting_for_qc', 'ready_for_delivery')
        )
    )
    WITH CHECK (
        (
            EXISTS (
                SELECT 1 FROM public.users
                WHERE id = auth.uid()
                  AND role IN ('quality_controller', 'admin', 'super_admin')
            )
            OR EXISTS (
                SELECT 1
                FROM public.quality_checks qc
                WHERE qc.order_id = shipping.order_id
                  AND qc.quality_controller_id = auth.uid()
            )
        )
        AND shipping.status IN ('pending', 'preparing', 'ready_for_delivery')
    );

-- ============================================================================
-- Delivery drivers : read / update shipments assigned to them
-- ============================================================================

CREATE POLICY "Shipping: drivers can view assigned"
    ON public.shipping
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1
            FROM public.delivery_assignments da
            WHERE da.shipping_id = shipping.id
              AND da.driver_id = auth.uid()
        )
        OR EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
              AND role = 'delivery_driver'
              AND shipping.status IN ('ready_for_delivery', 'out_for_delivery', 'delivered')
        )
    );

CREATE POLICY "Shipping: drivers can update assigned"
    ON public.shipping
    FOR UPDATE
    USING (
        EXISTS (
            SELECT 1
            FROM public.delivery_assignments da
            WHERE da.shipping_id = shipping.id
              AND da.driver_id = auth.uid()
        )
        OR EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
              AND role = 'delivery_driver'
              AND shipping.status IN ('ready_for_delivery', 'out_for_delivery')
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1
            FROM public.delivery_assignments da
            WHERE da.shipping_id = shipping.id
              AND da.driver_id = auth.uid()
        )
        OR EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
              AND role = 'delivery_driver'
        )
        AND shipping.status IN ('ready_for_delivery', 'out_for_delivery', 'delivered')
    );

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================
