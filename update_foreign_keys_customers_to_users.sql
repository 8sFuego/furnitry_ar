-- ============================================================================
-- Migration: Update Foreign Keys from customers to users table
-- This updates all foreign key references from the old customers table
-- to the new unified users table
-- ============================================================================

-- ============================================================================
-- 1. UPDATE ORDERS TABLE
-- ============================================================================

-- Drop the old foreign key constraint
ALTER TABLE public.orders 
DROP CONSTRAINT IF EXISTS orders_customer_id_fkey;

-- Add new foreign key to users table
ALTER TABLE public.orders
ADD CONSTRAINT orders_customer_id_fkey
FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;

-- ============================================================================
-- 2. UPDATE PAYMENTS TABLE
-- ============================================================================

-- Drop the old foreign key constraint
ALTER TABLE public.payments 
DROP CONSTRAINT IF EXISTS payments_customer_id_fkey;

-- Add new foreign key to users table
ALTER TABLE public.payments
ADD CONSTRAINT payments_customer_id_fkey
FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;

-- ============================================================================
-- 3. UPDATE CART TABLE
-- ============================================================================

-- Drop the old foreign key constraint
ALTER TABLE public.cart 
DROP CONSTRAINT IF EXISTS cart_customer_id_fkey;

-- Add new foreign key to users table
ALTER TABLE public.cart
ADD CONSTRAINT cart_customer_id_fkey
FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;

-- ============================================================================
-- 4. UPDATE CONVERSATIONS TABLE
-- ============================================================================

-- Drop the old foreign key constraint
ALTER TABLE public.conversations 
DROP CONSTRAINT IF EXISTS conversations_customer_id_fkey;

-- Add new foreign key to users table
ALTER TABLE public.conversations
ADD CONSTRAINT conversations_customer_id_fkey
FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;

-- ============================================================================
-- 5. UPDATE RETURNS TABLE
-- ============================================================================

-- Drop the old foreign key constraint
ALTER TABLE public.returns 
DROP CONSTRAINT IF EXISTS returns_customer_id_fkey;

-- Add new foreign key to users table
ALTER TABLE public.returns
ADD CONSTRAINT returns_customer_id_fkey
FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;

-- ============================================================================
-- 6. UPDATE REVIEWS TABLE
-- ============================================================================

-- Drop the old foreign key constraint
ALTER TABLE public.reviews 
DROP CONSTRAINT IF EXISTS reviews_customer_id_fkey;

-- Add new foreign key to users table
ALTER TABLE public.reviews
ADD CONSTRAINT reviews_customer_id_fkey
FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;

-- ============================================================================
-- 7. UPDATE CUSTOM DESIGNS TABLE (if it exists with customer_id)
-- ============================================================================

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'custom_designs' AND column_name = 'customer_id'
    ) THEN
        ALTER TABLE public.custom_designs 
        DROP CONSTRAINT IF EXISTS custom_designs_customer_id_fkey;
        
        ALTER TABLE public.custom_designs
        ADD CONSTRAINT custom_designs_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
    END IF;
END $$;

-- ============================================================================
-- 8. UPDATE STOCK REQUESTS TABLE (if it exists with customer_id)
-- ============================================================================

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'stock_requests' AND column_name = 'customer_id'
    ) THEN
        ALTER TABLE public.stock_requests 
        DROP CONSTRAINT IF EXISTS stock_requests_customer_id_fkey;
        
        ALTER TABLE public.stock_requests
        ADD CONSTRAINT stock_requests_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
    END IF;
END $$;

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

