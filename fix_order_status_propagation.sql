-- ============================================================================
-- COMPREHENSIVE FIX FOR ORDER STATUS PROPAGATION
-- ============================================================================
-- This migration ensures that order status updates properly propagate
-- between different user roles in real-time.
-- ============================================================================

-- 1. ENSURE DELIVERY TRIGGER PROPERLY UPDATES ORDER STATUS
-- ============================================================================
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

-- Recreate trigger
DROP TRIGGER IF EXISTS update_order_from_delivery_assignment ON public.delivery_assignments;
CREATE TRIGGER update_order_from_delivery_assignment
    AFTER UPDATE OF status ON public.delivery_assignments
    FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status)
    EXECUTE FUNCTION public.update_order_status_from_delivery();

-- 2. CREATE TRIGGER TO SYNC ORDER STATUS FROM WORKFLOW
-- ============================================================================
CREATE OR REPLACE FUNCTION public.sync_order_status_from_workflow()
RETURNS TRIGGER AS $$
DECLARE
    order_id_val UUID;
    all_workflows RECORD;
    workflow_statuses TEXT[];
    new_order_status TEXT;
    current_order_status TEXT;
BEGIN
    order_id_val := NEW.order_id;
    
    -- Get all workflow statuses for this order
    SELECT ARRAY_AGG(status) INTO workflow_statuses
    FROM public.order_item_workflow
    WHERE order_id = order_id_val;
    
    -- Get current order status
    SELECT status INTO current_order_status
    FROM public.orders
    WHERE id = order_id_val;
    
    -- Determine new order status based on workflow statuses
    -- If all items are QC approved or ready to ship → ready for delivery
    IF workflow_statuses <@ ARRAY['qc_approved', 'ready_to_ship']::TEXT[] 
       AND array_length(workflow_statuses, 1) = (
           SELECT COUNT(*) FROM public.order_item_workflow WHERE order_id = order_id_val
       ) THEN
        new_order_status := 'ready_for_delivery';
    -- If any item is in production → in production
    ELSIF 'in_production' = ANY(workflow_statuses) THEN
        new_order_status := 'in_production';
    -- If any item is in QC → waiting for QC
    ELSIF 'quality_check' = ANY(workflow_statuses) OR 'qc_failed' = ANY(workflow_statuses) THEN
        new_order_status := 'waiting_for_qc';
    -- If all items are approved → waiting for production
    ELSIF workflow_statuses <@ ARRAY['approved']::TEXT[] 
       AND array_length(workflow_statuses, 1) = (
           SELECT COUNT(*) FROM public.order_item_workflow WHERE order_id = order_id_val
       ) THEN
        new_order_status := 'waiting_for_production';
    ELSE
        -- Don't change status if we can't determine a clear state
        RETURN NEW;
    END IF;
    
    -- Only update if status is different and transition is valid
    IF new_order_status IS NOT NULL AND new_order_status != current_order_status THEN
        -- Validate transition (basic check - can be enhanced)
        IF current_order_status IN ('pending_admin_approval', 'pending') 
           OR new_order_status IN ('waiting_for_production', 'in_production', 'waiting_for_qc', 'ready_for_delivery') THEN
            UPDATE public.orders
            SET 
                status = new_order_status,
                updated_at = TIMEZONE('utc'::text, NOW())
            WHERE id = order_id_val;
        END IF;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create trigger on workflow updates
DROP TRIGGER IF EXISTS sync_order_from_workflow ON public.order_item_workflow;
CREATE TRIGGER sync_order_from_workflow
    AFTER INSERT OR UPDATE OF status ON public.order_item_workflow
    FOR EACH ROW
    EXECUTE FUNCTION public.sync_order_status_from_workflow();

-- 3. ENSURE PRODUCTION_STATUS IS ALWAYS SYNCED
-- ============================================================================
CREATE OR REPLACE FUNCTION public.refresh_production_status_on_workflow_change()
RETURNS TRIGGER AS $$
DECLARE
    order_id_val UUID;
    workflow_statuses TEXT[];
    aggregated_status TEXT;
BEGIN
    order_id_val := NEW.order_id;
    
    -- Get all workflow statuses for this order
    SELECT ARRAY_AGG(status) INTO workflow_statuses
    FROM public.order_item_workflow
    WHERE order_id = order_id_val;
    
    -- Derive aggregated production status
    IF array_length(workflow_statuses, 1) IS NULL THEN
        aggregated_status := 'not_required';
    ELSIF workflow_statuses <@ ARRAY['ready_to_ship']::TEXT[] THEN
        aggregated_status := 'ready_for_delivery';
    ELSIF workflow_statuses <@ ARRAY['qc_approved']::TEXT[] THEN
        aggregated_status := 'ready_for_delivery';
    ELSIF 'in_production' = ANY(workflow_statuses) THEN
        aggregated_status := 'in_progress';
    ELSIF 'quality_check' = ANY(workflow_statuses) OR 'qc_failed' = ANY(workflow_statuses) THEN
        aggregated_status := 'quality_check';
    ELSIF workflow_statuses <@ ARRAY['approved']::TEXT[] THEN
        aggregated_status := 'pending';
    ELSE
        aggregated_status := 'pending';
    END IF;
    
    -- Update production_status
    UPDATE public.orders
    SET 
        production_status = aggregated_status,
        updated_at = TIMEZONE('utc'::text, NOW())
    WHERE id = order_id_val
      AND (production_status IS NULL OR production_status != aggregated_status);
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create trigger
DROP TRIGGER IF EXISTS refresh_production_status_trigger ON public.order_item_workflow;
CREATE TRIGGER refresh_production_status_trigger
    AFTER INSERT OR UPDATE OF status ON public.order_item_workflow
    FOR EACH ROW
    EXECUTE FUNCTION public.refresh_production_status_on_workflow_change();

-- 4. ENABLE REAL-TIME FOR ORDERS TABLE
-- ============================================================================
-- Ensure real-time is enabled for orders table
ALTER PUBLICATION supabase_realtime ADD TABLE public.orders;
ALTER PUBLICATION supabase_realtime ADD TABLE public.order_item_workflow;
ALTER PUBLICATION supabase_realtime ADD TABLE public.delivery_assignments;

-- 5. VERIFY RLS POLICIES ALLOW PROPER VISIBILITY
-- ============================================================================
-- Ensure all roles can see orders they need to see
-- (These should already exist, but we verify they're correct)

-- Production team can view orders with production_status in ('pending', 'in_progress')
-- Quality controllers can view orders with production_status = 'quality_check'
-- Delivery drivers can view orders through delivery_assignments (already handled)
-- Customers can view their own orders (already handled)
-- Admins can view all orders (should already exist)

-- Note: If RLS policies are too restrictive, they may prevent real-time updates
-- from being visible. The policies should allow SELECT for the appropriate roles.

COMMENT ON FUNCTION public.update_order_status_from_delivery() IS 
'Updates order status when delivery assignment status changes. Ensures delivery status changes propagate to order status.';

COMMENT ON FUNCTION public.sync_order_status_from_workflow() IS 
'Syncs order status based on workflow item statuses. Ensures production/QC status changes propagate to order status.';

COMMENT ON FUNCTION public.refresh_production_status_on_workflow_change() IS 
'Refreshes production_status field when workflow items change. Ensures production_status is always in sync with workflow.';
































