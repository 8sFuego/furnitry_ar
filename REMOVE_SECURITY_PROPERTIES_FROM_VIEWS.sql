-- ============================================================================
-- ULTIMATE FIX: Remove ALL Security Properties from Views
-- ============================================================================
-- Problem: Supabase Security Advisor detects "Security Definer View" errors
-- Root Cause: Views have security_invoker = true set (from COMPREHENSIVE_PRODUCTION_QC_FIX.sql)
-- Solution: Explicitly remove ALL security properties and recreate as plain views
-- ============================================================================

-- ============================================================================
-- STEP 1: CHECK CURRENT VIEW PROPERTIES (Diagnostic)
-- ============================================================================

DO $$
DECLARE
    view_options TEXT[];
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'STEP 1: Checking current view properties...';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    
    -- Check quality_check_details
    SELECT reloptions INTO view_options
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
    AND c.relname = 'quality_check_details'
    AND c.relkind = 'v';
    
    IF view_options IS NULL OR array_length(view_options, 1) IS NULL THEN
        RAISE NOTICE 'quality_check_details: Currently has NO properties';
    ELSE
        RAISE NOTICE 'quality_check_details: Current properties: %', view_options;
    END IF;
    
    -- Check production_order_details
    SELECT reloptions INTO view_options
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
    AND c.relname = 'production_order_details'
    AND c.relkind = 'v';
    
    IF view_options IS NULL OR array_length(view_options, 1) IS NULL THEN
        RAISE NOTICE 'production_order_details: Currently has NO properties';
    ELSE
        RAISE NOTICE 'production_order_details: Current properties: %', view_options;
    END IF;
END $$;

-- ============================================================================
-- STEP 2: EXPLICITLY RESET SECURITY PROPERTIES (Before dropping)
-- ============================================================================

DO $$
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'STEP 2: Attempting to reset security_invoker properties...';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    
    -- Try to reset security_invoker on quality_check_details
    BEGIN
        ALTER VIEW public.quality_check_details RESET (security_invoker);
        RAISE NOTICE '✅ Reset security_invoker on quality_check_details';
    EXCEPTION
        WHEN undefined_object THEN
            RAISE NOTICE 'ℹ️  quality_check_details does not exist yet (will create)';
        WHEN OTHERS THEN
            RAISE NOTICE 'ℹ️  Could not reset (may not have the property): %', SQLERRM;
    END;
    
    -- Try to reset security_invoker on production_order_details
    BEGIN
        ALTER VIEW public.production_order_details RESET (security_invoker);
        RAISE NOTICE '✅ Reset security_invoker on production_order_details';
    EXCEPTION
        WHEN undefined_object THEN
            RAISE NOTICE 'ℹ️  production_order_details does not exist yet (will create)';
        WHEN OTHERS THEN
            RAISE NOTICE 'ℹ️  Could not reset (may not have the property): %', SQLERRM;
    END;
END $$;

-- ============================================================================
-- STEP 3: DROP VIEWS COMPLETELY (Removes ALL properties)
-- ============================================================================

DO $$ BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'STEP 3: Dropping views completely...';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;

DROP VIEW IF EXISTS public.quality_check_details CASCADE;
DROP VIEW IF EXISTS public.production_order_details CASCADE;

DO $$ BEGIN
    RAISE NOTICE '✅ Views dropped completely';
END $$;

-- ============================================================================
-- STEP 4: CLEAR ANY REMAINING PROPERTIES IN pg_class
-- ============================================================================

DO $$
DECLARE
    cleared_count INTEGER;
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'STEP 4: Clearing any remaining properties in pg_class...';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    
    -- Clear reloptions for quality_check_details
    UPDATE pg_class
    SET reloptions = NULL
    WHERE relkind = 'v'
    AND relname = 'quality_check_details'
    AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public');
    
    GET DIAGNOSTICS cleared_count = ROW_COUNT;
    IF cleared_count > 0 THEN
        RAISE NOTICE '✅ Cleared properties from quality_check_details in pg_class';
    END IF;
    
    -- Clear reloptions for production_order_details
    UPDATE pg_class
    SET reloptions = NULL
    WHERE relkind = 'v'
    AND relname = 'production_order_details'
    AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public');
    
    GET DIAGNOSTICS cleared_count = ROW_COUNT;
    IF cleared_count > 0 THEN
        RAISE NOTICE '✅ Cleared properties from production_order_details in pg_class';
    END IF;
END $$;

-- ============================================================================
-- STEP 5: RECREATE VIEWS AS COMPLETELY PLAIN VIEWS
-- ============================================================================
-- CRITICAL: NO security_invoker, NO WITH clauses, just plain CREATE VIEW
-- ============================================================================

DO $$ BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'STEP 5: Recreating views as plain views (NO security properties)...';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;

-- Create quality_check_details view - COMPLETELY PLAIN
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

GRANT SELECT ON public.quality_check_details TO authenticated;

DO $$ BEGIN
    RAISE NOTICE '✅ Created quality_check_details (plain view, no security properties)';
END $$;

-- Create production_order_details view - COMPLETELY PLAIN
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

