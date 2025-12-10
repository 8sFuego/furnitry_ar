-- ============================================================================
-- FIX SUPABASE "Security Definer View" ERRORS
-- ============================================================================
-- This script completely removes security properties from views
-- Run this in Supabase SQL Editor
-- ============================================================================

-- ============================================================================
-- STEP 1: Try to RESET any existing security properties (if views exist)
-- ============================================================================

DO $$
BEGIN
    -- Try to reset security_invoker on quality_check_details
    BEGIN
        ALTER VIEW IF EXISTS public.quality_check_details RESET (security_invoker);
        RAISE NOTICE '✅ Reset security_invoker on quality_check_details';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'ℹ️  Could not reset (view may not exist or property not set): %', SQLERRM;
    END;
    
    -- Try to reset security_invoker on production_order_details
    BEGIN
        ALTER VIEW IF EXISTS public.production_order_details RESET (security_invoker);
        RAISE NOTICE '✅ Reset security_invoker on production_order_details';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'ℹ️  Could not reset (view may not exist or property not set): %', SQLERRM;
    END;
END $$;

-- ============================================================================
-- STEP 2: DROP VIEWS COMPLETELY (removes all properties)
-- ============================================================================

DROP VIEW IF EXISTS public.quality_check_details CASCADE;
DROP VIEW IF EXISTS public.production_order_details CASCADE;

-- ============================================================================
-- STEP 3: RECREATE VIEWS AS PLAIN VIEWS (NO SECURITY PROPERTIES)
-- ============================================================================
-- CRITICAL: Do NOT use WITH (security_invoker = ...) or any security clauses
-- Plain views without security properties are what Supabase expects
-- ============================================================================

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

-- ============================================================================
-- IMPORTANT: DO NOT RUN THESE COMMANDS AFTER CREATING THE VIEWS!
-- These would re-add the security_invoker property:
-- 
-- ALTER VIEW public.quality_check_details SET (security_invoker = true);
-- ALTER VIEW public.production_order_details SET (security_invoker = true);
-- ============================================================================

-- ============================================================================
-- STEP 4: FIX ORDER 6731 (if needed)
-- ============================================================================

DO $$
DECLARE
    target_order RECORD;
    order_item_record RECORD;
    qc_count INTEGER;
    items_count INTEGER;
BEGIN
    SELECT id, status, production_status, order_number
    INTO target_order
    FROM public.orders
    WHERE order_number LIKE '%6731'
    LIMIT 1;
    
    IF target_order.id IS NOT NULL THEN
        IF target_order.production_status IS NULL OR target_order.production_status != 'quality_check' THEN
            UPDATE public.orders
            SET production_status = 'quality_check', updated_at = NOW()
            WHERE id = target_order.id;
        END IF;
        
        SELECT COUNT(*) INTO items_count
        FROM public.order_items
        WHERE order_id = target_order.id;
        
        FOR order_item_record IN
            SELECT id FROM public.order_items
            WHERE order_id = target_order.id
        LOOP
            INSERT INTO public.quality_checks (
                order_id, order_item_id, status, created_at, updated_at
            )
            SELECT
                target_order.id, order_item_record.id, 'pending', NOW(), NOW()
            WHERE NOT EXISTS (
                SELECT 1 FROM public.quality_checks
                WHERE order_id = target_order.id
                AND order_item_id = order_item_record.id
            );
        END LOOP;
        
        UPDATE public.production_orders
        SET status = 'quality_check', updated_at = NOW()
        WHERE order_id = target_order.id AND status != 'quality_check';
    END IF;
END $$;

-- ============================================================================
-- STEP 5: VERIFY VIEWS HAVE NO SECURITY PROPERTIES
-- ============================================================================

DO $$
DECLARE
    has_security_property BOOLEAN;
BEGIN
    -- Check quality_check_details
    SELECT EXISTS (
        SELECT 1
        FROM pg_options_to_table(
            (SELECT reloptions FROM pg_class WHERE relname = 'quality_check_details' AND relkind = 'v')
        ) AS options(option_name, option_value)
        WHERE option_name = 'security_invoker'
    ) INTO has_security_property;
    
    IF has_security_property THEN
        RAISE WARNING '⚠️  quality_check_details still has security_invoker property!';
    ELSE
        RAISE NOTICE '✅ quality_check_details has NO security properties';
    END IF;
    
    -- Check production_order_details
    SELECT EXISTS (
        SELECT 1
        FROM pg_options_to_table(
            (SELECT reloptions FROM pg_class WHERE relname = 'production_order_details' AND relkind = 'v')
        ) AS options(option_name, option_value)
        WHERE option_name = 'security_invoker'
    ) INTO has_security_property;
    
    IF has_security_property THEN
        RAISE WARNING '⚠️  production_order_details still has security_invoker property!';
    ELSE
        RAISE NOTICE '✅ production_order_details has NO security properties';
    END IF;
END $$;

-- ============================================================================
-- DONE!
-- ============================================================================
-- Wait 1-2 minutes and refresh the Supabase Security Advisor page
-- The errors should be gone!
-- ============================================================================
-- 
-- IMPORTANT REMINDERS:
-- 1. DO NOT run ALTER VIEW ... SET (security_invoker = true) on these views
-- 2. DO NOT use WITH (security_invoker = ...) when creating these views
-- 3. If you need to modify these views, use CREATE OR REPLACE VIEW without any security clauses
-- ============================================================================

