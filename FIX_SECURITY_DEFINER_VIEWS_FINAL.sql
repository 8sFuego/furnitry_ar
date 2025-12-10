-- ============================================================================
-- FINAL FIX: Remove SECURITY DEFINER from Views
-- ============================================================================
-- This script completely removes all security properties from views
-- Run this in Supabase SQL Editor
-- ============================================================================

-- ============================================================================
-- STEP 1: Try to RESET any existing security properties
-- ============================================================================

DO $$
BEGIN
    -- Try to reset security_invoker on quality_check_details
    BEGIN
        ALTER VIEW IF EXISTS public.quality_check_details RESET (security_invoker);
        RAISE NOTICE '✅ Reset security_invoker on quality_check_details';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'ℹ️  Could not reset security_invoker on quality_check_details: %', SQLERRM;
    END;
    
    -- Try to reset security_invoker on production_order_details
    BEGIN
        ALTER VIEW IF EXISTS public.production_order_details RESET (security_invoker);
        RAISE NOTICE '✅ Reset security_invoker on production_order_details';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'ℹ️  Could not reset security_invoker on production_order_details: %', SQLERRM;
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
-- IMPORTANT: 
-- - Do NOT use WITH (security_invoker = ...) or any security clauses
-- - Do NOT use WITH (security_invoker = true) - Supabase flags this as an error
-- - Just create plain views - they will default to SECURITY INVOKER behavior
-- - Plain views (without security properties) are what Supabase expects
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

-- ============================================================================
-- STEP 4: GRANT PERMISSIONS (if needed)
-- ============================================================================

GRANT SELECT ON public.quality_check_details TO authenticated;
GRANT SELECT ON public.production_order_details TO authenticated;

-- ============================================================================
-- STEP 5: VERIFY VIEWS HAVE NO SECURITY PROPERTIES
-- ============================================================================

DO $$
DECLARE
    has_security_property BOOLEAN := false;
    view_name TEXT;
    option_name TEXT;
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

