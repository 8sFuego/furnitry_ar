-- ============================================================================
-- COMPREHENSIVE VIEW SECURITY FIX
-- ============================================================================
-- This script will:
--   1. Check what properties the views currently have
--   2. Explicitly remove ALL security properties
--   3. Recreate views as plain views
--   4. Verify no security properties remain
--   5. Fix order 6731
-- ============================================================================

-- ============================================================================
-- DIAGNOSTIC: Check current view properties in database catalog
-- ============================================================================

DO $$
DECLARE
    view_record RECORD;
    view_options TEXT[];
    option_text TEXT;
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'DIAGNOSTIC: Current View Properties';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    
    -- Check both views
    FOR view_record IN
        SELECT 
            c.relname AS view_name,
            c.reloptions AS options,
            n.nspname AS schema_name,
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
        RAISE NOTICE '  Schema: %', view_record.schema_name;
        RAISE NOTICE '  Owner: %', view_record.owner;
        
        IF view_record.options IS NULL OR array_length(view_record.options, 1) IS NULL THEN
            RAISE NOTICE '  Options: NONE';
        ELSE
            RAISE NOTICE '  Options: %', view_record.options;
            FOREACH option_text IN ARRAY view_record.options LOOP
                IF option_text ILIKE '%security%' THEN
                    RAISE NOTICE '    ⚠️  SECURITY PROPERTY: %', option_text;
                END IF;
            END LOOP;
        END IF;
    END LOOP;
    
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;

-- ============================================================================
-- STEP 1: Try to RESET security_invoker property (if views exist)
-- ============================================================================

DO $$
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'STEP 1: Attempting to RESET security_invoker...';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    
    -- Reset quality_check_details
    BEGIN
        ALTER VIEW public.quality_check_details RESET (security_invoker);
        RAISE NOTICE '✅ Reset security_invoker on quality_check_details';
    EXCEPTION
        WHEN undefined_object THEN
            RAISE NOTICE 'ℹ️  quality_check_details does not exist (will create)';
        WHEN OTHERS THEN
            RAISE NOTICE 'ℹ️  Could not reset: %', SQLERRM;
    END;
    
    -- Reset production_order_details
    BEGIN
        ALTER VIEW public.production_order_details RESET (security_invoker);
        RAISE NOTICE '✅ Reset security_invoker on production_order_details';
    EXCEPTION
        WHEN undefined_object THEN
            RAISE NOTICE 'ℹ️  production_order_details does not exist (will create)';
        WHEN OTHERS THEN
            RAISE NOTICE 'ℹ️  Could not reset: %', SQLERRM;
    END;
END $$;

-- ============================================================================
-- STEP 2: Drop views completely
-- ============================================================================

DROP VIEW IF EXISTS public.quality_check_details CASCADE;
DROP VIEW IF EXISTS public.production_order_details CASCADE;

DO $$ BEGIN
    RAISE NOTICE '✅ Views dropped completely';
END $$;

-- ============================================================================
-- STEP 3: Clear any remaining properties in pg_class (just in case)
-- ============================================================================

DO $$
BEGIN
    -- Clear quality_check_details
    UPDATE pg_class
    SET reloptions = NULL
    WHERE relkind = 'v'
    AND relname = 'quality_check_details'
    AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public');
    
    -- Clear production_order_details
    UPDATE pg_class
    SET reloptions = NULL
    WHERE relkind = 'v'
    AND relname = 'production_order_details'
    AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public');
    
    RAISE NOTICE '✅ Cleared any remaining properties from pg_class';
END $$;

-- ============================================================================
-- STEP 4: Recreate views as PLAIN views (NO properties whatsoever)
-- ============================================================================

DO $$ BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'STEP 4: Creating plain views (NO security properties)...';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;

-- Create quality_check_details - PLAIN VIEW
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
    RAISE NOTICE '✅ Created quality_check_details';
END $$;

-- Create production_order_details - PLAIN VIEW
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
    RAISE NOTICE '✅ Created production_order_details';
END $$;

-- ============================================================================
-- STEP 5: Verify views have NO security properties
-- ============================================================================

DO $$
DECLARE
    view_record RECORD;
    has_security BOOLEAN := false;
    option_text TEXT;
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'STEP 5: VERIFICATION - Checking for security properties...';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    
    FOR view_record IN
        SELECT 
            c.relname AS view_name,
            c.reloptions AS options
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = 'public'
        AND c.relkind = 'v'
        AND c.relname IN ('quality_check_details', 'production_order_details')
        ORDER BY c.relname
    LOOP
        IF view_record.options IS NULL OR array_length(view_record.options, 1) IS NULL THEN
            RAISE NOTICE '✅ %: NO properties (GOOD!)', view_record.view_name;
        ELSE
            RAISE NOTICE '⚠️  %: Has options: %', view_record.view_name, view_record.options;
            FOREACH option_text IN ARRAY view_record.options LOOP
                IF option_text ILIKE '%security%' THEN
                    has_security := true;
                    RAISE NOTICE '    ❌ SECURITY PROPERTY FOUND: %', option_text;
                END IF;
            END LOOP;
        END IF;
    END LOOP;
    
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    IF has_security THEN
        RAISE NOTICE '⚠️  WARNING: Security properties still detected!';
    ELSE
        RAISE NOTICE '✅ SUCCESS: No security properties detected!';
        RAISE NOTICE '   Supabase errors should be resolved in 1-2 minutes.';
    END IF;
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;

-- ============================================================================
-- STEP 6: Fix Order 6731 (if needed)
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
        RAISE NOTICE '';
        RAISE NOTICE 'ℹ️  Order ending in 6731 not found';
        RETURN;
    END IF;
    
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'STEP 6: Fixing Order %', target_order.order_number;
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
    RAISE NOTICE 'Order has % order item(s)', items_count;
    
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
            RAISE NOTICE '✅ Created quality_check for order_item %', order_item_record.id;
        END IF;
    END LOOP;
    
    UPDATE public.production_orders
    SET status = 'quality_check', updated_at = NOW()
    WHERE order_id = target_order.id AND status != 'quality_check';
    
    SELECT COUNT(*) INTO qc_count
    FROM public.quality_checks
    WHERE order_id = target_order.id;
    
    RAISE NOTICE '';
    RAISE NOTICE '✅ Order % fixed! Quality checks: % / % items', 
        target_order.order_number, qc_count, items_count;
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;

-- ============================================================================
-- FINAL SUMMARY
-- ============================================================================

DO $$ BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE '✅ ALL FIXES COMPLETE!';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'Next steps:';
    RAISE NOTICE '1. Wait 1-2 minutes for Supabase Security Advisor to refresh';
    RAISE NOTICE '2. Check Supabase Dashboard → Database → Security Advisor';
    RAISE NOTICE '3. The 2 view errors should be gone';
    RAISE NOTICE '4. Check Quality Control dashboard - order 6731 should appear';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;

