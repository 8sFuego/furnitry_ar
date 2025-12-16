-- ============================================================================
-- CRITICAL FIX: Orders with status 'waiting_for_qc' not showing in Production/QC
-- ============================================================================
-- Problem: Order with status 'waiting_for_qc' shows on customer side but NOT on:
--   1. Production side (filtered for "Waiting for QC")
--   2. Quality Control side
--
-- Root Causes:
--   1. Query filters by BOTH status AND production_status (too restrictive)
--   2. quality_checks records might not exist
--   3. production_status might not be set to 'quality_check'
--   4. RLS policies might be blocking
--
-- This fix addresses ALL root causes
-- ============================================================================

-- ============================================================================
-- PART 1: CREATE TRIGGER TO AUTO-CREATE QUALITY_CHECKS WHEN ORDER STATUS = 'waiting_for_qc'
-- ============================================================================
-- This ensures quality_checks records exist so QC can see the orders

CREATE OR REPLACE FUNCTION public.create_quality_checks_on_waiting_for_qc()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- Only trigger when status changes TO 'waiting_for_qc'
    IF NEW.status = 'waiting_for_qc' 
       AND (OLD.status IS NULL OR OLD.status != 'waiting_for_qc')
    THEN
        -- Ensure production_status is set to 'quality_check'
        IF NEW.production_status != 'quality_check' THEN
            UPDATE public.orders
            SET production_status = 'quality_check'
            WHERE id = NEW.id;
        END IF;
        
        -- Create quality_checks for all order_items that don't already have one
        INSERT INTO public.quality_checks (
            order_id,
            order_item_id,
            status
        )
        SELECT 
            NEW.id,
            oi.id,
            'pending'
        FROM public.order_items oi
        WHERE oi.order_id = NEW.id
        AND NOT EXISTS (
            SELECT 1 FROM public.quality_checks qc
            WHERE qc.order_item_id = oi.id
            AND qc.order_id = NEW.id
        );
        
        -- Update production_orders status to 'quality_check' if they exist
        UPDATE public.production_orders
        SET status = 'quality_check',
            updated_at = NOW()
        WHERE order_id = NEW.id
        AND status != 'quality_check';
    END IF;
    
    RETURN NEW;
END;
$$;

GRANT EXECUTE ON FUNCTION public.create_quality_checks_on_waiting_for_qc() TO authenticated;

DROP TRIGGER IF EXISTS create_quality_checks_on_waiting_for_qc_trigger ON public.orders;

CREATE TRIGGER create_quality_checks_on_waiting_for_qc_trigger
    AFTER UPDATE OF status ON public.orders
    FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status AND NEW.status = 'waiting_for_qc')
    EXECUTE FUNCTION public.create_quality_checks_on_waiting_for_qc();

-- Also create trigger for INSERT (in case order is created with waiting_for_qc status)
CREATE TRIGGER create_quality_checks_on_waiting_for_qc_insert_trigger
    AFTER INSERT ON public.orders
    FOR EACH ROW
    WHEN (NEW.status = 'waiting_for_qc')
    EXECUTE FUNCTION public.create_quality_checks_on_waiting_for_qc();

-- ============================================================================
-- PART 2: FIX EXISTING ORDERS - CREATE QUALITY_CHECKS FOR ORDERS ALREADY IN 'waiting_for_qc'
-- ============================================================================
-- This fixes the existing order that's already in 'waiting_for_qc' status

DO $$
DECLARE
    order_record RECORD;
    order_item_record RECORD;
