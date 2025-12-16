-- ============================================================================
-- Fix Customer Order Complete RLS - Allow Customers to Mark Orders as Complete
-- This migration adds an UPDATE policy to allow customers to update their own
-- orders from 'delivered' to 'completed' status
-- Uses unified users table with role column
-- ============================================================================

-- Drop existing policy if it exists
DROP POLICY IF EXISTS "Customers can mark delivered orders as complete" ON public.orders;

-- Allow customers to update their own orders from 'delivered' to 'completed'
-- This allows customers to confirm delivery completion
CREATE POLICY "Customers can mark delivered orders as complete"
    ON public.orders FOR UPDATE
    USING (q
        -- Order must belong to the customer
        customer_id = auth.uid()
        -- Customer must have 'customer' role
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'customer'
            AND is_active = true
        )
        -- Order must currently be in 'delivered' status
        AND status = 'delivered'
    )
    WITH CHECK (
        -- Order must still belong to the customer
        customer_id = auth.uid()
        -- Customer must have 'customer' role
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'customer'
            AND is_active = true
        )
        -- Can only update status to 'completed' (from 'delivered')
        AND status = 'completed'
    );

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================










































