-- ============================================================================
-- Fix: Allow customers to view delivery assignments for their own orders
-- This enables customers to see delivery proof when order status is 'delivered'
-- 
-- IMPORTANT: Uses SECURITY DEFINER function to avoid infinite recursion
-- The function bypasses RLS when checking if order belongs to customer
-- ============================================================================

-- Step 1: Create a SECURITY DEFINER function to check if order belongs to customer
-- This function bypasses RLS, preventing infinite recursion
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
    -- This directly queries the orders table without triggering RLS policies
    SELECT customer_id INTO order_customer_id
    FROM public.orders
    WHERE id = check_order_id;
    
    -- Return true if the order's customer_id matches the provided customer_id
    RETURN COALESCE(order_customer_id = check_customer_id, false);
END;
$$;

-- Step 2: Grant execute permissions to authenticated users
GRANT EXECUTE ON FUNCTION public.order_belongs_to_customer(UUID, UUID) TO authenticated;

-- Step 3: Drop existing policy if it exists (to allow re-running this script)
DROP POLICY IF EXISTS "Customers can view delivery assignments for own orders" ON public.delivery_assignments;

-- Step 4: Add policy for customers to view delivery assignments for their own orders
-- Uses the SECURITY DEFINER function to avoid infinite recursion
-- This policy allows customers to see proof_of_delivery for orders they own
CREATE POLICY "Customers can view delivery assignments for own orders"
    ON public.delivery_assignments
    FOR SELECT
    USING (
        public.order_belongs_to_customer(delivery_assignments.order_id, auth.uid())
    );

-- ============================================================================
-- End
-- ============================================================================








































