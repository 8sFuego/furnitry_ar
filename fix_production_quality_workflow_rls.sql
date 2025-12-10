-- ============================================================================
-- Fix RLS Policies for Production to Quality Control Workflow
-- ============================================================================
-- This migration fixes RLS policies to allow:
-- 1. Production team to view orders with status 'waiting_for_production' (even before production_orders exist)
-- 2. Production team to create quality checks when marking production as done
-- 3. Production team to view/update all production_orders for orders they're working on
-- 4. Production team to update order status from 'in_production' to 'waiting_for_qc'
-- 5. Auto-create production_orders when admin approves order to 'waiting_for_production'
-- 6. Quality controllers to properly access quality checks
-- ============================================================================

-- ============================================================================
-- 1. CREATE HELPER FUNCTIONS FOR ROLE CHECKING (SECURITY DEFINER)
-- ============================================================================
-- These functions must be created FIRST before they're used in policies
-- They bypass RLS to check user roles, preventing infinite recursion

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
    );
END;
$$;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION public.has_production_role() TO authenticated;
GRANT EXECUTE ON FUNCTION public.has_quality_controller_role() TO authenticated;
GRANT EXECUTE ON FUNCTION public.has_admin_role() TO authenticated;

-- ============================================================================
-- 2. FIX PRODUCTION_ORDERS RLS POLICIES
-- ============================================================================

-- Drop ALL existing policies on production_orders to start fresh
-- This ensures no conflicts with existing policies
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

-- Ensure RLS is enabled
ALTER TABLE public.production_orders ENABLE ROW LEVEL SECURITY;

-- Create new policies that allow production team to work with all production orders
-- (not just assigned ones, since they need to update all items in an order)

-- Policy: Production team can view all production orders
-- (They need to see all items in an order, not just assigned ones)
CREATE POLICY "Production team can view all production orders"
    ON public.production_orders FOR SELECT
    USING (
        -- Production team members can view all production orders
        public.has_production_role()
        OR
        -- Admins can view all
        public.has_admin_role()
    );

-- Policy: Production team can update all production orders
-- (They need to update all items when marking production as done)
CREATE POLICY "Production team can update all production orders"
    ON public.production_orders FOR UPDATE
    USING (
        -- Production team members can update all production orders
        public.has_production_role()
        OR
        -- Admins can update all
        public.has_admin_role()
    )
    WITH CHECK (
        -- Same check for WITH CHECK clause
        public.has_production_role()
        OR
        public.has_admin_role()
    );

-- Policy: Production team can insert production orders (if needed)
CREATE POLICY "Production team can insert production orders"
    ON public.production_orders FOR INSERT
    WITH CHECK (
        public.has_production_role()
        OR
        public.has_admin_role()
    );

-- ============================================================================
-- 3. FIX QUALITY_CHECKS RLS POLICIES
-- ============================================================================

-- Drop ALL existing policies on quality_checks to start fresh
-- This ensures no conflicts with existing policies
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

-- Ensure RLS is enabled
ALTER TABLE public.quality_checks ENABLE ROW LEVEL SECURITY;

-- Policy: Production team and QC can INSERT quality checks
-- Production team needs this when marking production as done
CREATE POLICY "Production team and QC can insert quality checks"
    ON public.quality_checks FOR INSERT
    WITH CHECK (
        -- Production team can insert quality checks (when marking production done)
        public.has_production_role()
        OR
        -- Quality controllers can insert quality checks
        public.has_quality_controller_role()
        OR
        -- Admins can insert quality checks
        public.has_admin_role()
    );

-- Policy: QC, Production team, and Admins can view all quality checks
CREATE POLICY "QC and production team can view all quality checks"
    ON public.quality_checks FOR SELECT
    USING (
        public.has_quality_controller_role()
        OR
        public.has_production_role()
        OR
        public.has_admin_role()
    );