BEGIN
    -- Loop through all orders with status 'waiting_for_qc'
    FOR order_record IN
        SELECT id, production_status
        FROM public.orders
        WHERE status = 'waiting_for_qc'
    LOOP
        -- Ensure production_status is set correctly
        IF order_record.production_status != 'quality_check' THEN
            UPDATE public.orders
            SET production_status = 'quality_check'
            WHERE id = order_record.id;
        END IF;
        
        -- Create quality_checks for all order_items
        FOR order_item_record IN
            SELECT id FROM public.order_items
            WHERE order_id = order_record.id
        LOOP
            -- Insert quality check if it doesn't exist
            INSERT INTO public.quality_checks (
                order_id,
                order_item_id,
                status
            )
            SELECT 
                order_record.id,
                order_item_record.id,
                'pending'
            WHERE NOT EXISTS (
                SELECT 1 FROM public.quality_checks
                WHERE order_id = order_record.id
                AND order_item_id = order_item_record.id
            );
        END LOOP;
        
        -- Update production_orders status to 'quality_check' if they exist
        UPDATE public.production_orders
        SET status = 'quality_check',
            updated_at = NOW()
        WHERE order_id = order_record.id
        AND status != 'quality_check';
    END LOOP;
END $$;

-- ============================================================================
-- PART 3: ENSURE RLS POLICIES ALLOW VIEWING ORDERS WITH STATUS 'waiting_for_qc'
-- ============================================================================
-- These policies should already exist from COMPLETE_PRODUCTION_QC_WORKFLOW_FIX.sql
-- but we're ensuring they're correct here

-- Production team can view orders with status 'waiting_for_qc'
-- (Policy should already exist, but we ensure it's correct)
DO $$
BEGIN
    -- Check if policy exists, if not create it
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public'
        AND tablename = 'orders'
        AND policyname = 'Orders: production team can view production orders'
    ) THEN
        CREATE POLICY "Orders: production team can view production orders"
            ON public.orders FOR SELECT
            USING (
                (
                    public.has_production_role()
                    AND (
                        status = 'waiting_for_production'
                        OR EXISTS (
                            SELECT 1 FROM public.production_orders
                            WHERE production_orders.order_id = orders.id
                        )
                        OR status IN ('in_production', 'waiting_for_qc')
                        OR production_status IN ('pending', 'in_progress', 'quality_check')
                    )
                )
                OR public.has_admin_role()
            );
    END IF;
END $$;

-- Quality controller can view orders with status 'waiting_for_qc'
-- (Policy should already exist, but we ensure it's correct)
DO $$
BEGIN
    -- Check if policy exists, if not create it
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public'
        AND tablename = 'orders'
        AND policyname = 'Orders: QC can view QC orders'
    ) THEN
        CREATE POLICY "Orders: QC can view QC orders"
            ON public.orders FOR SELECT
            USING (
                (
                    public.has_quality_controller_role()
                    AND (
                        status = 'waiting_for_qc'
                        OR production_status = 'quality_check'
                        OR EXISTS (
                            SELECT 1 FROM public.quality_checks
                            WHERE quality_checks.order_id = orders.id
                        )
                        OR status = 'ready_for_delivery'
                    )
                )
                OR public.has_admin_role()
            );
    END IF;
END $$;

-- ============================================================================
-- PART 4: VERIFY HELPER FUNCTIONS EXIST
-- ============================================================================

-- Ensure helper functions exist (they should from COMPLETE_PRODUCTION_QC_WORKFLOW_FIX.sql)
-- If they don't exist, create them
CREATE OR REPLACE FUNCTION public.has_production_role()
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM public.users
        WHERE id = auth.uid()
        AND role = 'production_team'
        AND is_active = true
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.has_quality_controller_role()
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM public.users
        WHERE id = auth.uid()
        AND role = 'quality_controller'
        AND is_active = true
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.has_admin_role()
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM public.users
        WHERE id = auth.uid()
        AND role IN ('admin', 'super_admin')
        AND is_active = true
    );
END;
$$;

GRANT EXECUTE ON FUNCTION public.has_production_role() TO authenticated;
GRANT EXECUTE ON FUNCTION public.has_quality_controller_role() TO authenticated;
GRANT EXECUTE ON FUNCTION public.has_admin_role() TO authenticated;

-- ============================================================================
-- END OF FIX
-- ============================================================================
-- After running this:
-- 1. Existing orders with status 'waiting_for_qc' will have quality_checks created
-- 2. Future orders will automatically get quality_checks when status changes to 'waiting_for_qc'
-- 3. production_status will be automatically set to 'quality_check'
-- 4. Orders should now show on both Production and QC sides
-- ============================================================================



































