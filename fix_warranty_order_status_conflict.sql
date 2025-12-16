-- ============================================================================
-- Fix: Prevent Warranty Assignments from Updating Original Order Status
-- ============================================================================
-- This migration updates the delivery trigger to skip order status updates
-- when the delivery assignment is for a warranty claim (pickup or return).
-- This prevents conflicts with the original order status which is already 'completed'.
-- ============================================================================

-- ============================================================================
-- 1. UPDATE DELIVERY TRIGGER FUNCTION
-- ============================================================================

CREATE OR REPLACE FUNCTION public.update_order_status_from_delivery()
RETURNS TRIGGER AS $$
DECLARE
    order_status_map TEXT;
BEGIN
    -- IMPORTANT: Skip order status update for warranty assignments
    -- Warranty assignments should NOT update the original order status
    -- The original order status should remain 'completed' from the initial purchase
    IF NEW.warranty_claim_id IS NOT NULL THEN
        -- This is a warranty assignment (pickup or return)
        -- Do NOT update the original order status
        RETURN NEW;
    END IF;

    -- Map delivery assignment status to order status (only for non-warranty assignments)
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

-- ============================================================================
-- 2. VERIFY TRIGGER EXISTS
-- ============================================================================
-- The trigger should already exist, but we'll ensure it's using the updated function
-- No need to recreate the trigger, just the function is updated

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

-- TESTING:
-- To verify this works:
-- 1. Create a warranty claim and approve it (creates pickup assignment)
-- 2. Update pickup assignment status to 'picked_up'
-- 3. Check that original order status remains 'completed' (not changed)
-- SELECT id, status, delivered_at FROM orders WHERE id = 'YOUR_ORDER_ID';





