-- Policy: QC and Admins can update all quality checks
CREATE POLICY "QC and admins can update all quality checks"
    ON public.quality_checks FOR UPDATE
    USING (
        public.has_quality_controller_role()
        OR
        public.has_admin_role()
    )
    WITH CHECK (
        public.has_quality_controller_role()
        OR
        public.has_admin_role()
    );


-- ============================================================================
-- 4. FIX ORDERS TABLE RLS POLICIES FOR PRODUCTION TEAM
-- ============================================================================
-- Production team needs to:
-- 1. View orders with status 'waiting_for_production' (even before production_orders are created)
-- 2. Update orders.status when marking production as done
-- NOTE: We only drop production-specific policies, keeping customer/admin/QC/driver policies intact

-- Drop existing production team policies if they exist
DROP POLICY IF EXISTS "Orders: production team can update" ON public.orders;
DROP POLICY IF EXISTS "Orders: production team can view" ON public.orders;
DROP POLICY IF EXISTS "Orders: production team can view production orders" ON public.orders;
DROP POLICY IF EXISTS "Orders: production team can update production orders" ON public.orders;
DROP POLICY IF EXISTS "Production team can view production orders" ON public.orders;

-- Policy: Production team can view orders that need production work
-- This allows them to see:
-- 1. Orders with status 'waiting_for_production' (when admin first approves)
-- 2. Orders that already have production_orders created
-- 3. Orders with status 'in_production' or 'waiting_for_qc'
CREATE POLICY "Orders: production team can view production orders"
    ON public.orders FOR SELECT
    USING (
        (
            public.has_production_role()
            AND (
                -- Allow viewing orders waiting for production (even without production_orders yet)
                status = 'waiting_for_production'
                OR
                -- Allow viewing orders that have production_orders
                EXISTS (
                    SELECT 1 FROM public.production_orders
                    WHERE production_orders.order_id = orders.id
                )
                OR
                -- Allow viewing orders in production workflow
                status IN ('in_production', 'waiting_for_qc')
            )
        )
        OR
        public.has_admin_role()
    );

-- Policy: Production team can update orders in production workflow
-- This allows them to update status when marking production as done
-- The WITH CHECK allows status transitions in the production workflow
CREATE POLICY "Orders: production team can update production orders"
    ON public.orders FOR UPDATE
    USING (
        (
            public.has_production_role()
            AND (
                -- Allow updating orders waiting for production
                status = 'waiting_for_production'
                OR
                -- Allow updating orders that have production_orders
                EXISTS (
                    SELECT 1 FROM public.production_orders
                    WHERE production_orders.order_id = orders.id
                )
                OR
                -- Allow updating orders in production workflow
                status IN ('in_production', 'waiting_for_qc')
            )
        )
        OR
        public.has_admin_role()
    )
    WITH CHECK (
        (
            public.has_production_role()
            AND (
                -- Allow updating to these production workflow statuses
                status IN (
                    'waiting_for_production',
                    'in_production',
                    'waiting_for_qc',
                    'ready_for_delivery'
                )
            )
        )
        OR
        public.has_admin_role()
    );

-- ============================================================================
-- 5. AUTO-CREATE PRODUCTION_ORDERS WHEN ORDER STATUS CHANGES TO 'waiting_for_production'
-- ============================================================================
-- This trigger automatically creates production_orders for all order_items
-- when an admin approves an order and sets status to 'waiting_for_production'

CREATE OR REPLACE FUNCTION public.create_production_orders_on_waiting_for_production()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- Only trigger when status changes TO 'waiting_for_production'
    -- This happens when admin approves an order that needs production
    IF NEW.status = 'waiting_for_production' 
       AND (OLD.status IS NULL OR OLD.status != 'waiting_for_production')
    THEN
        -- Check if production_orders already exist for this order
        -- (to avoid duplicates if trigger fires multiple times)
        IF NOT EXISTS (
            SELECT 1 FROM public.production_orders
            WHERE order_id = NEW.id
        ) THEN
            -- Create production_orders for all order_items in this order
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
            
            -- Update production_status to indicate production is pending
            UPDATE public.orders
            SET production_status = 'pending'
            WHERE id = NEW.id
            AND production_status = 'not_required';
        END IF;
    END IF;
    
    RETURN NEW;
