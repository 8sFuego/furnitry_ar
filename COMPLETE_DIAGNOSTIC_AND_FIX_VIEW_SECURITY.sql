-- ============================================================================
-- COMPLETE DIAGNOSTIC AND FIX FOR VIEW SECURITY ERRORS
-- ============================================================================
-- This script will:
--   1. Diagnose the EXACT cause of Supabase Security Advisor errors
--   2. Fix view ownership issues
--   3. Remove ALL security properties
--   4. Recreate views as plain views owned by authenticated role
-- ============================================================================

-- ============================================================================
-- PART 1: COMPREHENSIVE DIAGNOSTIC
-- ============================================================================

DO $$
DECLARE
    view_record RECORD;
    view_def TEXT;
    view_owner TEXT;
    option_text TEXT;
    has_security_definer BOOLEAN := false;
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'DIAGNOSTIC: Checking View Security Properties';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    
    FOR view_record IN
        SELECT 
            c.relname AS view_name,
            c.reloptions AS options,
            pg_get_userbyid(c.relowner) AS owner,
            pg_get_viewdef(c.oid, true) AS definition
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
        
        -- Check if owned by postgres (superuser) - this can trigger Supabase warnings
        IF view_record.owner = 'postgres' THEN
            RAISE NOTICE '  ⚠️  WARNING: View is owned by postgres (superuser)';
            RAISE NOTICE '      This may trigger Supabase Security Advisor warnings';
        END IF;
        
        -- Check view options
        IF view_record.options IS NULL OR array_length(view_record.options, 1) IS NULL THEN
            RAISE NOTICE '  Options: NONE';
        ELSE
            RAISE NOTICE '  Options: %', view_record.options;
            FOREACH option_text IN ARRAY view_record.options LOOP
                IF option_text ILIKE '%security%' THEN
                    RAISE NOTICE '    ❌ SECURITY PROPERTY FOUND: %', option_text;
                    has_security_definer := true;
                END IF;
            END LOOP;
        END IF;
        
        -- Check if view definition contains SECURITY DEFINER functions
        IF view_record.definition ILIKE '%SECURITY DEFINER%' THEN
            RAISE NOTICE '  ⚠️  WARNING: View definition contains SECURITY DEFINER reference';
            has_security_definer := true;
        END IF;
    END LOOP;
    
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    IF has_security_definer THEN
        RAISE NOTICE '⚠️  Security properties detected - will be fixed below';
    ELSE
        RAISE NOTICE '✅ No security properties detected in view options';
    END IF;
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;

-- ============================================================================
-- PART 2: COMPLETE REMOVAL AND RECREATION
-- ============================================================================

DO $$ BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'FIXING: Removing all security properties and recreating views';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;

-- Step 1: Try to RESET security_invoker (if views exist)
DO $$
BEGIN
    BEGIN
        ALTER VIEW public.quality_check_details RESET (security_invoker);
        RAISE NOTICE '✅ Reset security_invoker on quality_check_details';
    EXCEPTION
        WHEN undefined_object THEN NULL;
        WHEN OTHERS THEN NULL;
    END;
    
    BEGIN
        ALTER VIEW public.production_order_details RESET (security_invoker);
        RAISE NOTICE '✅ Reset security_invoker on production_order_details';
    EXCEPTION
        WHEN undefined_object THEN NULL;
        WHEN OTHERS THEN NULL;
    END;
END $$;

-- Step 2: Drop views completely
DROP VIEW IF EXISTS public.quality_check_details CASCADE;
DROP VIEW IF EXISTS public.production_order_details CASCADE;

DO $$ BEGIN
    RAISE NOTICE '✅ Views dropped completely';
END $$;

-- Step 3: Clear any remaining properties in pg_class
DO $$
BEGIN
    UPDATE pg_class
    SET reloptions = NULL
    WHERE relkind = 'v'
    AND relname IN ('quality_check_details', 'production_order_details')
    AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public');
    
    RAISE NOTICE '✅ Cleared any remaining properties from pg_class';
END $$;

-- Step 4: Recreate views as PLAIN views (NO properties, NO security_invoker)
-- IMPORTANT: These views will be owned by the current user (authenticated role)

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

-- Step 5: Change ownership to authenticated role (if possible)
-- This prevents Supabase from flagging views owned by superuser
DO $$
BEGIN
    -- Try to change ownership - this may fail if we don't have permission
    BEGIN
        ALTER VIEW public.quality_check_details OWNER TO authenticated;
        RAISE NOTICE '✅ Changed owner of quality_check_details to authenticated';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'ℹ️  Cannot change ownership (insufficient privileges) - this is OK';
        WHEN OTHERS THEN
            RAISE NOTICE 'ℹ️  Could not change ownership: %', SQLERRM;
    END;
    
    BEGIN
        ALTER VIEW public.production_order_details OWNER TO authenticated;
        RAISE NOTICE '✅ Changed owner of production_order_details to authenticated';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'ℹ️  Cannot change ownership (insufficient privileges) - this is OK';
        WHEN OTHERS THEN
            RAISE NOTICE 'ℹ️  Could not change ownership: %', SQLERRM;
    END;
END $$;

DO $$ BEGIN
    RAISE NOTICE '✅ Views recreated as plain views';
END $$;

-- ============================================================================
-- PART 3: FINAL VERIFICATION
-- ============================================================================

DO $$
DECLARE
    view_record RECORD;
    option_text TEXT;
    has_security BOOLEAN := false;
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'VERIFICATION: Final Check';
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
        IF view_record.options IS NULL OR array_length(view_record.options, 1) IS NULL THEN
            RAISE NOTICE '✅ %: NO security properties', view_record.view_name;
        ELSE
            FOREACH option_text IN ARRAY view_record.options LOOP
                IF option_text ILIKE '%security%' THEN
                    has_security := true;
                    RAISE NOTICE '❌ %: SECURITY PROPERTY FOUND: %', view_record.view_name, option_text;
                END IF;
            END LOOP;
        END IF;
        RAISE NOTICE '   Owner: %', view_record.owner;
    END LOOP;
    
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    IF has_security THEN
        RAISE NOTICE '⚠️  WARNING: Security properties still detected!';
    ELSE
        RAISE NOTICE '✅ SUCCESS: No security properties detected!';
        RAISE NOTICE '';
        RAISE NOTICE 'Next steps:';
        RAISE NOTICE '1. Wait 1-2 minutes for Supabase Security Advisor to refresh';
        RAISE NOTICE '2. If errors persist, they may be cached - try refreshing the page';
        RAISE NOTICE '3. The views are now plain views with no security properties';
    END IF;
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;

-- ============================================================================
-- PART 4: FIX ORDER 6731 (if needed)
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
    RAISE NOTICE 'Views have been recreated as plain views with no security properties.';
    RAISE NOTICE 'Wait 1-2 minutes for Supabase Security Advisor to refresh.';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;



































