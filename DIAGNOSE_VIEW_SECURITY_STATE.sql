-- ============================================================================
-- DIAGNOSE: Check Current Security State of Views
-- ============================================================================
-- Run this to see what security properties the views currently have
-- ============================================================================

SELECT 
    schemaname,
    viewname,
    viewowner,
    definition
FROM pg_views
WHERE viewname IN ('quality_check_details', 'production_order_details')
AND schemaname = 'public';

-- Check for security_invoker option
SELECT 
    c.relname AS view_name,
    c.relkind,
    c.reloptions,
    CASE 
        WHEN c.reloptions IS NULL THEN 'No options set'
        ELSE array_to_string(c.reloptions, ', ')
    END AS options
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE c.relname IN ('quality_check_details', 'production_order_details')
AND c.relkind = 'v'
AND n.nspname = 'public';

-- Detailed check for security_invoker property
SELECT 
    c.relname AS view_name,
    opt.option_name,
    opt.option_value
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
LEFT JOIN pg_options_to_table(c.reloptions) AS opt(option_name, option_value) ON true
WHERE c.relname IN ('quality_check_details', 'production_order_details')
AND c.relkind = 'v'
AND n.nspname = 'public'
ORDER BY c.relname, opt.option_name;

-- Check if views depend on SECURITY DEFINER functions
SELECT 
    p.proname AS function_name,
    p.prosecdef AS is_security_definer,
    CASE 
        WHEN p.prosecdef THEN 'SECURITY DEFINER'
        ELSE 'SECURITY INVOKER'
    END AS security_type,
    c.relname AS dependent_view
FROM pg_proc p
JOIN pg_depend d ON d.refobjid = p.oid
JOIN pg_class c ON c.oid = d.objid
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE c.relname IN ('quality_check_details', 'production_order_details')
AND c.relkind = 'v'
AND n.nspname = 'public'
AND d.deptype = 'n';



































