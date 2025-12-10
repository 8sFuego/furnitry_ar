-- ============================================================================
-- FIX DELIVERY STATUS PROPAGATION ISSUE
-- ============================================================================
-- This migration ensures that when delivery driver marks order as 'delivered',
-- the orders.status is immediately updated to 'delivered' so customer and admin
-- can see the updated status.
-- ============================================================================

-- 1. VERIFY AND RECREATE DELIVERY TRIGGER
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
        
        -- Log the update (for debugging)
        RAISE NOTICE 'Updated order % status to % from delivery assignment status %', 
            NEW.order_id, order_status_map, NEW.status;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Drop and recreate trigger to ensure it's active
DROP TRIGGER IF EXISTS update_order_from_delivery_assignment ON public.delivery_assignments;
CREATE TRIGGER update_order_from_delivery_assignment
    AFTER UPDATE OF status ON public.delivery_assignments
    FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status)
    EXECUTE FUNCTION public.update_order_status_from_delivery();

-- 2. VERIFY TRIGGER EXISTS
-- ============================================================================
-- Run this query to verify the trigger exists:
-- SELECT 
--     trigger_name, 
--     event_manipulation, 
--     event_object_table,
--     action_statement
-- FROM information_schema.triggers
-- WHERE trigger_name = 'update_order_from_delivery_assignment';

-- 3. TEST THE TRIGGER
-- ============================================================================
-- To test, run:
-- UPDATE delivery_assignments 
-- SET status = 'delivered' 
-- WHERE order_id = 'YOUR_ORDER_ID';
-- 
-- Then check:
-- SELECT id, status, delivered_at FROM orders WHERE id = 'YOUR_ORDER_ID';
-- Should show status = 'delivered'

-- 4. ENABLE REAL-TIME FOR IMMEDIATE UPDATES
-- ============================================================================
-- Ensure real-time is enabled for orders table
-- Note: If tables are already in the publication, these will error but that's safe to ignore
DO $$
BEGIN
    -- Add orders table to realtime publication if not already added
    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables 
        WHERE pubname = 'supabase_realtime' 
        AND tablename = 'orders' 
        AND schemaname = 'public'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.orders;
    END IF;
    
    -- Add delivery_assignments table to realtime publication if not already added
    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables 
        WHERE pubname = 'supabase_realtime' 
        AND tablename = 'delivery_assignments' 
        AND schemaname = 'public'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.delivery_assignments;
    END IF;
END $$;

-- 5. GRANT PERMISSIONS FOR TRIGGER
-- ============================================================================
-- Ensure the trigger function has proper permissions
GRANT EXECUTE ON FUNCTION public.update_order_status_from_delivery() TO authenticated;
GRANT EXECUTE ON FUNCTION public.update_order_status_from_delivery() TO service_role;

COMMENT ON FUNCTION public.update_order_status_from_delivery() IS 
'Updates order status when delivery assignment status changes. 
Maps: delivered → delivered, out_for_delivery → out_for_delivery, etc.
This ensures customer and admin see updated status immediately.';

-- ============================================================================
-- TROUBLESHOOTING
-- ============================================================================
-- If trigger still doesn't work:
-- 1. Check if RLS policies allow the trigger to update orders
-- 2. Check trigger logs: SELECT * FROM pg_stat_user_triggers;
-- 3. Manually test: UPDATE delivery_assignments SET status = 'delivered' WHERE id = '...';
-- 4. Check if order status updates: SELECT status FROM orders WHERE id = '...';

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

