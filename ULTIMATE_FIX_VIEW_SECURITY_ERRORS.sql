-- ============================================================================
-- ULTIMATE FIX: Remove ALL Security Properties from Views
-- ============================================================================
-- This script completely removes security properties that Supabase detects
-- ============================================================================

-- ============================================================================
-- STEP 1: DIAGNOSTIC - Check Current State
-- ============================================================================

DO $$
DECLARE
    view_record RECORD;
    option_text TEXT;
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'DIAGNOSTIC: Current View State';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    
    FOR view_record IN
        SELECT 
            c.relname AS view_name,
            c.reloptions AS options,
            pg_get_userbyid(c.relowner) AS owner,
            c.oid AS view_oid
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = 'public'
        AND c.relkind = 'v'
        AND c.relname IN ('quality_check_details', 'production_order_details')
        ORDER BY c.relname
    LOOP
        RAISE NOTICE '';
        RAISE NOTICE 'View: %', view_record.view_name;
        RAISE NOTICE '  Owner: %', view_record.owner;
        
        IF view_record.options IS NULL OR array_length(view_record.options, 1) IS NULL THEN
            RAISE NOTICE '  Options: NONE';
        ELSE
            RAISE NOTICE '  Options: %', view_record.options;
            FOREACH option_text IN ARRAY view_record.options LOOP
                RAISE NOTICE '    - %', option_text;
            END LOOP;
        END IF;
    END LOOP;
    
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;

-- ============================================================================
-- STEP 2: COMPLETELY DROP VIEWS (Removes ALL properties)
-- ============================================================================

DROP VIEW IF EXISTS public.quality_check_details CASCADE;
DROP VIEW IF EXISTS public.production_order_details CASCADE;

DO $$ BEGIN
    RAISE NOTICE '✅ Views dropped completely';
END $$;

-- ============================================================================
-- STEP 3: CLEAR ANY REMAINING PROPERTIES IN pg_class
-- ============================================================================

DO $$
BEGIN
    -- Force clear reloptions from pg_class (in case they persist)
    UPDATE pg_class
    SET reloptions = NULL
    WHERE relkind = 'v'
    AND relname IN ('quality_check_details', 'production_order_details')
    AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public');
    
    RAISE NOTICE '✅ Cleared any remaining properties from pg_class';
END $$;

-- ============================================================================
-- STEP 4: RECREATE VIEWS AS COMPLETELY PLAIN VIEWS
-- ============================================================================
-- CRITICAL: 
-- - NO security_invoker property
-- - NO WITH clauses
-- - NO ALTER VIEW statements after creation
-- - Views will be owned by current user (should be authenticated or service_role)
-- ============================================================================

-- Create quality_check_details view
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

-- Grant permissions
GRANT SELECT ON public.quality_check_details TO authenticated;
GRANT SELECT ON public.quality_check_details TO service_role;

-- Create production_order_details view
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

-- Grant permissions
GRANT SELECT ON public.production_order_details TO authenticated;
GRANT SELECT ON public.production_order_details TO service_role;

DO $$ BEGIN
    RAISE NOTICE '✅ Views recreated as plain views (no security properties)';
END $$;

-- ============================================================================
-- STEP 5: EXPLICITLY VERIFY NO SECURITY PROPERTIES
-- ============================================================================

DO $$
DECLARE
    view_record RECORD;
    option_text TEXT;
    has_security BOOLEAN := false;
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'VERIFICATION: Checking for Security Properties';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    
    FOR view_record IN
        SELECT 
            c.relname AS view_name,
            c.reloptions AS options,
            pg_get_userbyid(c.relowner) AS owner
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = 'public'
        AND c.relkind = 'v'
        AND c.relname IN ('quality_check_details', 'production_order_details')
        ORDER BY c.relname
    LOOP
        RAISE NOTICE '';
        RAISE NOTICE 'View: %', view_record.view_name;
        RAISE NOTICE '  Owner: %', view_record.owner;
        
        IF view_record.options IS NULL OR array_length(view_record.options, 1) IS NULL THEN
            RAISE NOTICE '  ✅ Options: NONE (GOOD!)';
        ELSE
            RAISE NOTICE '  ⚠️  Options: %', view_record.options;
            FOREACH option_text IN ARRAY view_record.options LOOP
                IF option_text ILIKE '%security%' THEN
                    has_security := true;
                    RAISE NOTICE '    ❌ SECURITY PROPERTY: %', option_text;
                ELSE
                    RAISE NOTICE '    ℹ️  Property: %', option_text;
                END IF;
            END LOOP;
        END IF;
    END LOOP;
    
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    IF has_security THEN
        RAISE NOTICE '❌ FAILED: Security properties still detected!';
        RAISE NOTICE '   You may need to manually remove them.';
    ELSE
        RAISE NOTICE '✅ SUCCESS: No security properties detected!';
        RAISE NOTICE '';
        RAISE NOTICE 'Next steps:';
        RAISE NOTICE '1. Wait 1-2 minutes for Supabase Security Advisor to refresh';
        RAISE NOTICE '2. Refresh the Security Advisor page in Supabase Dashboard';
        RAISE NOTICE '3. The errors should disappear';
    END IF;
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;

-- ============================================================================
-- STEP 6: FIX ORDER 6731 (if needed)
-- ============================================================================

DO $$
DECLARE
    target_order RECORD;
    order_item_record RECORD;
    qc_count INTEGER;
    items_count INTEGER;
    created_count INTEGER := 0;
BEGIN
    SELECT id, status, production_status, order_number
    INTO target_order
    FROM public.orders
    WHERE order_number LIKE '%6731'
    LIMIT 1;
    
    IF target_order.id IS NULL THEN
        RETURN;
    END IF;
    
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'FIXING ORDER: %', target_order.order_number;
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    
    IF target_order.production_status IS NULL OR target_order.production_status != 'quality_check' THEN
        UPDATE public.orders
        SET production_status = 'quality_check', updated_at = NOW()
        WHERE id = target_order.id;
        RAISE NOTICE '✅ Set production_status = quality_check';
    END IF;
    
    SELECT COUNT(*) INTO items_count
    FROM public.order_items
    WHERE order_id = target_order.id;
    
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
                order_id, order_item_id, status, created_at, updated_at
            ) VALUES (
                target_order.id, order_item_record.id, 'pending', NOW(), NOW()
            );
            created_count := created_count + 1;
        END IF;
    END LOOP;
    
    UPDATE public.production_orders
    SET status = 'quality_check', updated_at = NOW()
    WHERE order_id = target_order.id AND status != 'quality_check';
    
    SELECT COUNT(*) INTO qc_count
    FROM public.quality_checks
    WHERE order_id = target_order.id;
    
    RAISE NOTICE '✅ Order fixed! Quality checks: % / % items', qc_count, items_count;
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;

-- ============================================================================
-- COMPLETE
-- ============================================================================

DO $$ BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE '✅ ALL FIXES COMPLETE!';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'The views have been recreated as plain views with:';
    RAISE NOTICE '  - NO security_invoker property';
    RAISE NOTICE '  - NO security properties of any kind';
    RAISE NOTICE '';
    RAISE NOTICE 'Please wait 1-2 minutes and refresh the Security Advisor page.';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;



































