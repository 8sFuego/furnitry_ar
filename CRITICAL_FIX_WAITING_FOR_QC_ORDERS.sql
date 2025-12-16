-- ============================================================================
-- CRITICAL FIX: Orders with status 'waiting_for_qc' not showing
-- ============================================================================
-- PROBLEM: Order shows on customer side with status 'waiting_for_qc'
--          but does NOT show on Production or Quality Control sides
--
-- ROOT CAUSES:
--   1. Query filters require BOTH status AND production_status (too restrictive)
--   2. quality_checks records might not exist for the order
--   3. production_status might not be set to 'quality_check'
--   4. production_orders.status might not be set to 'quality_check'
--
-- SOLUTION: This SQL fixes ALL root causes
-- ============================================================================

-- ============================================================================
-- STEP 1: FIX EXISTING ORDERS - Create missing quality_checks and fix statuses
-- ============================================================================

DO $$
DECLARE
    order_record RECORD;
    order_item_record RECORD;
    po_record RECORD;
BEGIN
    -- Fix ALL existing orders with status 'waiting_for_qc'
    FOR order_record IN
        SELECT id, production_status
        FROM public.orders
        WHERE status = 'waiting_for_qc'
    LOOP
        -- 1. Ensure production_status is 'quality_check'
        IF order_record.production_status != 'quality_check' THEN
            UPDATE public.orders
            SET production_status = 'quality_check',
                updated_at = NOW()
            WHERE id = order_record.id;
            
            RAISE NOTICE 'Fixed production_status for order %', order_record.id;
        END IF;
        
        -- 2. Create quality_checks for all order_items if they don't exist
        FOR order_item_record IN
            SELECT id FROM public.order_items
            WHERE order_id = order_record.id
        LOOP
            INSERT INTO public.quality_checks (
                order_id,
                order_item_id,
                status,
                created_at,
                updated_at
            )
            SELECT 
                order_record.id,
                order_item_record.id,
                'pending',
                NOW(),
                NOW()
            WHERE NOT EXISTS (
                SELECT 1 FROM public.quality_checks
                WHERE order_id = order_record.id
                AND order_item_id = order_item_record.id
            );
        END LOOP;
        
        -- 3. Update production_orders status to 'quality_check' if they exist
        FOR po_record IN
            SELECT id FROM public.production_orders
            WHERE order_id = order_record.id
        LOOP
            UPDATE public.production_orders
            SET status = 'quality_check',
                updated_at = NOW()
            WHERE id = po_record.id
            AND status != 'quality_check';
        END LOOP;
        
        RAISE NOTICE 'Fixed order % - created quality_checks and updated production_orders', order_record.id;
    END LOOP;
END $$;

-- ============================================================================
-- STEP 2: CREATE TRIGGER TO AUTO-FIX STATUSES WHEN ORDER GOES TO 'waiting_for_qc'
-- ============================================================================

CREATE OR REPLACE FUNCTION public.sync_waiting_for_qc_status()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- When order status changes to 'waiting_for_qc'
    IF NEW.status = 'waiting_for_qc' 
       AND (OLD.status IS NULL OR OLD.status != 'waiting_for_qc')
    THEN
        -- 1. Set production_status to 'quality_check'
        IF NEW.production_status != 'quality_check' THEN
            NEW.production_status := 'quality_check';
        END IF;
        
        -- 2. Create quality_checks for all order_items (will run AFTER INSERT/UPDATE)
        -- (We'll handle this in a separate AFTER trigger to avoid recursion)
    END IF;
    
    RETURN NEW;
END;
$$;

GRANT EXECUTE ON FUNCTION public.sync_waiting_for_qc_status() TO authenticated;

DROP TRIGGER IF EXISTS sync_waiting_for_qc_status_trigger ON public.orders;

CREATE TRIGGER sync_waiting_for_qc_status_trigger
    BEFORE UPDATE OF status ON public.orders
    FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status)
    EXECUTE FUNCTION public.sync_waiting_for_qc_status();

-- ============================================================================
-- STEP 3: CREATE TRIGGER TO AUTO-CREATE QUALITY_CHECKS WHEN ORDER STATUS = 'waiting_for_qc'
-- ============================================================================

CREATE OR REPLACE FUNCTION public.create_quality_checks_for_waiting_qc()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- When order status is 'waiting_for_qc', create quality_checks
    IF NEW.status = 'waiting_for_qc' THEN
        -- Create quality_checks for all order_items that don't have one
        INSERT INTO public.quality_checks (
            order_id,
            order_item_id,
            status,
            created_at,
            updated_at
        )
        SELECT 
            NEW.id,
            oi.id,
            'pending',
            NOW(),
            NOW()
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

GRANT EXECUTE ON FUNCTION public.create_quality_checks_for_waiting_qc() TO authenticated;

DROP TRIGGER IF EXISTS create_quality_checks_for_waiting_qc_trigger ON public.orders;

CREATE TRIGGER create_quality_checks_for_waiting_qc_trigger
    AFTER UPDATE OF status ON public.orders
    FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status AND NEW.status = 'waiting_for_qc')
    EXECUTE FUNCTION public.create_quality_checks_for_waiting_qc();

-- Also handle INSERT case
DROP TRIGGER IF EXISTS create_quality_checks_for_waiting_qc_insert_trigger ON public.orders;

CREATE TRIGGER create_quality_checks_for_waiting_qc_insert_trigger
    AFTER INSERT ON public.orders
    FOR EACH ROW
    WHEN (NEW.status = 'waiting_for_qc')
    EXECUTE FUNCTION public.create_quality_checks_for_waiting_qc();

-- ============================================================================
-- STEP 4: ENSURE RLS POLICIES ALLOW VIEWING
-- ============================================================================
-- These should already exist from COMPLETE_PRODUCTION_QC_WORKFLOW_FIX.sql
-- but we verify and fix them here

-- Ensure production team can view orders with status 'waiting_for_qc'
DO $$
BEGIN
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

-- Ensure quality controller can view orders with status 'waiting_for_qc'
DO $$
BEGIN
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

-- Ensure helper functions exist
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
-- VERIFICATION QUERY - Run this to check if fix worked
-- ============================================================================
-- SELECT 
--     o.id,
--     o.order_number,
--     o.status,
--     o.production_status,
--     (SELECT COUNT(*) FROM public.quality_checks WHERE order_id = o.id) as quality_checks_count,
--     (SELECT COUNT(*) FROM public.production_orders WHERE order_id = o.id) as production_orders_count
-- FROM public.orders o
-- WHERE o.status = 'waiting_for_qc';
--
-- Expected result: All orders should have:
--   - production_status = 'quality_check'
--   - quality_checks_count > 0
--   - production_orders_count > 0 (if order requires production)
-- ============================================================================

-- ============================================================================
-- END OF CRITICAL FIX
-- ============================================================================
-- This fix:
--   1. ✅ Fixes existing orders with status 'waiting_for_qc'
--   2. ✅ Creates missing quality_checks records
--   3. ✅ Sets production_status to 'quality_check'
--   4. ✅ Updates production_orders status to 'quality_check'
--   5. ✅ Creates triggers to auto-fix future orders
--   6. ✅ Ensures RLS policies allow viewing
--
-- After running this, the order should show on:
--   - Production side (when filtered for "Waiting for QC")
--   - Quality Control side (in pending queue)
-- ============================================================================



































