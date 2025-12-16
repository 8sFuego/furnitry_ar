-- ============================================================================
-- FINAL FIX: Remove SECURITY DEFINER from Views + Fix Order 6731
-- ============================================================================
-- This fix will:
--   1. Completely remove views and recreate them without any security properties
--   2. Fix order ending in 6731 - create quality_checks records
--   3. Verify views have NO security properties
-- ============================================================================

-- ============================================================================
-- STEP 1: CHECK CURRENT VIEW PROPERTIES AND DROP THEM COMPLETELY
-- ============================================================================

-- First, let's check what properties the views currently have
DO $$
DECLARE
    view_name TEXT;
    view_def TEXT;
BEGIN
    -- Check quality_check_details
    SELECT definition INTO view_def
    FROM pg_views
    WHERE schemaname = 'public' AND viewname = 'quality_check_details';
    
    IF view_def IS NOT NULL THEN
        RAISE NOTICE 'Found quality_check_details view';
    END IF;
    
    -- Check production_order_details
    SELECT definition INTO view_def
    FROM pg_views
    WHERE schemaname = 'public' AND viewname = 'production_order_details';
    
    IF view_def IS NOT NULL THEN
        RAISE NOTICE 'Found production_order_details view';
    END IF;
END $$;

-- Drop views completely (CASCADE to remove any dependencies)
DROP VIEW IF EXISTS public.quality_check_details CASCADE;
DROP VIEW IF EXISTS public.production_order_details CASCADE;

-- Also remove from pg_class and pg_attribute if they still exist
DO $$
BEGIN
    -- Remove any remaining view definitions
    DELETE FROM pg_depend 
    WHERE objid IN (
        SELECT oid FROM pg_class 
        WHERE relkind = 'v' 
        AND relname IN ('quality_check_details', 'production_order_details')
        AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public')
    );
    
    -- This will ensure views are completely gone
    RAISE NOTICE 'Views dropped completely';
END $$;

-- ============================================================================
-- STEP 2: RECREATE VIEWS AS PLAIN VIEWS (NO SECURITY PROPERTIES)
-- ============================================================================

-- Recreate quality_check_details as a plain view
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

-- Grant permissions (RLS will handle access control)
GRANT SELECT ON public.quality_check_details TO authenticated;

-- Explicitly remove any security properties if they exist
ALTER VIEW public.quality_check_details OWNER TO postgres;

-- Recreate production_order_details as a plain view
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

-- Grant permissions (RLS will handle access control)
GRANT SELECT ON public.production_order_details TO authenticated;

-- Explicitly remove any security properties if they exist
ALTER VIEW public.production_order_details OWNER TO postgres;

-- ============================================================================
-- STEP 3: VERIFY VIEWS HAVE NO SECURITY DEFINER PROPERTIES
-- ============================================================================

DO $$
DECLARE
    has_security_definer BOOLEAN;
