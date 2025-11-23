-- ============================================================================
-- Add "submitted" status to payments and payment_installments tables
-- This allows tracking when customer submits payment proof (waiting for admin verification)
-- ============================================================================

-- Update payments table to allow "submitted" status
-- First, drop the existing check constraint if it exists (PostgreSQL doesn't support ALTER CHECK)
DO $$ 
BEGIN
    -- Drop existing constraint on payments.payment_status if it exists
    IF EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'payments_payment_status_check' 
        AND table_name = 'payments'
    ) THEN
        ALTER TABLE public.payments DROP CONSTRAINT payments_payment_status_check;
    END IF;
END $$;

-- Add new constraint with "submitted" status
ALTER TABLE public.payments
ADD CONSTRAINT payments_payment_status_check 
CHECK (payment_status IN ('pending', 'submitted', 'paid', 'failed', 'refunded'));

-- Update payment_installments table to allow "submitted" status
DO $$ 
BEGIN
    -- Drop existing constraint on payment_installments.status if it exists
    IF EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'payment_installments_status_check' 
        AND table_name = 'payment_installments'
    ) THEN
        ALTER TABLE public.payment_installments DROP CONSTRAINT payment_installments_status_check;
    END IF;
END $$;

-- Add new constraint with "submitted" status
ALTER TABLE public.payment_installments
ADD CONSTRAINT payment_installments_status_check 
CHECK (status IN ('pending', 'submitted', 'paid', 'overdue', 'cancelled'));

-- Update orders.payment_status to allow "submitted" status
DO $$ 
BEGIN
    -- Drop existing constraint on orders.payment_status if it exists
    IF EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'orders_payment_status_check' 
        AND table_name = 'orders'
    ) THEN
        ALTER TABLE public.orders DROP CONSTRAINT orders_payment_status_check;
    END IF;
END $$;

-- Add new constraint with "submitted" status (if constraint exists, otherwise it's just a comment)
-- Note: The orders table might not have a check constraint, so we'll add one if needed
ALTER TABLE public.orders
ADD CONSTRAINT orders_payment_status_check 
CHECK (payment_status IN ('pending', 'submitted', 'paid', 'failed', 'refunded'));

