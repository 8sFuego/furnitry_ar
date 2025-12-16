-- ============================================================================
-- COMPLETE PRODUCTION AND QUALITY CONTROL WORKFLOW FIX
-- ============================================================================
-- This is the FINAL and COMPLETE fix for ALL production and QC workflow issues.
-- Run this SQL file in Supabase SQL Editor to fix everything.
--
-- WHAT THIS FIXES:
-- ✅ Production team can view orders with status 'waiting_for_qc'
-- ✅ Quality controllers can view orders waiting for QC with FULL order details (order_id, order_number, etc.)
-- ✅ Approved items do NOT loop back to pending queue
-- ✅ Proper status mappings between all status fields
-- ✅ All RLS policies allow proper access
-- ✅ Triggers handle automatic workflow transitions
-- ============================================================================

-- ============================================================================
-- PART 1: CREATE/REPLACE HELPER FUNCTIONS FOR ROLE CHECKING
-- ============================================================================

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
-- PART 2: FIX PRODUCTION_ORDERS RLS POLICIES
-- ============================================================================

-- Drop ALL existing policies on production_orders
DO $$
DECLARE
    policy_record RECORD;
BEGIN
    FOR policy_record IN
        SELECT policyname FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'production_orders'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON public.production_orders', policy_record.policyname);
    END LOOP;
END $$;

ALTER TABLE public.production_orders ENABLE ROW LEVEL SECURITY;

-- Production team can view ALL production orders
CREATE POLICY "Production team can view all production orders"
    ON public.production_orders FOR SELECT
    USING (
        public.has_production_role()
        OR public.has_admin_role()
    );

-- Production team can update ALL production orders
CREATE POLICY "Production team can update all production orders"
    ON public.production_orders FOR UPDATE
    USING (
        public.has_production_role()
        OR public.has_admin_role()
    )
    WITH CHECK (
        public.has_production_role()
        OR public.has_admin_role()
    );

-- Production team can insert production orders
CREATE POLICY "Production team can insert production orders"
    ON public.production_orders FOR INSERT
    WITH CHECK (
        public.has_production_role()
        OR public.has_admin_role()
    );

-- Quality controllers can view production orders (for reference)
CREATE POLICY "QC can view production orders"
    ON public.production_orders FOR SELECT
    USING (
        public.has_quality_controller_role()
        OR public.has_admin_role()
    );

-- ============================================================================
-- PART 3: FIX QUALITY_CHECKS RLS POLICIES
-- ============================================================================

-- Drop ALL existing policies on quality_checks
DO $$
DECLARE
    policy_record RECORD;
BEGIN
    FOR policy_record IN
        SELECT policyname FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'quality_checks'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON public.quality_checks', policy_record.policyname);
    END LOOP;
END $$;

ALTER TABLE public.quality_checks ENABLE ROW LEVEL SECURITY;

-- Production team and QC can insert quality checks
CREATE POLICY "Production team and QC can insert quality checks"
    ON public.quality_checks FOR INSERT
    WITH CHECK (
        public.has_production_role()
        OR public.has_quality_controller_role()
        OR public.has_admin_role()
    );

-- QC, Production team, and Admins can view ALL quality checks
CREATE POLICY "QC and production team can view all quality checks"
    ON public.quality_checks FOR SELECT
    USING (
        public.has_quality_controller_role()
        OR public.has_production_role()
        OR public.has_admin_role()
    );

-- QC and Admins can update all quality checks
CREATE POLICY "QC and admins can update all quality checks"
    ON public.quality_checks FOR UPDATE
    USING (
        public.has_quality_controller_role()
        OR public.has_admin_role()
    )
    WITH CHECK (
        public.has_quality_controller_role()
        OR public.has_admin_role()
    );

-- ============================================================================
-- PART 4: FIX ORDERS TABLE RLS POLICIES FOR PRODUCTION TEAM
-- ============================================================================

-- Drop existing production team policies
DROP POLICY IF EXISTS "Orders: production team can update" ON public.orders;
DROP POLICY IF EXISTS "Orders: production team can view" ON public.orders;
DROP POLICY IF EXISTS "Orders: production team can view production orders" ON public.orders;
DROP POLICY IF EXISTS "Orders: production team can update production orders" ON public.orders;
DROP POLICY IF EXISTS "Production team can view production orders" ON public.orders;

-- Production team can view orders in production workflow (INCLUDING waiting_for_qc)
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

-- Production team can update orders in production workflow
CREATE POLICY "Orders: production team can update production orders"
    ON public.orders FOR UPDATE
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
    )
    WITH CHECK (
        (
            public.has_production_role()
            AND status IN (
                'waiting_for_production',
                'in_production',
                'waiting_for_qc',
                'ready_for_delivery'
            )
        )
        OR public.has_admin_role()
    );

