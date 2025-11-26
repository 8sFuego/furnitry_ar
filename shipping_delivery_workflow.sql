-- ============================================================================
-- Shipping & Delivery Workflow Automation
--  - Moves shipping/orders forward once all quality checks are approved
--  - Keeps order status and production_status in sync with shipping updates
-- ============================================================================

-- Step 1: When every quality check for an order is approved/passed,
--         mark the order as processing/ready_to_ship and move shipping to preparing.
CREATE OR REPLACE FUNCTION public.set_shipping_ready_after_quality()
RETURNS TRIGGER AS $$
DECLARE
    remaining_checks INTEGER;
BEGIN
    -- Count items that are not yet approved/passed for this order
    SELECT COUNT(*)
    INTO remaining_checks
    FROM public.quality_checks
    WHERE order_id = NEW.order_id
      AND status NOT IN ('approved', 'passed');

    IF remaining_checks = 0 THEN
        -- Advance shipping if it exists and is still pending
        UPDATE public.shipping
        SET status = CASE
                WHEN status = 'pending' THEN 'preparing'
                ELSE status
            END,
            updated_at = TIMEZONE('utc'::text, NOW())
        WHERE order_id = NEW.order_id;

        -- Ensure the customer-facing order reflects production completion
        UPDATE public.orders
        SET status = CASE
                WHEN status IN ('pending', 'confirmed') THEN 'processing'
                ELSE status
            END,
            production_status = 'ready_to_ship',
            updated_at = TIMEZONE('utc'::text, NOW())
        WHERE id = NEW.order_id;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_set_shipping_ready_after_quality ON public.quality_checks;
CREATE TRIGGER trg_set_shipping_ready_after_quality
    AFTER UPDATE ON public.quality_checks
    FOR EACH ROW
    WHEN (NEW.status IN ('approved', 'passed') AND NEW.status IS DISTINCT FROM OLD.status)
    EXECUTE FUNCTION public.set_shipping_ready_after_quality();

-- Step 2: Keep orders in sync when shipping status changes (shipped/delivered/etc)
CREATE OR REPLACE FUNCTION public.sync_order_after_shipping()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.status IS DISTINCT FROM OLD.status THEN
        UPDATE public.orders
        SET status = CASE
                WHEN NEW.status = 'preparing'
                    AND status IN ('pending', 'confirmed', 'processing') THEN 'processing'
                WHEN NEW.status IN ('shipped', 'in_transit', 'out_for_delivery')
                    AND status IN ('pending', 'confirmed', 'processing', 'shipped') THEN 'shipped'
                WHEN NEW.status = 'delivered' THEN 'delivered'
                ELSE status
            END,
            production_status = CASE
                WHEN NEW.status IN ('shipped', 'in_transit', 'out_for_delivery', 'delivered')
                    THEN 'shipped'
                ELSE production_status
            END,
            delivered_at = CASE
                WHEN NEW.status = 'delivered' THEN COALESCE(delivered_at, TIMEZONE('utc'::text, NOW()))
                ELSE delivered_at
            END,
            updated_at = TIMEZONE('utc'::text, NOW())
        WHERE id = NEW.order_id;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_sync_order_after_shipping ON public.shipping;
CREATE TRIGGER trg_sync_order_after_shipping
    AFTER UPDATE ON public.shipping
    FOR EACH ROW
    EXECUTE FUNCTION public.sync_order_after_shipping();

-- ============================================================================
-- End of shipping_delivery_workflow.sql
-- ============================================================================



