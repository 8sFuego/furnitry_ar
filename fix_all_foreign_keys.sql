-- ============================================================================
-- Comprehensive Foreign Key Fix for Role-Based System
-- This script fixes error 42P17 by updating ALL foreign key references
-- Run this AFTER running migrate_to_role_based_system.sql
-- ============================================================================

-- Step 1: Drop ALL existing foreign key constraints that reference old tables
-- This prevents conflicts when recreating them

DO $$
DECLARE
    r RECORD;
BEGIN
    -- Drop all foreign keys that reference customers table
    FOR r IN (
        SELECT constraint_name, table_name
        FROM information_schema.table_constraints
        WHERE constraint_type = 'FOREIGN KEY'
        AND constraint_name LIKE '%customer%'
        AND table_schema = 'public'
    ) LOOP
        EXECUTE format('ALTER TABLE public.%I DROP CONSTRAINT IF EXISTS %I CASCADE', 
                       r.table_name, r.constraint_name);
        RAISE NOTICE 'Dropped constraint % from table %', r.constraint_name, r.table_name;
    END LOOP;

    -- Drop all foreign keys that reference old role tables
    FOR r IN (
        SELECT tc.constraint_name, tc.table_name
        FROM information_schema.table_constraints tc
        JOIN information_schema.key_column_usage kcu
          ON tc.constraint_name = kcu.constraint_name
        JOIN information_schema.constraint_column_usage ccu
          ON ccu.constraint_name = tc.constraint_name
        WHERE tc.constraint_type = 'FOREIGN KEY'
        AND tc.table_schema = 'public'
        AND ccu.table_name IN ('admins', 'quality_controllers', 'production_team', 'delivery_drivers')
    ) LOOP
        EXECUTE format('ALTER TABLE public.%I DROP CONSTRAINT IF EXISTS %I CASCADE', 
                       r.table_name, r.constraint_name);
        RAISE NOTICE 'Dropped constraint % from table %', r.constraint_name, r.table_name;
    END LOOP;
END $$;

-- Step 2: Recreate foreign keys pointing to users table
-- Only create if the table and column exist

-- Cart table
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'cart')
       AND EXISTS (SELECT 1 FROM information_schema.columns 
                   WHERE table_name = 'cart' AND column_name = 'customer_id') THEN
        ALTER TABLE public.cart
        ADD CONSTRAINT cart_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
        RAISE NOTICE 'Created FK: cart.customer_id -> users.id';
    END IF;
END $$;

-- Orders table
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'orders')
       AND EXISTS (SELECT 1 FROM information_schema.columns 
                   WHERE table_name = 'orders' AND column_name = 'customer_id') THEN
        ALTER TABLE public.orders
        ADD CONSTRAINT orders_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
        RAISE NOTICE 'Created FK: orders.customer_id -> users.id';
    END IF;
END $$;

-- Payments table
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'payments')
       AND EXISTS (SELECT 1 FROM information_schema.columns 
                   WHERE table_name = 'payments' AND column_name = 'customer_id') THEN
        ALTER TABLE public.payments
        ADD CONSTRAINT payments_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
        RAISE NOTICE 'Created FK: payments.customer_id -> users.id';
    END IF;
END $$;

-- Custom designs table
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'custom_designs')
       AND EXISTS (SELECT 1 FROM information_schema.columns 
                   WHERE table_name = 'custom_designs' AND column_name = 'customer_id') THEN
        ALTER TABLE public.custom_designs
        ADD CONSTRAINT custom_designs_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
        RAISE NOTICE 'Created FK: custom_designs.customer_id -> users.id';
    END IF;
END $$;

-- Stock requests table
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'stock_requests')
       AND EXISTS (SELECT 1 FROM information_schema.columns 
                   WHERE table_name = 'stock_requests' AND column_name = 'customer_id') THEN
        ALTER TABLE public.stock_requests
        ADD CONSTRAINT stock_requests_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
        RAISE NOTICE 'Created FK: stock_requests.customer_id -> users.id';
    END IF;
END $$;

-- Returns table
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'returns')
       AND EXISTS (SELECT 1 FROM information_schema.columns 
                   WHERE table_name = 'returns' AND column_name = 'customer_id') THEN
        ALTER TABLE public.returns
        ADD CONSTRAINT returns_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
        RAISE NOTICE 'Created FK: returns.customer_id -> users.id';
    END IF;