END;
$$;

-- Grant execute permission
GRANT EXECUTE ON FUNCTION public.create_production_orders_on_waiting_for_production() TO authenticated;

-- Create trigger (drop if exists first)
DROP TRIGGER IF EXISTS create_production_orders_on_waiting_for_production_trigger ON public.orders;

CREATE TRIGGER create_production_orders_on_waiting_for_production_trigger
    AFTER UPDATE OF status ON public.orders
    FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status)
    EXECUTE FUNCTION public.create_production_orders_on_waiting_for_production();

-- ============================================================================
-- 6. FIX ORDER_ITEMS RLS POLICIES FOR PRODUCTION TEAM
-- ============================================================================
-- Production team needs to view order_items for orders they're working on

-- Drop existing production team policies on order_items if they exist
DROP POLICY IF EXISTS "Production team can view production order items" ON public.order_items;

-- Policy: Production team can view order_items for orders in production workflow
CREATE POLICY "Production team can view production order items"
    ON public.order_items FOR SELECT
    USING (
        (
            public.has_production_role()
            AND EXISTS (
                SELECT 1 FROM public.orders
                WHERE orders.id = order_items.order_id
                AND (
                    -- Allow viewing items for orders waiting for production
                    orders.status = 'waiting_for_production'
                    OR
                    -- Allow viewing items for orders with production_orders
                    EXISTS (
                        SELECT 1 FROM public.production_orders
                        WHERE production_orders.order_id = orders.id
                        AND production_orders.order_item_id = order_items.id
                    )
                    OR
                    -- Allow viewing items for orders in production workflow
                    orders.status IN ('in_production', 'waiting_for_qc')
                )
            )
        )
        OR
        public.has_admin_role()
    );

-- ============================================================================
-- 7. FIX QUALITY CHECK APPROVAL WORKFLOW - PREVENT LOOPING
-- ============================================================================
-- When quality controller approves an item:
-- 1. Update production_orders status to 'completed' for that item
-- 2. Update order status to 'ready_for_delivery' when ALL items are approved
-- 3. Ensure approved items don't show in pending quality check queue
-- 4. Approved items should show in "ready for packaging" view
--
-- NOTE: This trigger may conflict with shipping_delivery_workflow.sql trigger
-- (trg_set_shipping_ready_after_quality). If both exist, this one should take
-- precedence for the production workflow. The shipping trigger updates to
-- 'processing', but we need 'ready_for_delivery' for the production workflow.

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

-- Grant execute permission
GRANT EXECUTE ON FUNCTION public.handle_quality_check_approval() TO authenticated;

-- Create trigger (drop if exists first to avoid conflicts)
DROP TRIGGER IF EXISTS handle_quality_check_approval_trigger ON public.quality_checks;

CREATE TRIGGER handle_quality_check_approval_trigger
    AFTER UPDATE OF status ON public.quality_checks
    FOR EACH ROW
    WHEN (NEW.status = 'approved' AND NEW.status IS DISTINCT FROM OLD.status)
    EXECUTE FUNCTION public.handle_quality_check_approval();

-- ============================================================================
-- 8. ADD RLS POLICIES FOR QUALITY CONTROLLER TO VIEW ORDERS AND ITEMS
-- ============================================================================
-- Quality controller needs to:
-- 1. View orders with status 'waiting_for_qc' OR orders that have quality_checks
-- 2. View order_items that have quality_checks records (pending, in_progress, approved, failed)
-- 3. View orders with approved items for packaging
-- 4. See order details (order_id, order_number, etc.) in quality check interface

-- Policy: Quality controller can view orders waiting for QC or with quality checks
DROP POLICY IF EXISTS "Orders: QC can view ready for delivery orders" ON public.orders;
DROP POLICY IF EXISTS "Orders: QC team can view" ON public.orders;
DROP POLICY IF EXISTS "Quality controllers can view QC orders" ON public.orders;

