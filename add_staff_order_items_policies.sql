-- ============================================================================
-- Allow internal staff to view order items for workflow screens
-- ============================================================================

CREATE POLICY "Staff can view order items"
    ON public.order_items
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
              AND role IN (
                'admin',
                'super_admin',
                'quality_controller',
                'production_team',
                'delivery_driver'
              )
        )
    );

-- ============================================================================
-- End
-- ============================================================================