GRANT SELECT ON public.production_order_details TO authenticated;

DO $$ BEGIN
    RAISE NOTICE '✅ Created production_order_details (plain view, no security properties)';
END $$;

-- ============================================================================
-- STEP 6: VERIFY VIEWS HAVE NO SECURITY PROPERTIES
-- ============================================================================

DO $$
DECLARE
    view_options TEXT[];
    has_security BOOLEAN;
    option_text TEXT;
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'STEP 6: VERIFICATION - Checking for security properties...';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    
    -- Check quality_check_details
    SELECT reloptions INTO view_options
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
    AND c.relname = 'quality_check_details'
    AND c.relkind = 'v';
    
    IF view_options IS NULL OR array_length(view_options, 1) IS NULL THEN
        RAISE NOTICE '✅ quality_check_details: NO security properties detected';
    ELSE
        RAISE NOTICE '⚠️  quality_check_details has options: %', view_options;
        has_security := false;
        FOREACH option_text IN ARRAY view_options LOOP
            IF option_text ILIKE '%security%' THEN
                has_security := true;
                RAISE NOTICE '   ❌ SECURITY PROPERTY FOUND: %', option_text;
            END IF;
        END LOOP;
        IF NOT has_security THEN
            RAISE NOTICE '✅ quality_check_details: Has options but NO security properties';
        END IF;
    END IF;
    
    -- Check production_order_details
    SELECT reloptions INTO view_options
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
    AND c.relname = 'production_order_details'
    AND c.relkind = 'v';
    
    IF view_options IS NULL OR array_length(view_options, 1) IS NULL THEN
        RAISE NOTICE '✅ production_order_details: NO security properties detected';
    ELSE
        RAISE NOTICE '⚠️  production_order_details has options: %', view_options;
        has_security := false;
        FOREACH option_text IN ARRAY view_options LOOP
            IF option_text ILIKE '%security%' THEN
                has_security := true;
                RAISE NOTICE '   ❌ SECURITY PROPERTY FOUND: %', option_text;
            END IF;
        END LOOP;
        IF NOT has_security THEN
            RAISE NOTICE '✅ production_order_details: Has options but NO security properties';
        END IF;
    END IF;
    
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'If both views show "NO security properties", Supabase errors should be resolved!';
    RAISE NOTICE 'Wait 1-2 minutes for Supabase Security Advisor to refresh.';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;

-- ============================================================================
-- STEP 7: FIX ORDER #ORD-20251201-6731 (If needed)
-- ============================================================================

DO $$
DECLARE
    target_order RECORD;
    order_item_record RECORD;
    qc_count INTEGER;
    items_count INTEGER;
    created_count INTEGER := 0;
BEGIN
    -- Find order ending in 6731
    SELECT id, status, production_status, order_number
    INTO target_order
    FROM public.orders
    WHERE order_number LIKE '%6731'
    LIMIT 1;
    
    IF target_order.id IS NULL THEN
        RAISE NOTICE '';
        RAISE NOTICE 'ℹ️  Order ending in 6731 not found (may have been fixed already)';
        RETURN;
    END IF;
    
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'STEP 7: Fixing Order %', target_order.order_number;
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    
    -- Set production_status
    IF target_order.production_status IS NULL OR target_order.production_status != 'quality_check' THEN
        UPDATE public.orders
        SET production_status = 'quality_check',
            updated_at = NOW()
        WHERE id = target_order.id;
        RAISE NOTICE '✅ Set production_status = quality_check';
    END IF;
    
    -- Count order items
    SELECT COUNT(*) INTO items_count
    FROM public.order_items
    WHERE order_id = target_order.id;
    RAISE NOTICE 'Order has % order item(s)', items_count;
    
    -- Create quality_checks for missing items
    FOR order_item_record IN
        SELECT id FROM public.order_items
        WHERE order_id = target_order.id
    LOOP
        IF NOT EXISTS (
            SELECT 1 FROM public.quality_checks
            WHERE order_id = target_order.id
            AND order_item_id = order_item_record.id
        ) THEN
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
            created_count := created_count + 1;
            RAISE NOTICE '✅ Created quality_check for order_item %', order_item_record.id;
        END IF;
    END LOOP;
    
    -- Update production_orders
    UPDATE public.production_orders
    SET status = 'quality_check',
        updated_at = NOW()
    WHERE order_id = target_order.id
    AND status != 'quality_check';
    
    -- Final count
    SELECT COUNT(*) INTO qc_count
    FROM public.quality_checks
    WHERE order_id = target_order.id;
    
    RAISE NOTICE '';
    RAISE NOTICE '✅ Order % fixed! Quality checks: % / % items', 
        target_order.order_number, qc_count, items_count;
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;

-- ============================================================================
-- COMPLETE!
-- ============================================================================

DO $$ BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE '✅ ALL FIXES COMPLETE!';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'Next steps:';
    RAISE NOTICE '1. Wait 1-2 minutes for Supabase Security Advisor to refresh';
    RAISE NOTICE '2. Check Supabase Security Advisor - errors should be gone';
    RAISE NOTICE '3. Check Quality Control dashboard - order 6731 should appear';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;



































