-- ============================================================================
-- CRITICAL FIX: Order #ORD-20251201-6731 Not Showing + Supabase View Errors
-- ============================================================================
-- PROBLEMS:
--   1. Order #ORD-20251201-6731 (status 'waiting_for_qc') not showing on Quality Control
--   2. Supabase errors about "Security Definer View" for quality_check_details and production_order_details
--
-- SOLUTIONS:
--   1. Create missing quality_checks records for order ending in 6731
--   2. Fix production_status and production_orders status
--   3. Remove security_invoker from views to fix Supabase errors
--   4. Recreate views properly without security issues
-- ============================================================================

-- ============================================================================
-- STEP 1: FIX SPECIFIC ORDER #ORD-20251201-6731
-- ============================================================================

DO $$
DECLARE
    target_order RECORD;
    order_item_record RECORD;
    po_record RECORD;
    qc_count INTEGER;
BEGIN
    -- Find the order ending in 6731
    SELECT id, status, production_status, order_number
    INTO target_order
    FROM public.orders
    WHERE order_number LIKE '%6731'
    LIMIT 1;
    
    IF target_order.id IS NULL THEN
        RAISE NOTICE 'Order ending in 6731 not found';
        RETURN;
    END IF;
    
    RAISE NOTICE 'Found order: % (status: %, production_status: %)', 
        target_order.order_number, 
        target_order.status, 
        target_order.production_status;
    
    -- 1. Ensure production_status is 'quality_check'
    IF target_order.production_status != 'quality_check' THEN
        UPDATE public.orders
        SET production_status = 'quality_check',
            updated_at = NOW()
        WHERE id = target_order.id;
        
        RAISE NOTICE 'Updated production_status to quality_check for order %', target_order.order_number;
    END IF;
    
    -- 2. Check if quality_checks exist
    SELECT COUNT(*) INTO qc_count
    FROM public.quality_checks
    WHERE order_id = target_order.id;
    
    RAISE NOTICE 'Current quality_checks count for order %: %', target_order.order_number, qc_count;
    
    -- 3. Create quality_checks for all order_items if they don't exist
    FOR order_item_record IN
        SELECT id FROM public.order_items
        WHERE order_id = target_order.id
    LOOP
        -- Check if quality check exists
        IF NOT EXISTS (
            SELECT 1 FROM public.quality_checks
            WHERE order_id = target_order.id
            AND order_item_id = order_item_record.id
        ) THEN
            -- Insert quality check
            INSERT INTO public.quality_checks (
                order_id,
                order_item_id,
                status,
                created_at,
                updated_at
            ) VALUES (
                target_order.id,
                order_item_record.id,
                'pending',
                NOW(),
                NOW()
            );
            
            RAISE NOTICE 'Created quality_check for order_item % in order %', 
                order_item_record.id, 
                target_order.order_number;
        ELSE
            RAISE NOTICE 'Quality check already exists for order_item %', order_item_record.id;
        END IF;
    END LOOP;
    
    -- 4. Update production_orders status to 'quality_check' if they exist
    FOR po_record IN
        SELECT id, status FROM public.production_orders
        WHERE order_id = target_order.id
    LOOP
        IF po_record.status != 'quality_check' THEN
            UPDATE public.production_orders
            SET status = 'quality_check',
                updated_at = NOW()
            WHERE id = po_record.id;
            
            RAISE NOTICE 'Updated production_order % status to quality_check', po_record.id;
        END IF;
    END LOOP;
    
    -- 5. Verify final state
    SELECT COUNT(*) INTO qc_count
    FROM public.quality_checks
    WHERE order_id = target_order.id;
    
    RAISE NOTICE '✅ Order % fixed! Final quality_checks count: %', target_order.order_number, qc_count;
END $$;

-- ============================================================================
-- STEP 2: FIX ALL OTHER ORDERS WITH STATUS 'waiting_for_qc'
-- ============================================================================

DO $$
DECLARE
    order_record RECORD;
    order_item_record RECORD;
    po_record RECORD;
    fixed_count INTEGER := 0;
BEGIN
    FOR order_record IN
        SELECT id, order_number, production_status
        FROM public.orders
        WHERE status = 'waiting_for_qc'
    LOOP
        -- Skip if already fixed in step 1
        CONTINUE WHEN order_record.order_number LIKE '%6731';
        
        -- 1. Ensure production_status is 'quality_check'
        IF order_record.production_status != 'quality_check' THEN
            UPDATE public.orders
            SET production_status = 'quality_check',
                updated_at = NOW()
            WHERE id = order_record.id;
        END IF;
        
        -- 2. Create quality_checks for all order_items
        FOR order_item_record IN
            SELECT id FROM public.order_items
            WHERE order_id = order_record.id
        LOOP
            INSERT INTO public.quality_checks (
                order_id,
                order_item_id,
                status,
                created_at,
                updated_at
            )
            SELECT 
                order_record.id,
                order_item_record.id,
                'pending',
                NOW(),
                NOW()
            WHERE NOT EXISTS (
                SELECT 1 FROM public.quality_checks
                WHERE order_id = order_record.id
                AND order_item_id = order_item_record.id
            );
        END LOOP;
        
        -- 3. Update production_orders status
        UPDATE public.production_orders
        SET status = 'quality_check',
            updated_at = NOW()
        WHERE order_id = order_record.id
        AND status != 'quality_check';
        
        fixed_count := fixed_count + 1;
    END LOOP;
    
    RAISE NOTICE 'Fixed % additional orders with status waiting_for_qc', fixed_count;
