-- ============================================================================
-- Delivery Assignments RLS rewrite
-- ============================================================================

DO $$
DECLARE policy_record RECORD;
BEGIN
    FOR policy_record IN
        SELECT policyname FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'delivery_assignments'
    LOOP
        EXECUTE format(
            'DROP POLICY IF EXISTS "%s" ON public.delivery_assignments',
            policy_record.policyname
        );
    END LOOP;
END $$;

ALTER TABLE public.delivery_assignments ENABLE ROW LEVEL SECURITY;

-- Admins / Super Admins have full control
CREATE POLICY "Delivery assignments: admins full access"
    ON public.delivery_assignments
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

-- Quality controllers can view/update assignments for orders they handle
CREATE POLICY "Delivery assignments: QC can view"
    ON public.delivery_assignments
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
                WHERE qc.order_id = delivery_assignments.order_id
                  AND qc.quality_controller_id = auth.uid()
            )
        )
    );

CREATE POLICY "Delivery assignments: QC can insert/update"
    ON public.delivery_assignments
    FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
              AND role IN ('quality_controller', 'admin', 'super_admin')
        )
        OR EXISTS (
            SELECT 1
            FROM public.quality_checks qc
            WHERE qc.order_id = delivery_assignments.order_id
              AND qc.quality_controller_id = auth.uid()
        )
    );

CREATE POLICY "Delivery assignments: QC can update existing"
    ON public.delivery_assignments
    FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
              AND role IN ('quality_controller', 'admin', 'super_admin')
        )
        OR EXISTS (
            SELECT 1
            FROM public.quality_checks qc
            WHERE qc.order_id = delivery_assignments.order_id
              AND qc.quality_controller_id = auth.uid()
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
              AND role IN ('quality_controller', 'admin', 'super_admin')
        )
        OR EXISTS (
            SELECT 1
            FROM public.quality_checks qc
            WHERE qc.order_id = delivery_assignments.order_id
              AND qc.quality_controller_id = auth.uid()
        )
    );

-- Delivery drivers can see and update assignments that involve them
CREATE POLICY "Delivery assignments: drivers can view"
    ON public.delivery_assignments
    FOR SELECT
    USING (
        delivery_assignments.driver_id = auth.uid()
    );

CREATE POLICY "Delivery assignments: drivers can update"
    ON public.delivery_assignments
    FOR UPDATE
    USING (
        delivery_assignments.driver_id = auth.uid()
    )
    WITH CHECK (
        delivery_assignments.driver_id = auth.uid()
    );

-- ============================================================================
-- End
-- ============================================================================

