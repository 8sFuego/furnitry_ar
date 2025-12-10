-- ============================================================================
-- RLS POLICY FIX FOR DELIVERY DRIVERS
-- ============================================================================
-- This migration adds UPDATE policy for shipping table to allow delivery drivers
-- to update shipping status when updating delivery assignments
-- ============================================================================

-- Allow delivery drivers to update shipping records for their assigned deliveries
-- Drop policy if it exists, then create it
DROP POLICY IF EXISTS "Delivery drivers can update assigned shipping" ON public.shipping;
CREATE POLICY "Delivery drivers can update assigned shipping"
    ON public.shipping FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.delivery_assignments da
            WHERE da.shipping_id = shipping.id
            AND da.driver_id = auth.uid()
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.delivery_assignments da
            WHERE da.shipping_id = shipping.id
            AND da.driver_id = auth.uid()
        )
    );

-- ============================================================================
-- OPTIONAL: Database trigger to automatically update order status
-- based on delivery assignment status changes
-- ============================================================================

-- Function to update order status based on delivery assignment status
CREATE OR REPLACE FUNCTION public.update_order_status_from_delivery()
RETURNS TRIGGER AS $$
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
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create trigger to auto-update order status when delivery assignment status changes
DROP TRIGGER IF EXISTS update_order_from_delivery_assignment ON public.delivery_assignments;
CREATE TRIGGER update_order_from_delivery_assignment
    AFTER UPDATE OF status ON public.delivery_assignments
    FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status)
    EXECUTE FUNCTION public.update_order_status_from_delivery();

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