-- ============================================================================
-- PART 5: FIX ORDERS TABLE RLS POLICIES FOR QUALITY CONTROLLER
-- ============================================================================

-- Drop existing QC policies
DROP POLICY IF EXISTS "Orders: QC can view ready for delivery orders" ON public.orders;
DROP POLICY IF EXISTS "Orders: QC team can view" ON public.orders;
DROP POLICY IF EXISTS "Quality controllers can view QC orders" ON public.orders;
DROP POLICY IF EXISTS "Orders: QC can view QC orders" ON public.orders;
DROP POLICY IF EXISTS "Orders: QC can update QC orders" ON public.orders;

-- Quality controller can view orders waiting for QC or with quality checks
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

-- Quality controller can update orders
CREATE POLICY "Orders: QC can update QC orders"
    ON public.orders FOR UPDATE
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
            )
        )
        OR public.has_admin_role()
    )
    WITH CHECK (
        (
            public.has_quality_controller_role()
            AND status IN ('waiting_for_qc', 'ready_for_delivery')
        )
        OR public.has_admin_role()
    );

-- ============================================================================
-- PART 6: FIX ORDER_ITEMS RLS POLICIES
-- ============================================================================

-- Drop existing policies
DROP POLICY IF EXISTS "Production team can view production order items" ON public.order_items;
DROP POLICY IF EXISTS "Order items: QC can view approved items" ON public.order_items;
DROP POLICY IF EXISTS "Quality controllers can view QC order items" ON public.order_items;
DROP POLICY IF EXISTS "Order items: QC can view QC items" ON public.order_items;
DROP POLICY IF EXISTS "Order items: Production team can view production items" ON public.order_items;

-- Production team can view order_items for orders in production workflow
CREATE POLICY "Order items: Production team can view production items"
    ON public.order_items FOR SELECT
    USING (
        (
            public.has_production_role()
            AND EXISTS (
                SELECT 1 FROM public.orders
                WHERE orders.id = order_items.order_id
                AND (
                    orders.status = 'waiting_for_production'
                    OR EXISTS (
                        SELECT 1 FROM public.production_orders
                        WHERE production_orders.order_id = orders.id
                        AND production_orders.order_item_id = order_items.id
                    )
                    OR orders.status IN ('in_production', 'waiting_for_qc')
                    OR orders.production_status IN ('pending', 'in_progress', 'quality_check')
                )
            )
        )
        OR public.has_admin_role()
    );

-- Quality controller can view order_items for orders with quality checks
CREATE POLICY "Order items: QC can view QC items"
    ON public.order_items FOR SELECT
    USING (
        (
            public.has_quality_controller_role()
            AND EXISTS (
                SELECT 1 FROM public.orders
                WHERE orders.id = order_items.order_id
                AND (
                    orders.status = 'waiting_for_qc'
                    OR orders.production_status = 'quality_check'
                    OR EXISTS (
                        SELECT 1 FROM public.quality_checks
                        WHERE quality_checks.order_item_id = order_items.id
                        AND quality_checks.order_id = orders.id
                    )
                    OR orders.status = 'ready_for_delivery'
                )
            )
        )
        OR public.has_admin_role()
    );

-- ============================================================================
-- PART 7: AUTO-CREATE PRODUCTION_ORDERS WHEN ORDER STATUS = 'waiting_for_production'
-- ============================================================================

CREATE OR REPLACE FUNCTION public.create_production_orders_on_waiting_for_production()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF NEW.status = 'waiting_for_production' 
       AND (OLD.status IS NULL OR OLD.status != 'waiting_for_production')
       AND NEW.requires_production = true
    THEN
        IF NOT EXISTS (
            SELECT 1 FROM public.production_orders
            WHERE order_id = NEW.id
        ) THEN
            INSERT INTO public.production_orders (
                order_id,
                order_item_id,
                status,
                priority
            )
            SELECT 
                NEW.id,
                oi.id,
                'pending',
                'normal'
            FROM public.order_items oi
            WHERE oi.order_id = NEW.id;
            
            UPDATE public.orders
            SET production_status = 'pending'
            WHERE id = NEW.id
            AND production_status = 'not_required';
        END IF;
    END IF;
    
    RETURN NEW;
END;
$$;

GRANT EXECUTE ON FUNCTION public.create_production_orders_on_waiting_for_production() TO authenticated;

DROP TRIGGER IF EXISTS create_production_orders_on_waiting_for_production_trigger ON public.orders;

CREATE TRIGGER create_production_orders_on_waiting_for_production_trigger
    AFTER UPDATE OF status ON public.orders
    FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status)
    EXECUTE FUNCTION public.create_production_orders_on_waiting_for_production();

