-- ============================================================================
-- FINAL COMPREHENSIVE FIX FOR PRODUCTION AND QUALITY CONTROL WORKFLOW
-- ============================================================================
-- This is the COMPLETE and FINAL fix for all production and QC workflow issues.
-- Run this SQL file to fix ALL problems with production and quality control workflows.
--
-- FIXES:
-- 1. Production team can view ALL orders in production workflow (including waiting_for_qc)
-- 2. Quality controllers can view ALL orders waiting for QC with full order details
-- 3. Proper status mappings between orders.status, orders.production_status, production_orders.status
-- 4. Quality check approval prevents looping back to pending queue
-- 5. All RLS policies allow proper access with order details visible
-- 6. Views created for easier querying with all necessary joins
-- ============================================================================

-- ============================================================================
-- 1. CREATE/REPLACE HELPER FUNCTIONS FOR ROLE CHECKING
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
-- 2. DROP ALL EXISTING POLICIES TO START FRESH
-- ============================================================================

-- Drop all existing policies on production_orders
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

-- Drop all existing policies on quality_checks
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

-- Drop production team policies on orders
DROP POLICY IF EXISTS "Orders: production team can update" ON public.orders;
DROP POLICY IF EXISTS "Orders: production team can view" ON public.orders;
DROP POLICY IF EXISTS "Orders: production team can view production orders" ON public.orders;
DROP POLICY IF EXISTS "Orders: production team can update production orders" ON public.orders;
DROP POLICY IF EXISTS "Production team can view production orders" ON public.orders;

-- Drop QC policies on orders
DROP POLICY IF EXISTS "Orders: QC can view ready for delivery orders" ON public.orders;
DROP POLICY IF EXISTS "Orders: QC team can view" ON public.orders;
DROP POLICY IF EXISTS "Quality controllers can view QC orders" ON public.orders;
DROP POLICY IF EXISTS "Orders: QC can view QC orders" ON public.orders;
DROP POLICY IF EXISTS "Orders: QC can update QC orders" ON public.orders;

-- Drop policies on order_items
DROP POLICY IF EXISTS "Production team can view production order items" ON public.order_items;
DROP POLICY IF EXISTS "Order items: QC can view approved items" ON public.order_items;
DROP POLICY IF EXISTS "Quality controllers can view QC order items" ON public.order_items;
DROP POLICY IF EXISTS "Order items: QC can view QC items" ON public.order_items;
DROP POLICY IF EXISTS "Order items: Production team can view production items" ON public.order_items;

-- ============================================================================
-- 3. PRODUCTION_ORDERS RLS POLICIES
-- ============================================================================

ALTER TABLE public.production_orders ENABLE ROW LEVEL SECURITY;

-- Production team can view ALL production orders (not just assigned)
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
-- 4. QUALITY_CHECKS RLS POLICIES
-- ============================================================================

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
-- 5. ORDERS TABLE RLS POLICIES FOR PRODUCTION TEAM
-- ============================================================================

-- Production team can view orders in production workflow
CREATE POLICY "Orders: production team can view production orders"
    ON public.orders FOR SELECT
    USING (
        (
            public.has_production_role()
            AND (
                -- View orders waiting for production
                status = 'waiting_for_production'
                OR
                -- View orders that have production_orders
                EXISTS (
                    SELECT 1 FROM public.production_orders
                    WHERE production_orders.order_id = orders.id
                )
                OR
                -- View orders in production workflow (including waiting for QC)
                status IN ('in_production', 'waiting_for_qc')
                OR
                -- View orders with production_status indicating production work
                production_status IN ('pending', 'in_progress', 'quality_check')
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
-- 6. ORDERS TABLE RLS POLICIES FOR QUALITY CONTROLLER
-- ============================================================================

-- Quality controller can view orders waiting for QC or with quality checks
CREATE POLICY "Orders: QC can view QC orders"
    ON public.orders FOR SELECT
    USING (
        (
            public.has_quality_controller_role()
            AND (
                -- View orders waiting for quality check
                status = 'waiting_for_qc'
                OR
                -- View orders with production_status = 'quality_check'
                production_status = 'quality_check'
                OR
                -- View orders that have quality_checks records (ANY status)
                EXISTS (
                    SELECT 1 FROM public.quality_checks
                    WHERE quality_checks.order_id = orders.id
                )
                OR
                -- View orders ready for delivery (all items approved)
                status = 'ready_for_delivery'
            )
        )
        OR public.has_admin_role()
    );

-- Quality controller can update orders (to move to ready_for_delivery)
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
-- 7. ORDER_ITEMS RLS POLICIES
-- ============================================================================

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
-- 8. AUTO-CREATE PRODUCTION_ORDERS WHEN ORDER STATUS CHANGES TO 'waiting_for_production'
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
-- 9. QUALITY CHECK APPROVAL WORKFLOW - PREVENT LOOPING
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
    -- Only process when status changes TO 'approved'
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
        
        -- If all items are approved, update order status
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
-- 10. CREATE HELPFUL VIEWS FOR EASIER QUERYING
-- ============================================================================

-- View for quality controller to query quality checks with all order details
CREATE OR REPLACE VIEW public.quality_check_details AS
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

-- View for production team to query production orders with all details
CREATE OR REPLACE VIEW public.production_order_details AS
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
-- After running this migration:
-- 1. Production team can see orders with status 'waiting_for_qc' in production orders list
-- 2. Quality controllers can see all orders waiting for QC with full order details
-- 3. Approved items will NOT loop back to pending queue
-- 4. All status mappings are correct
-- ============================================================================



