END $$;

-- Reviews table
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'reviews')
       AND EXISTS (SELECT 1 FROM information_schema.columns 
                   WHERE table_name = 'reviews' AND column_name = 'customer_id') THEN
        ALTER TABLE public.reviews
        ADD CONSTRAINT reviews_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
        RAISE NOTICE 'Created FK: reviews.customer_id -> users.id';
    END IF;
END $$;

-- Conversations table
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'conversations')
       AND EXISTS (SELECT 1 FROM information_schema.columns 
                   WHERE table_name = 'conversations' AND column_name = 'customer_id') THEN
        ALTER TABLE public.conversations
        ADD CONSTRAINT conversations_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
        RAISE NOTICE 'Created FK: conversations.customer_id -> users.id';
    END IF;
END $$;

-- User preferences table
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'user_preferences')
       AND EXISTS (SELECT 1 FROM information_schema.columns 
                   WHERE table_name = 'user_preferences' AND column_name = 'customer_id') THEN
        ALTER TABLE public.user_preferences
        ADD CONSTRAINT user_preferences_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES public.users(id) ON DELETE CASCADE;
        RAISE NOTICE 'Created FK: user_preferences.customer_id -> users.id';
    END IF;
END $$;

-- Quality checks table
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'quality_checks')
       AND EXISTS (SELECT 1 FROM information_schema.columns 
                   WHERE table_name = 'quality_checks' AND column_name = 'quality_controller_id') THEN
        ALTER TABLE public.quality_checks
        ADD CONSTRAINT quality_checks_quality_controller_id_fkey
        FOREIGN KEY (quality_controller_id) REFERENCES public.users(id) ON DELETE SET NULL;
        RAISE NOTICE 'Created FK: quality_checks.quality_controller_id -> users.id';
    END IF;
END $$;

-- Production orders table
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'production_orders')
       AND EXISTS (SELECT 1 FROM information_schema.columns 
                   WHERE table_name = 'production_orders' AND column_name = 'assigned_to') THEN
        ALTER TABLE public.production_orders
        ADD CONSTRAINT production_orders_assigned_to_fkey
        FOREIGN KEY (assigned_to) REFERENCES public.users(id) ON DELETE SET NULL;
        RAISE NOTICE 'Created FK: production_orders.assigned_to -> users.id';
    END IF;
END $$;

-- Material requests table
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'material_requests')
       AND EXISTS (SELECT 1 FROM information_schema.columns 
                   WHERE table_name = 'material_requests' AND column_name = 'requested_by') THEN
        ALTER TABLE public.material_requests
        ADD CONSTRAINT material_requests_requested_by_fkey
        FOREIGN KEY (requested_by) REFERENCES public.users(id) ON DELETE CASCADE;
        RAISE NOTICE 'Created FK: material_requests.requested_by -> users.id';
    END IF;
END $$;

-- Delivery assignments table
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'delivery_assignments')
       AND EXISTS (SELECT 1 FROM information_schema.columns 
                   WHERE table_name = 'delivery_assignments' AND column_name = 'driver_id') THEN
        ALTER TABLE public.delivery_assignments
        ADD CONSTRAINT delivery_assignments_driver_id_fkey
        FOREIGN KEY (driver_id) REFERENCES public.users(id) ON DELETE SET NULL;
        RAISE NOTICE 'Created FK: delivery_assignments.driver_id -> users.id';
    END IF;
END $$;

-- Step 3: Verify all foreign keys were created
SELECT 
    tc.table_name, 
    kcu.column_name, 
    ccu.table_name AS foreign_table_name,
    ccu.column_name AS foreign_column_name,
    tc.constraint_name
FROM information_schema.table_constraints AS tc 
JOIN information_schema.key_column_usage AS kcu
  ON tc.constraint_name = kcu.constraint_name
  AND tc.table_schema = kcu.table_schema
JOIN information_schema.constraint_column_usage AS ccu
  ON ccu.constraint_name = tc.constraint_name
  AND ccu.table_schema = tc.table_schema
WHERE tc.constraint_type = 'FOREIGN KEY' 
  AND tc.table_schema = 'public'
  AND ccu.table_name = 'users'
ORDER BY tc.table_name, kcu.column_name;