-- ============================================================================
-- PART 8: QUALITY CHECK APPROVAL WORKFLOW - PREVENT LOOPING
-- ============================================================================

CREATE OR REPLACE FUNCTION public.handle_quality_check_approval()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    pending_count INTEGER;
BEGIN
    IF NEW.status = 'approved' 
       AND (OLD.status IS NULL OR OLD.status != 'approved')
    THEN
        -- Update production_orders status to 'completed' for this item
        UPDATE public.production_orders
        SET status = 'completed',
            actual_completion_date = COALESCE(actual_completion_date, NOW()),
            updated_at = NOW()
        WHERE order_item_id = NEW.order_item_id
          AND order_id = NEW.order_id
          AND status != 'completed';
        
        -- Check if ALL quality checks for this order are approved/passed
        SELECT COUNT(*) INTO pending_count
        FROM public.quality_checks
        WHERE order_id = NEW.order_id
          AND status NOT IN ('approved', 'passed');
        
        -- If all items are approved, update order status to ready_for_delivery
        IF pending_count = 0 THEN
            UPDATE public.orders
            SET status = 'ready_for_delivery',
                production_status = 'ready_to_ship',
                updated_at = NOW()
            WHERE id = NEW.order_id
              AND status != 'ready_for_delivery';
        END IF;
    END IF;
    
    RETURN NEW;
END;
$$;

GRANT EXECUTE ON FUNCTION public.handle_quality_check_approval() TO authenticated;

DROP TRIGGER IF EXISTS handle_quality_check_approval_trigger ON public.quality_checks;

CREATE TRIGGER handle_quality_check_approval_trigger
    AFTER UPDATE OF status ON public.quality_checks
    FOR EACH ROW
    WHEN (NEW.status = 'approved' AND NEW.status IS DISTINCT FROM OLD.status)
    EXECUTE FUNCTION public.handle_quality_check_approval();

-- ============================================================================
-- PART 9: CREATE VIEWS FOR EASIER QUERYING WITH ALL DETAILS
-- ============================================================================

-- View for quality controller - includes ALL order details
DROP VIEW IF EXISTS public.quality_check_details CASCADE;

CREATE VIEW public.quality_check_details AS
SELECT 
    qc.id AS quality_check_id,
    qc.status AS quality_check_status,
    qc.notes AS quality_check_notes,
    qc.check_date,
    qc.defects,
    qc.images,
    qc.created_at AS quality_check_created_at,
    qc.updated_at AS quality_check_updated_at,
    qc.quality_controller_id,
    oi.id AS order_item_id,
    oi.furniture_name,
    oi.quantity AS item_quantity,
    oi.furniture_price AS item_price,
    oi.subtotal AS item_subtotal,
    oi.furniture_id,
    o.id AS order_id,
    o.order_number,
    o.status AS order_status,
    o.production_status AS order_production_status,
    o.total_amount AS order_total,
    o.created_at AS order_created_at,
    o.customer_id,
    u.full_name AS customer_name,
    u.email AS customer_email
FROM public.quality_checks qc
INNER JOIN public.order_items oi ON qc.order_item_id = oi.id
INNER JOIN public.orders o ON qc.order_id = o.id
LEFT JOIN public.users u ON o.customer_id = u.id;

GRANT SELECT ON public.quality_check_details TO authenticated;

-- View for production team - includes ALL order details
DROP VIEW IF EXISTS public.production_order_details CASCADE;

CREATE VIEW public.production_order_details AS
SELECT 
    po.id AS production_order_id,
    po.status AS production_order_status,
    po.priority,
    po.start_date,
    po.estimated_completion_date,
    po.actual_completion_date,
    po.production_notes,
    po.assigned_to,
    po.created_at AS production_order_created_at,
    po.updated_at AS production_order_updated_at,
    oi.id AS order_item_id,
    oi.furniture_name,
    oi.quantity AS item_quantity,
    oi.furniture_price AS item_price,
    oi.subtotal AS item_subtotal,
    oi.furniture_id,
    o.id AS order_id,
    o.order_number,
    o.status AS order_status,
    o.production_status AS order_production_status,
    o.total_amount AS order_total,
    o.created_at AS order_created_at,
    o.requires_production,
    o.customer_id,
    u.full_name AS customer_name,
    u.email AS customer_email
FROM public.production_orders po
INNER JOIN public.order_items oi ON po.order_item_id = oi.id
INNER JOIN public.orders o ON po.order_id = o.id
LEFT JOIN public.users u ON o.customer_id = u.id;

GRANT SELECT ON public.production_order_details TO authenticated;

-- ============================================================================
-- END OF COMPREHENSIVE FIX
-- ============================================================================
-- ✅ All fixes applied! Production and QC workflows should now work correctly.
-- ============================================================================



































