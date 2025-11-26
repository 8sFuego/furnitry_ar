-- ============================================================================
-- Allow customers to create and view their own shipping records via RLS
-- ============================================================================

-- Customers can insert shipping rows for orders they own
CREATE POLICY "Customers can insert shipping"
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

-- Customers can view shipping rows for their own orders
CREATE POLICY "Customers can view shipping"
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

-- ============================================================================
-- End
-- ============================================================================