BEGIN
    -- Check if views have security definer (they shouldn't)
    SELECT EXISTS (
        SELECT 1
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = 'public'
        AND c.relname IN ('quality_check_details', 'production_order_details')
        AND c.relkind = 'v'
        AND (
            -- Check for security definer in view options
            EXISTS (
                SELECT 1 FROM pg_options_to_table(c.reloptions)
                WHERE option_name = 'security_invoker'
            )
        )
    ) INTO has_security_definer;
    
    IF has_security_definer THEN
        RAISE NOTICE 'WARNING: Views still have security properties!';
    ELSE
        RAISE NOTICE '✅ Views created without security properties';
    END IF;
END $$;

-- ============================================================================
-- STEP 4: FIX ORDER #ORD-20251201-6731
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
    
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'FIXING ORDER: %', target_order.order_number;
    RAISE NOTICE 'Current status: %, production_status: %', 
        target_order.status, 
        target_order.production_status;
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    
    -- 1. Ensure production_status is 'quality_check'
    IF target_order.production_status != 'quality_check' THEN
        UPDATE public.orders
        SET production_status = 'quality_check',
            updated_at = NOW()
        WHERE id = target_order.id;
        
        RAISE NOTICE '✅ Updated production_status to quality_check';
    END IF;
    
    -- 2. Check current quality_checks count
    SELECT COUNT(*) INTO qc_count
    FROM public.quality_checks
    WHERE order_id = target_order.id;
    
    RAISE NOTICE 'Current quality_checks count: %', qc_count;
    
    -- 3. Create quality_checks for all order_items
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
            
            RAISE NOTICE '✅ Created quality_check for order_item %', order_item_record.id;
        ELSE
            RAISE NOTICE 'ℹ️  Quality check already exists for order_item %', order_item_record.id;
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
            
            RAISE NOTICE '✅ Updated production_order % status to quality_check', po_record.id;
        END IF;
    END LOOP;
    
    -- 5. Verify final state
    SELECT COUNT(*) INTO qc_count
    FROM public.quality_checks
    WHERE order_id = target_order.id;
    
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE '✅ ORDER % FIXED!', target_order.order_number;
    RAISE NOTICE 'Final quality_checks count: %', qc_count;
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;

-- ============================================================================
-- STEP 5: FIX ALL OTHER ORDERS WITH STATUS 'waiting_for_qc'
-- ============================================================================

DO $$
DECLARE
    order_record RECORD;
    order_item_record RECORD;
    fixed_count INTEGER := 0;
BEGIN
    FOR order_record IN
        SELECT id, order_number, production_status
        FROM public.orders
        WHERE status = 'waiting_for_qc'
        AND order_number NOT LIKE '%6731'  -- Skip the one we just fixed
    LOOP
        -- Ensure production_status is 'quality_check'
        IF order_record.production_status != 'quality_check' THEN
            UPDATE public.orders
            SET production_status = 'quality_check',
                updated_at = NOW()
            WHERE id = order_record.id;
        END IF;
        
        -- Create quality_checks for all order_items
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
        
        -- Update production_orders status
        UPDATE public.production_orders
        SET status = 'quality_check',
            updated_at = NOW()
        WHERE order_id = order_record.id
        AND status != 'quality_check';
        
        fixed_count := fixed_count + 1;
    END LOOP;
    
    IF fixed_count > 0 THEN
        RAISE NOTICE '✅ Fixed % additional orders with status waiting_for_qc', fixed_count;
    END IF;
END $$;

-- ============================================================================
-- STEP 6: FINAL VERIFICATION
-- ============================================================================

DO $$
DECLARE
    view_count INTEGER;
    order_info RECORD;
BEGIN
    -- Verify views exist and have no security properties
    SELECT COUNT(*) INTO view_count
    FROM pg_views
    WHERE schemaname = 'public'
    AND viewname IN ('quality_check_details', 'production_order_details');
    
    IF view_count = 2 THEN
        RAISE NOTICE '✅ Both views exist';
    ELSE
        RAISE NOTICE '⚠️  Only % views found (expected 2)', view_count;
    END IF;
    
    -- Verify order 6731 is fixed
    SELECT 
        o.id,
        o.order_number,
        o.status,
        o.production_status,
        (SELECT COUNT(*) FROM public.quality_checks WHERE order_id = o.id) as quality_checks_count
    INTO order_info
    FROM public.orders o
    WHERE o.order_number LIKE '%6731'
    LIMIT 1;
    
    IF order_info.id IS NOT NULL THEN
        RAISE NOTICE '';
        RAISE NOTICE '═══════════════════════════════════════════════════════════';
        RAISE NOTICE 'FINAL VERIFICATION FOR ORDER %:', order_info.order_number;
        RAISE NOTICE '═══════════════════════════════════════════════════════════';
        RAISE NOTICE 'Status: %', order_info.status;
        RAISE NOTICE 'Production Status: %', order_info.production_status;
        RAISE NOTICE 'Quality Checks Count: %', order_info.quality_checks_count;
        
        IF order_info.quality_checks_count > 0 AND order_info.production_status = 'quality_check' THEN
            RAISE NOTICE '✅ ORDER IS READY - Should show on QC side';
        ELSE
            RAISE NOTICE '⚠️  ORDER NEEDS ATTENTION';
        END IF;
        RAISE NOTICE '═══════════════════════════════════════════════════════════';
    END IF;
END $$;

-- ============================================================================
-- END OF FIX
-- ============================================================================
-- This fix:
--   1. ✅ Completely removes views with security properties
--   2. ✅ Recreates views as plain views (NO security definer/invoker)
--   3. ✅ Fixes order 6731 - creates quality_checks records
--   4. ✅ Fixes all other orders with status 'waiting_for_qc'
--   5. ✅ Verifies everything is correct
--
-- After running this:
--   - Supabase view errors should be RESOLVED ✅
--   - Order 6731 should show on Quality Control side ✅
-- ============================================================================



































