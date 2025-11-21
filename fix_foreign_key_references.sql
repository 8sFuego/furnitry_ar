-- ============================================================================
-- Fix Foreign Key References - Update all FKs to point to users table
-- This fixes error 42P17 by updating foreign key constraints
-- ============================================================================

-- Step 1: Drop existing foreign key constraints that reference old tables
-- This will allow us to recreate them pointing to the users table

-- Drop FKs from customer_features tables
DO $$
BEGIN
    -- Drop FKs from cart table
    IF EXISTS (SELECT 1 FROM information_schema.table_constraints 
               WHERE constraint_name = 'cart_customer_id_fkey' AND table_name = 'cart') THEN
        ALTER TABLE public.cart DROP CONSTRAINT cart_customer_id_fkey;
    END IF;

    -- Drop FKs from cart_items table
    IF EXISTS (SELECT 1 FROM information_schema.table_constraints 
               WHERE constraint_name = 'cart_items_cart_id_fkey' AND table_name = 'cart_items') THEN
        ALTER TABLE public.cart_items DROP CONSTRAINT cart_items_cart_id_fkey;
    END IF;

    -- Drop FKs from orders table
    IF EXISTS (SELECT 1 FROM information_schema.table_constraints 
               WHERE constraint_name = 'orders_customer_id_fkey' AND table_name = 'orders') THEN
        ALTER TABLE public.orders DROP CONSTRAINT orders_customer_id_fkey;
    END IF;

    -- Drop FKs from payments table
    IF EXISTS (SELECT 1 FROM information_schema.table_constraints 
               WHERE constraint_name = 'payments_customer_id_fkey' AND table_name = 'payments') THEN
        ALTER TABLE public.payments DROP CONSTRAINT payments_customer_id_fkey;
    END IF;

    -- Drop FKs from custom_designs table
    IF EXISTS (SELECT 1 FROM information_schema.table_constraints 
               WHERE constraint_name = 'custom_designs_customer_id_fkey' AND table_name = 'custom_designs') THEN
        ALTER TABLE public.custom_designs DROP CONSTRAINT custom_designs_customer_id_fkey;
    END IF;

    -- Drop FKs from stock_requests table
    IF EXISTS (SELECT 1 FROM information_schema.table_constraints 
               WHERE constraint_name = 'stock_requests_customer_id_fkey' AND table_name = 'stock_requests') THEN
        ALTER TABLE public.stock_requests DROP CONSTRAINT stock_requests_customer_id_fkey;
    END IF;

    -- Drop FKs from returns table
    IF EXISTS (SELECT 1 FROM information_schema.table_constraints 
               WHERE constraint_name = 'returns_customer_id_fkey' AND table_name = 'returns') THEN
        ALTER TABLE public.returns DROP CONSTRAINT returns_customer_id_fkey;
    END IF;

    -- Drop FKs from reviews table
    IF EXISTS (SELECT 1 FROM information_schema.table_constraints 
               WHERE constraint_name = 'reviews_customer_id_fkey' AND table_name = 'reviews') THEN
        ALTER TABLE public.reviews DROP CONSTRAINT reviews_customer_id_fkey;
    END IF;

    -- Drop FKs from conversations table
    IF EXISTS (SELECT 1 FROM information_schema.table_constraints 
               WHERE constraint_name = 'conversations_customer_id_fkey' AND table_name = 'conversations') THEN
        ALTER TABLE public.conversations DROP CONSTRAINT conversations_customer_id_fkey;
    END IF;

    -- Drop FKs from user_preferences table
    IF EXISTS (SELECT 1 FROM information_schema.table_constraints 
               WHERE constraint_name = 'user_preferences_customer_id_fkey' AND table_name = 'user_preferences') THEN
        ALTER TABLE public.user_preferences DROP CONSTRAINT user_preferences_customer_id_fkey;
    END IF;
END $$;