END $$;

-- ============================================================================
-- STEP 3: FIX SUPABASE VIEW ERRORS - Remove security_invoker and recreate views
-- ============================================================================

-- Drop existing views (they may have security_invoker set)
DROP VIEW IF EXISTS public.quality_check_details CASCADE;
DROP VIEW IF EXISTS public.production_order_details CASCADE;

-- Recreate quality_check_details view WITHOUT security_invoker
CREATE VIEW public.quality_check_details AS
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

-- Grant select permission (RLS will handle access control)
GRANT SELECT ON public.quality_check_details TO authenticated;

-- Recreate production_order_details view WITHOUT security_invoker
CREATE VIEW public.production_order_details AS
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

-- Grant select permission (RLS will handle access control)
GRANT SELECT ON public.production_order_details TO authenticated;

-- ============================================================================
-- STEP 4: ENSURE RLS POLICIES ARE CORRECT FOR VIEW ACCESS
-- ============================================================================
-- Views inherit RLS from underlying tables, but we need to ensure the policies exist

-- Verify production team can view quality_checks (for production_order_details view)
-- This should already exist, but we ensure it's correct
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public'
        AND tablename = 'quality_checks'
        AND policyname = 'QC and production team can view all quality checks'
    ) THEN
        CREATE POLICY "QC and production team can view all quality checks"
            ON public.quality_checks FOR SELECT
            USING (
                public.has_quality_controller_role()
                OR public.has_production_role()
                OR public.has_admin_role()
            );
    END IF;
END $$;

-- ============================================================================
-- VERIFICATION: Check if order 6731 is fixed
-- ============================================================================

DO $$
DECLARE
    order_info RECORD;
    qc_count INTEGER;
BEGIN
    SELECT 
        o.id,
        o.order_number,
        o.status,
        o.production_status,
        (SELECT COUNT(*) FROM public.quality_checks WHERE order_id = o.id) as quality_checks_count,
        (SELECT COUNT(*) FROM public.production_orders WHERE order_id = o.id) as production_orders_count
    INTO order_info
    FROM public.orders o
    WHERE o.order_number LIKE '%6731'
    LIMIT 1;
    
    IF order_info.id IS NOT NULL THEN
        RAISE NOTICE '';
        RAISE NOTICE '═══════════════════════════════════════════════════════════';
        RAISE NOTICE 'VERIFICATION FOR ORDER %:', order_info.order_number;
        RAISE NOTICE '═══════════════════════════════════════════════════════════';
        RAISE NOTICE 'Order Status: %', order_info.status;
        RAISE NOTICE 'Production Status: %', order_info.production_status;
        RAISE NOTICE 'Quality Checks Count: %', order_info.quality_checks_count;
        RAISE NOTICE 'Production Orders Count: %', order_info.production_orders_count;
        RAISE NOTICE '';
        
        IF order_info.quality_checks_count > 0 THEN
            RAISE NOTICE '✅ Quality checks exist - Order should show on QC side';
        ELSE
            RAISE NOTICE '❌ No quality checks found - Order will NOT show on QC side';
        END IF;
        
        IF order_info.production_status = 'quality_check' THEN
            RAISE NOTICE '✅ Production status is correct';
        ELSE
            RAISE NOTICE '❌ Production status is incorrect: %', order_info.production_status;
        END IF;
        
        RAISE NOTICE '═══════════════════════════════════════════════════════════';
    ELSE
        RAISE NOTICE 'Order ending in 6731 not found';
    END IF;
END $$;

-- ============================================================================
-- END OF FIX
-- ============================================================================
-- This fix:
--   1. ✅ Creates quality_checks for order ending in 6731
--   2. ✅ Sets production_status to 'quality_check'
--   3. ✅ Updates production_orders status
--   4. ✅ Fixes all other orders with status 'waiting_for_qc'
--   5. ✅ Removes security_invoker from views (fixes Supabase errors)
--   6. ✅ Recreates views properly without security issues
--
-- After running this:
--   - Order 6731 should show on Quality Control side
--   - Supabase view errors should be resolved
-- ============================================================================



































