-- ============================================================================
-- Order Workflow Status Updates + RLS Rewrite
-- ============================================================================

ALTER TABLE public.orders
ALTER COLUMN status SET DEFAULT 'pending_admin_approval';

UPDATE public.orders
SET status = 'pending_admin_approval'
WHERE status = 'pending' AND requires_production IS NOT NULL;

ALTER TABLE public.orders
  DROP CONSTRAINT IF EXISTS orders_status_check;

ALTER TABLE public.orders
  ADD CONSTRAINT orders_status_check
  CHECK (status IN (
    'pending_admin_approval',
    'pending',
    'waiting_for_production',
    'in_production',
    'waiting_for_qc',
    'ready_for_delivery',
    'out_for_delivery',
    'completed',
    'rejected',
    'cancelled'
  ));

ALTER TABLE public.orders
  DROP CONSTRAINT IF EXISTS orders_production_status_check;

ALTER TABLE public.orders
  ADD CONSTRAINT orders_production_status_check
  CHECK (production_status IN (
    'not_required',
    'pending',
    'in_progress',
    'quality_check',
    'ready_for_delivery',
    'ready_to_ship',
    'completed',
    'on_hold',
    'shipped'
  ));

-- ============================================================================
-- Reset *all* existing RLS policies so we can redefine them cleanly.
-- ============================================================================
DO $$
DECLARE policy_record RECORD;
BEGIN
    FOR policy_record IN
        SELECT policyname FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'orders'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS "%s" ON public.orders', policy_record.policyname);
    END LOOP;
END $$;

ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- Customer policies
-- ============================================================================

CREATE POLICY "Orders: customers can view own"
    ON public.orders
    FOR SELECT
    USING (customer_id = auth.uid());

CREATE POLICY "Orders: customers can insert own"
    ON public.orders
    FOR INSERT
    WITH CHECK (customer_id = auth.uid());

-- ============================================================================
-- Admin / Super Admin full access
-- ============================================================================

CREATE POLICY "Orders: admins have full access"
    ON public.orders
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
-- Production team policies
-- ============================================================================

CREATE POLICY "Orders: production team can view"
    ON public.orders
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
              AND role = 'production_team'
        )
        AND status IN ('waiting_for_production', 'in_production')
    );

CREATE POLICY "Orders: production team can update"
    ON public.orders
    FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
              AND role = 'production_team'
        )
        AND status IN ('waiting_for_production', 'in_production')
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
              AND role = 'production_team'
        )
        AND status IN ('waiting_for_production', 'in_production', 'waiting_for_qc')
    );

-- ============================================================================
-- Quality-control policies
-- ============================================================================

CREATE POLICY "Orders: QC team can view"
    ON public.orders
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
                WHERE qc.order_id = orders.id
                  AND qc.quality_controller_id = auth.uid()
            )
        )
        AND status IN ('waiting_for_qc', 'ready_for_delivery')
    );

CREATE POLICY "Orders: QC team can update"
    ON public.orders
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
                WHERE qc.order_id = orders.id
                  AND qc.quality_controller_id = auth.uid()
            )
        )
        AND status IN ('waiting_for_qc', 'ready_for_delivery')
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
                WHERE qc.order_id = orders.id
                  AND qc.quality_controller_id = auth.uid()
            )
        )
        AND status IN ('waiting_for_qc', 'ready_for_delivery', 'rejected')
    );

-- ============================================================================
-- Delivery driver policies
-- ============================================================================

CREATE POLICY "Orders: delivery drivers can view"
    ON public.orders
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
              AND role = 'delivery_driver'
        )
        AND status IN ('ready_for_delivery', 'out_for_delivery', 'completed')
    );

CREATE POLICY "Orders: delivery drivers can update"
    ON public.orders
    FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
              AND role = 'delivery_driver'
        )
        AND status IN ('ready_for_delivery', 'out_for_delivery')
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
              AND role = 'delivery_driver'
        )
        AND status IN ('out_for_delivery', 'completed')
    );