-- Step 2: Drop FKs from admin_and_roles tables
DO $$
BEGIN
    -- Drop FKs from quality_checks table
    IF EXISTS (SELECT 1 FROM information_schema.table_constraints 
               WHERE constraint_name = 'quality_checks_quality_controller_id_fkey' AND table_name = 'quality_checks') THEN
        ALTER TABLE public.quality_checks DROP CONSTRAINT quality_checks_quality_controller_id_fkey;
    END IF;

    -- Drop FKs from production_orders table
    IF EXISTS (SELECT 1 FROM information_schema.table_constraints 
               WHERE constraint_name = 'production_orders_assigned_to_fkey' AND table_name = 'production_orders') THEN
        ALTER TABLE public.production_orders DROP CONSTRAINT production_orders_assigned_to_fkey;
    END IF;

    -- Drop FKs from material_requests table
    IF EXISTS (SELECT 1 FROM information_schema.table_constraints 
               WHERE constraint_name = 'material_requests_requested_by_fkey' AND table_name = 'material_requests') THEN
        ALTER TABLE public.material_requests DROP CONSTRAINT material_requests_requested_by_fkey;
    END IF;

    -- Drop FKs from delivery_assignments table
    IF EXISTS (SELECT 1 FROM information_schema.table_constraints 
               WHERE constraint_name = 'delivery_assignments_driver_id_fkey' AND table_name = 'delivery_assignments') THEN
        ALTER TABLE public.delivery_assignments DROP CONSTRAINT delivery_assignments_driver_id_fkey;
    END IF;
END $$;

-- Step 3: Recreate foreign keys pointing to users table
-- Note: These will only work if the users table exists and has the correct structure

-- Recreate FKs for customer-related tables
DO $$
BEGIN
    -- Cart table
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'cart') THEN
        ALTER TABLE public.cart
        ADD CONSTRAINT cart_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
    END IF;

    -- Orders table
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'orders') THEN
        ALTER TABLE public.orders
        ADD CONSTRAINT orders_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
    END IF;

    -- Payments table
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'payments') THEN
        ALTER TABLE public.payments
        ADD CONSTRAINT payments_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
    END IF;

    -- Custom designs table
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'custom_designs') THEN
        ALTER TABLE public.custom_designs
        ADD CONSTRAINT custom_designs_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
    END IF;

    -- Stock requests table
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'stock_requests') THEN
        ALTER TABLE public.stock_requests
        ADD CONSTRAINT stock_requests_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
    END IF;

    -- Returns table
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'returns') THEN
        ALTER TABLE public.returns
        ADD CONSTRAINT returns_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
    END IF;

    -- Reviews table
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'reviews') THEN
        ALTER TABLE public.reviews
        ADD CONSTRAINT reviews_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
    END IF;

    -- Conversations table
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'conversations') THEN
        ALTER TABLE public.conversations
        ADD CONSTRAINT conversations_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
    END IF;

    -- User preferences table
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'user_preferences') THEN
        ALTER TABLE public.user_preferences
        ADD CONSTRAINT user_preferences_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
    END IF;
END $$;

-- Recreate FKs for role-specific tables
DO $$
BEGIN
    -- Quality checks table
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'quality_checks') THEN
        ALTER TABLE public.quality_checks
        ADD CONSTRAINT quality_checks_quality_controller_id_fkey
        FOREIGN KEY (quality_controller_id) REFERENCES public.users(id) ON DELETE SET NULL;
    END IF;

    -- Production orders table
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'production_orders') THEN
        ALTER TABLE public.production_orders
        ADD CONSTRAINT production_orders_assigned_to_fkey
        FOREIGN KEY (assigned_to) REFERENCES public.users(id) ON DELETE SET NULL;
    END IF;

    -- Material requests table
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'material_requests') THEN
        ALTER TABLE public.material_requests
        ADD CONSTRAINT material_requests_requested_by_fkey
        FOREIGN KEY (requested_by) REFERENCES public.users(id) ON DELETE CASCADE;
    END IF;

    -- Delivery assignments table
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'delivery_assignments') THEN
        ALTER TABLE public.delivery_assignments
        ADD CONSTRAINT delivery_assignments_driver_id_fkey
        FOREIGN KEY (driver_id) REFERENCES public.users(id) ON DELETE SET NULL;
    END IF;
END $$;

-- Step 4: Verify foreign keys were created correctly
SELECT 
    tc.table_name, 
    kcu.column_name, 
    ccu.table_name AS foreign_table_name,
    ccu.column_name AS foreign_column_name,
    tc.constraint_name
FROM information_schema.table_constraints AS tc 
JOIN information_schema.key_column_usage AS kcu
  ON tc.constraint_name = kcu.constraint_name
JOIN information_schema.constraint_column_usage AS ccu
  ON ccu.constraint_name = tc.constraint_name
WHERE tc.constraint_type = 'FOREIGN KEY' 
  AND ccu.table_name = 'users'
ORDER BY tc.table_name, kcu.column_name;