CREATE POLICY "Orders: QC can view QC orders"
    ON public.orders FOR SELECT
    USING (
        (
            public.has_quality_controller_role()
            AND (
                -- Can view orders waiting for quality check
                status = 'waiting_for_qc'
                OR
                -- Can view orders with production_status = 'quality_check'
                production_status = 'quality_check'
                OR
                -- Can view orders that have quality_checks records (any status)
                EXISTS (
                    SELECT 1 FROM public.quality_checks
                    WHERE quality_checks.order_id = orders.id
                )
                OR
                -- Can view orders with approved items (ready for packaging)
                EXISTS (
                    SELECT 1 FROM public.quality_checks
                    WHERE quality_checks.order_id = orders.id
                    AND quality_checks.status = 'approved'
                )
                OR
                -- Can view orders ready for delivery (all items approved)
                status = 'ready_for_delivery'
            )
        )
        OR
        public.has_admin_role()
    );

-- Policy: Quality controller can view order_items for orders with quality checks
DROP POLICY IF EXISTS "Order items: QC can view approved items" ON public.order_items;
DROP POLICY IF EXISTS "Quality controllers can view QC order items" ON public.order_items;

CREATE POLICY "Order items: QC can view QC items"
    ON public.order_items FOR SELECT
    USING (
        (
            public.has_quality_controller_role()
            AND EXISTS (
                SELECT 1 FROM public.orders
                WHERE orders.id = order_items.order_id
                AND (
                    -- Can view items for orders waiting for QC
                    orders.status = 'waiting_for_qc'
                    OR
                    -- Can view items for orders with production_status = 'quality_check'
                    orders.production_status = 'quality_check'
                    OR
                    -- Can view items that have quality_checks records (any status)
                    EXISTS (
                        SELECT 1 FROM public.quality_checks
                        WHERE quality_checks.order_item_id = order_items.id
                        AND quality_checks.order_id = orders.id
                    )
                    OR
                    -- Can view items for orders ready for delivery
                    orders.status = 'ready_for_delivery'
                )
            )
        )
        OR
        public.has_admin_role()
    );

-- ============================================================================
-- 9. APPLICATION QUERY GUIDELINES FOR QUALITY CONTROLLER
-- ============================================================================
-- The existing policy "QC and production team can view all quality checks"
-- allows viewing all quality_checks, which is correct.
--
-- RECOMMENDED QUERIES FOR APPLICATION:
--
-- 1. For "Items for Quality Check" page (pending queue):
--    SELECT quality_checks.*, order_items.*, orders.*
--    FROM quality_checks
--    INNER JOIN order_items ON quality_checks.order_item_id = order_items.id
--    INNER JOIN orders ON quality_checks.order_id = orders.id
--    WHERE quality_checks.status IN ('pending', 'in_progress', 'failed')
--      AND orders.status = 'waiting_for_qc'
--    ORDER BY quality_checks.created_at ASC;
--
-- 2. For "Ready for Packaging" page (approved items):
--    SELECT quality_checks.*, order_items.*, orders.*
--    FROM quality_checks
--    INNER JOIN order_items ON quality_checks.order_item_id = order_items.id
--    INNER JOIN orders ON quality_checks.order_id = orders.id
--    WHERE quality_checks.status = 'approved'
--    ORDER BY quality_checks.updated_at DESC;
--
-- 3. For filtering by status in the dropdown:
--    - "Pending": WHERE quality_checks.status = 'pending'
--    - "In Progress": WHERE quality_checks.status = 'in_progress'
--    - "Approved": WHERE quality_checks.status = 'approved'
--    - "Failed": WHERE quality_checks.status = 'failed'
--
-- IMPORTANT: Always join with orders and order_items to get:
--    - orders.id (order ID)
--    - orders.order_number (order number for display)
--    - orders.status (order status)
--    - orders.created_at (order date)
--    - order_items.furniture_name (item name)
--    - order_items.quantity (item quantity)
--    - order_items.furniture_price (item price)

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

