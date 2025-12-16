-- ============================================================================
-- Fix: Resolve infinite recursion in orders RLS + Add customer delivery proof access
-- ============================================================================
-- This script fixes two issues:
-- 1. Infinite recursion error when customers try to view orders
-- 2. Customers cannot see delivery proof for their delivered orders
-- ============================================================================

-- ============================================================================
-- PART 1: Fix infinite recursion in orders table policies
-- ============================================================================

-- Create SECURITY DEFINER functions to check user roles without recursion
CREATE OR REPLACE FUNCTION public.is_admin_user(check_user_id UUID DEFAULT auth.uid())
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    user_role TEXT;
BEGIN
    -- Bypass RLS by using SECURITY DEFINER
    SELECT role INTO user_role
    FROM public.users
    WHERE id = check_user_id AND is_active = true;
    
    RETURN user_role IN ('admin', 'super_admin');
END;
$$;

CREATE OR REPLACE FUNCTION public.has_role(
    required_role TEXT,
    user_id UUID DEFAULT auth.uid()
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    user_role TEXT;
BEGIN
    SELECT role INTO user_role
    FROM public.users
    WHERE id = user_id AND is_active = true;
    
    IF required_role = 'admin' THEN
        RETURN user_role IN ('admin', 'super_admin');
    END IF;
    
    RETURN user_role = required_role;
END;
$$;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION public.is_admin_user(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.has_role(TEXT, UUID) TO authenticated;

-- Drop all existing orders policies to start fresh
DO $$
DECLARE policy_record RECORD;
BEGIN
    FOR policy_record IN
        SELECT policyname FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'orders'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS "%s" ON public.orders', policy_record.policyname);
    END LOOP;
END $$;

-- Recreate orders policies using SECURITY DEFINER functions (no recursion!)
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;

-- Customer policies (simple, no recursion)
CREATE POLICY "Orders: customers can view own"
    ON public.orders FOR SELECT
    USING (customer_id = auth.uid());

CREATE POLICY "Orders: customers can insert own"
    ON public.orders FOR INSERT
    WITH CHECK (customer_id = auth.uid());

-- Admin policies (using SECURITY DEFINER function)
CREATE POLICY "Orders: admins have full access"
    ON public.orders FOR ALL
    USING (public.is_admin_user())
    WITH CHECK (public.is_admin_user());

-- Production team policies (using SECURITY DEFINER function)
CREATE POLICY "Orders: production team can view"
    ON public.orders FOR SELECT
    USING (
        public.has_role('production_team')
        AND status IN ('waiting_for_production', 'in_production')
    );

CREATE POLICY "Orders: production team can update"
    ON public.orders FOR UPDATE
    USING (
        public.has_role('production_team')
        AND status IN ('waiting_for_production', 'in_production')
    )
    WITH CHECK (
        public.has_role('production_team')
        AND status IN ('waiting_for_production', 'in_production', 'waiting_for_qc')
    );

-- Quality controller policies (using SECURITY DEFINER function)
CREATE POLICY "Orders: QC team can view"
    ON public.orders FOR SELECT
    USING (
        (
            public.has_role('quality_controller') OR public.is_admin_user()
        )
        AND status IN ('waiting_for_qc', 'ready_for_delivery')
    );

CREATE POLICY "Orders: QC team can update"
    ON public.orders FOR UPDATE
    USING (
        (
            public.has_role('quality_controller') OR public.is_admin_user()
        )
        AND status IN ('waiting_for_qc', 'ready_for_delivery')
    )
    WITH CHECK (
        (
            public.has_role('quality_controller') OR public.is_admin_user()
        )
        AND status IN ('waiting_for_qc', 'ready_for_delivery', 'rejected')
    );

-- Delivery driver policies (using SECURITY DEFINER function)
CREATE POLICY "Orders: delivery drivers can view"
    ON public.orders FOR SELECT
    USING (
        public.has_role('delivery_driver')
        AND status IN ('ready_for_delivery', 'out_for_delivery', 'delivered', 'completed')
    );

CREATE POLICY "Orders: delivery drivers can update"
    ON public.orders FOR UPDATE
    USING (
        public.has_role('delivery_driver')
        AND status IN ('ready_for_delivery', 'out_for_delivery')
    )
    WITH CHECK (
        public.has_role('delivery_driver')
        AND status IN ('out_for_delivery', 'delivered', 'completed')
    );

-- ============================================================================
-- PART 2: Fix customer delivery proof access (no recursion)
-- ============================================================================

-- Create SECURITY DEFINER function to check if order belongs to customer
CREATE OR REPLACE FUNCTION public.order_belongs_to_customer(
    check_order_id UUID,
    check_customer_id UUID DEFAULT auth.uid()
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    order_customer_id UUID;
BEGIN
    -- Bypass RLS by using SECURITY DEFINER
    SELECT customer_id INTO order_customer_id
    FROM public.orders
    WHERE id = check_order_id;
    
    RETURN order_customer_id = check_customer_id;
END;
$$;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION public.order_belongs_to_customer(UUID, UUID) TO authenticated;

-- Drop existing policy if it exists
DROP POLICY IF EXISTS "Customers can view delivery assignments for own orders" ON public.delivery_assignments;

-- Add policy for customers to view delivery assignments for their own orders
-- Uses the SECURITY DEFINER function to avoid infinite recursion
CREATE POLICY "Customers can view delivery assignments for own orders"
    ON public.delivery_assignments
    FOR SELECT
    USING (
        public.order_belongs_to_customer(delivery_assignments.order_id, auth.uid())
    );

-- ============================================================================
-- End
-- ============================================================================








































