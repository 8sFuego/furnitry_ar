-- ============================================================================
-- Add INSERT policy for order_items table
-- This allows customers to insert order items when creating orders
-- ============================================================================

-- Allow customers to insert order items for their own orders
CREATE POLICY "Users can insert own order items"
    ON public.order_items FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.orders
            WHERE orders.id = order_items.order_id
            AND orders.customer_id = auth.uid()
        )
    );

