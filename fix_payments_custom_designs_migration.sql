-- ============================================================================
-- Fix Payments Table for Custom Designs
-- This migration makes order_id nullable and adds custom_design_id support
-- ============================================================================

-- Step 1: Make order_id nullable in payments table
DO $$ 
BEGIN
    -- Drop the NOT NULL constraint on order_id
    ALTER TABLE public.payments 
    ALTER COLUMN order_id DROP NOT NULL;
    
    -- Add custom_design_id column if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'payments' AND column_name = 'custom_design_id'
    ) THEN
        ALTER TABLE public.payments 
        ADD COLUMN custom_design_id UUID REFERENCES public.custom_designs(id) ON DELETE CASCADE;
    END IF;
    
    -- Add check constraint to ensure either order_id or custom_design_id is provided
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint 
        WHERE conname = 'payments_order_or_design_check'
    ) THEN
        ALTER TABLE public.payments 
        ADD CONSTRAINT payments_order_or_design_check 
        CHECK (
            (order_id IS NOT NULL AND custom_design_id IS NULL) OR
            (order_id IS NULL AND custom_design_id IS NOT NULL)
        );
    END IF;
END $$;

-- Step 2: Update payment_installments table to support custom designs
DO $$ 
BEGIN
    -- Make order_id nullable in payment_installments
    ALTER TABLE public.payment_installments 
    ALTER COLUMN order_id DROP NOT NULL;
    
    -- Add custom_design_id column if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'payment_installments' AND column_name = 'custom_design_id'
    ) THEN
        ALTER TABLE public.payment_installments 
        ADD COLUMN custom_design_id UUID REFERENCES public.custom_designs(id) ON DELETE CASCADE;
    END IF;
    
    -- Add check constraint to ensure either order_id or custom_design_id is provided
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint 
        WHERE conname = 'payment_installments_order_or_design_check'
    ) THEN
        ALTER TABLE public.payment_installments 
        ADD CONSTRAINT payment_installments_order_or_design_check 
        CHECK (
            (order_id IS NOT NULL AND custom_design_id IS NULL) OR
            (order_id IS NULL AND custom_design_id IS NOT NULL)
        );
    END IF;
END $$;

-- Step 3: Update RLS policies for payment_installments to support custom designs
DROP POLICY IF EXISTS "Customers can view own payment installments" ON public.payment_installments;
DROP POLICY IF EXISTS "Customers can insert own payment installments" ON public.payment_installments;
DROP POLICY IF EXISTS "Customers can update own payment installments" ON public.payment_installments;

-- SELECT policy: Customers can view their own payment installments
CREATE POLICY "Customers can view own payment installments"
    ON public.payment_installments FOR SELECT
    USING (
        -- For order-based installments
        (
            order_id IS NOT NULL AND
            EXISTS (
                SELECT 1 FROM public.orders
                INNER JOIN public.users ON orders.customer_id = users.id
                WHERE orders.id = payment_installments.order_id
                AND users.id = auth.uid()
                AND users.role = 'customer'
                AND users.is_active = true
            )
        ) OR
        -- For custom design-based installments
        (
            custom_design_id IS NOT NULL AND
            EXISTS (
                SELECT 1 FROM public.custom_designs
                INNER JOIN public.users ON custom_designs.customer_id = users.id
                WHERE custom_designs.id = payment_installments.custom_design_id
                AND users.id = auth.uid()
                AND users.role = 'customer'
                AND users.is_active = true
            )
        ) OR
        -- Through payment relationship
        EXISTS (
            SELECT 1 FROM public.payments
            INNER JOIN public.users ON payments.customer_id = users.id
            WHERE payments.id = payment_installments.payment_id
            AND users.id = auth.uid()
            AND users.role = 'customer'
            AND users.is_active = true
        )
    );

-- INSERT policy: Customers can insert installments for their own payments
CREATE POLICY "Customers can insert own payment installments"
    ON public.payment_installments FOR INSERT
    WITH CHECK (
        -- Must be linked to a payment owned by the customer
        EXISTS (
            SELECT 1 FROM public.payments
            INNER JOIN public.users ON payments.customer_id = users.id
            WHERE payments.id = payment_installments.payment_id
            AND users.id = auth.uid()
            AND users.role = 'customer'
            AND users.is_active = true
        ) AND
        (
            -- For order-based installments, verify order ownership
            (
                payment_installments.order_id IS NOT NULL AND
                EXISTS (
                    SELECT 1 FROM public.orders
                    INNER JOIN public.users ON orders.customer_id = users.id
                    WHERE orders.id = payment_installments.order_id
                    AND users.id = auth.uid()
                    AND users.role = 'customer'
                    AND users.is_active = true
                )
            ) OR
            -- For custom design-based installments, verify design ownership
            (
                payment_installments.custom_design_id IS NOT NULL AND
                EXISTS (
                    SELECT 1 FROM public.custom_designs
                    INNER JOIN public.users ON custom_designs.customer_id = users.id
                    WHERE custom_designs.id = payment_installments.custom_design_id
                    AND users.id = auth.uid()
                    AND users.role = 'customer'
                    AND users.is_active = true
                )
            )
        )
    );

-- UPDATE policy: Customers can update their own payment installments
CREATE POLICY "Customers can update own payment installments"
    ON public.payment_installments FOR UPDATE
    USING (
        -- Same conditions as SELECT
        (
            order_id IS NOT NULL AND
            EXISTS (
                SELECT 1 FROM public.orders
                INNER JOIN public.users ON orders.customer_id = users.id
                WHERE orders.id = payment_installments.order_id
                AND users.id = auth.uid()
                AND users.role = 'customer'
                AND users.is_active = true
            )
        ) OR
        (
            custom_design_id IS NOT NULL AND
            EXISTS (
                SELECT 1 FROM public.custom_designs
                INNER JOIN public.users ON custom_designs.customer_id = users.id
                WHERE custom_designs.id = payment_installments.custom_design_id
                AND users.id = auth.uid()
                AND users.role = 'customer'
                AND users.is_active = true
            )
        ) OR
        EXISTS (
            SELECT 1 FROM public.payments
            INNER JOIN public.users ON payments.customer_id = users.id
            WHERE payments.id = payment_installments.payment_id
            AND users.id = auth.uid()
            AND users.role = 'customer'
            AND users.is_active = true
        )
    );

-- Step 4: Add admin policies for payment_installments
DROP POLICY IF EXISTS "Admins can view all payment installments" ON public.payment_installments;
DROP POLICY IF EXISTS "Admins can insert payment installments" ON public.payment_installments;
DROP POLICY IF EXISTS "Admins can update payment installments" ON public.payment_installments;

CREATE POLICY "Admins can view all payment installments"
    ON public.payment_installments FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

CREATE POLICY "Admins can insert payment installments"
    ON public.payment_installments FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

CREATE POLICY "Admins can update payment installments"
    ON public.payment_installments FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Step 5: Add indexes for better performance
CREATE INDEX IF NOT EXISTS idx_payments_custom_design ON public.payments(custom_design_id);
CREATE INDEX IF NOT EXISTS idx_payment_installments_custom_design ON public.payment_installments(custom_design_id);

