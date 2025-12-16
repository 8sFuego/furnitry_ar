-- ============================================================================
-- Warranty Order Status Migration
-- ============================================================================
-- This migration adds warranty-specific order statuses and allows warranty
-- assignments to update the original order status
-- ============================================================================

-- ============================================================================
-- 1. ADD WARRANTY STATUSES TO ORDERS TABLE
-- ============================================================================

ALTER TABLE public.orders
DROP CONSTRAINT IF EXISTS orders_status_check;

ALTER TABLE public.orders
ADD CONSTRAINT orders_status_check
CHECK (status IN (
  'pending_admin_approval',
  'pending',
  'confirmed',
  'processing',
  'waiting_for_production',
  'in_production',
  'waiting_for_qc',
  'ready_for_delivery',
  'out_for_delivery',
  'delivered',
  'completed',
  'shipped',
  'rejected',
  'cancelled',
  -- Warranty-specific statuses
  'warranty_pickup_scheduled',    -- Warranty claim approved, pickup scheduled
  'warranty_in_repair',            -- Item picked up, in repair/replacement
  'warranty_ready_for_return',     -- Repair complete, QC passed, ready for return delivery
  'warranty_return_delivered'       -- Return delivered, awaiting customer confirmation
));

-- ============================================================================
-- 2. UPDATE DELIVERY TRIGGER TO ALLOW WARRANTY STATUS UPDATES
-- ============================================================================

CREATE OR REPLACE FUNCTION public.update_order_status_from_delivery()
RETURNS TRIGGER AS $$
DECLARE
    order_status_map TEXT;
    is_warranty_pickup BOOLEAN;
    is_warranty_return BOOLEAN;
BEGIN
    -- Check if this is a warranty assignment
    is_warranty_pickup := (NEW.warranty_claim_id IS NOT NULL AND NEW.shipping_method = 'warranty_pickup');
    is_warranty_return := (NEW.warranty_claim_id IS NOT NULL AND NEW.shipping_method = 'warranty_return');
    
    -- Handle warranty pickup assignments
    IF is_warranty_pickup THEN
        CASE NEW.status
            WHEN 'assigned' THEN
                order_status_map := 'warranty_pickup_scheduled';
            WHEN 'picked_up', 'in_transit', 'out_for_delivery' THEN
                order_status_map := 'warranty_in_repair';
            ELSE
                order_status_map := NULL;
        END CASE;
    -- Handle warranty return assignments
    ELSIF is_warranty_return THEN
        CASE NEW.status
            WHEN 'assigned' THEN
                order_status_map := 'warranty_ready_for_return';
            WHEN 'picked_up', 'in_transit', 'out_for_delivery' THEN
                order_status_map := 'warranty_ready_for_return'; -- Still ready for return
            WHEN 'delivered' THEN
                order_status_map := 'warranty_return_delivered';
            WHEN 'completed' THEN
                order_status_map := 'warranty_return_delivered';
            ELSE
                order_status_map := NULL;
        END CASE;
    -- Handle regular delivery assignments
    ELSE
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
    END IF;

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
                WHEN is_warranty_pickup AND NEW.status IN ('picked_up', 'in_transit', 'out_for_delivery') THEN 'in_progress'
                WHEN is_warranty_return AND NEW.status IN ('picked_up', 'in_transit', 'out_for_delivery') THEN 'shipped'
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
-- END OF MIGRATION
-- ============================================================================

-- VERIFICATION:
-- 1. Check that new statuses are allowed:
--    SELECT constraint_name, check_clause 
--    FROM information_schema.check_constraints 
--    WHERE constraint_name = 'orders_status_check';
--    (Should include warranty statuses)
--
-- 2. Test warranty order status update:
--    -- Approve a warranty claim (should set order to 'warranty_pickup_scheduled')
--    -- Update pickup assignment to 'picked_up' (should set order to 'warranty_in_repair')
--    -- Complete repair and QC (should set order to 'warranty_ready_for_return')
--    -- Deliver return (should set order to 'warranty_return_delivered')



























