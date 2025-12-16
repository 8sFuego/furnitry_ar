-- ============================================================================
-- COMPREHENSIVE DIAGNOSTIC: Why Supabase Security Advisor Shows Errors
-- ============================================================================
-- Run this to understand exactly what Supabase is detecting
-- ============================================================================

-- ============================================================================
-- CHECK 1: View Properties (reloptions)
-- ============================================================================

SELECT 
    'View Properties Check' AS check_type,
    c.relname AS view_name,
    c.reloptions AS view_options,
    pg_get_userbyid(c.relowner) AS owner,
    CASE 
        WHEN c.reloptions IS NULL THEN '✅ NO properties'
        WHEN array_to_string(c.reloptions, ', ') ILIKE '%security%' THEN '❌ HAS security properties'
        ELSE '⚠️  Has other properties: ' || array_to_string(c.reloptions, ', ')
    END AS status
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
AND c.relkind = 'v'
AND c.relname IN ('quality_check_details', 'production_order_details')
ORDER BY c.relname;

-- ============================================================================
-- CHECK 2: View Ownership
-- ============================================================================

SELECT 
    'View Ownership Check' AS check_type,
    c.relname AS view_name,
    pg_get_userbyid(c.relowner) AS owner,
    CASE 
        WHEN pg_get_userbyid(c.relowner) = 'postgres' THEN '⚠️  Owned by postgres (superuser) - may trigger warnings'
        WHEN pg_get_userbyid(c.relowner) = 'authenticated' THEN '✅ Owned by authenticated'
        WHEN pg_get_userbyid(c.relowner) = 'service_role' THEN '✅ Owned by service_role'
        ELSE 'ℹ️  Owned by: ' || pg_get_userbyid(c.relowner)
    END AS status
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
AND c.relkind = 'v'
AND c.relname IN ('quality_check_details', 'production_order_details')
ORDER BY c.relname;

-- ============================================================================
-- CHECK 3: View Definition (Check for SECURITY DEFINER in SQL)
-- ============================================================================

SELECT 
    'View Definition Check' AS check_type,
    c.relname AS view_name,
    CASE 
        WHEN pg_get_viewdef(c.oid, true) ILIKE '%SECURITY DEFINER%' THEN '❌ Contains SECURITY DEFINER in definition'
        WHEN pg_get_viewdef(c.oid, true) ILIKE '%security_invoker%' THEN '❌ Contains security_invoker in definition'
        ELSE '✅ Definition looks clean'
    END AS status,
    LEFT(pg_get_viewdef(c.oid, true), 200) AS definition_preview
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
AND c.relkind = 'v'
AND c.relname IN ('quality_check_details', 'production_order_details')
ORDER BY c.relname;

-- ============================================================================
-- CHECK 4: Check pg_attribute for any security-related attributes
-- ============================================================================

SELECT 
    'View Attributes Check' AS check_type,
    c.relname AS view_name,
    COUNT(*) AS attribute_count,
    '✅ Normal attributes' AS status
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_attribute a ON a.attrelid = c.oid
WHERE n.nspname = 'public'
AND c.relkind = 'v'
AND c.relname IN ('quality_check_details', 'production_order_details')
AND a.attnum > 0
GROUP BY c.relname
ORDER BY c.relname;

-- ============================================================================
-- CHECK 5: Check if views depend on SECURITY DEFINER functions
-- ============================================================================

SELECT 
    'View Dependencies Check' AS check_type,
    c.relname AS view_name,
    p.proname AS function_name,
    CASE 
        WHEN p.prosecdef = true THEN '❌ Depends on SECURITY DEFINER function: ' || p.proname
        ELSE '✅ Normal function dependency: ' || p.proname
    END AS status
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_depend d ON d.refobjid = c.oid
JOIN pg_proc p ON p.oid = d.objid
WHERE n.nspname = 'public'
AND c.relkind = 'v'
AND c.relname IN ('quality_check_details', 'production_order_details')
AND p.prosecdef = true
ORDER BY c.relname, p.proname;

-- ============================================================================
-- CHECK 6: Summary Report
-- ============================================================================

DO $$
DECLARE
    view_record RECORD;
    option_text TEXT;
    has_issues BOOLEAN := false;
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'SUMMARY: Security Issues Found';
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
        
        -- Check owner
        IF view_record.owner = 'postgres' THEN
            RAISE NOTICE '  ⚠️  ISSUE: Owned by postgres (superuser)';
            has_issues := true;
        END IF;
        
        -- Check options
        IF view_record.options IS NOT NULL THEN
            FOREACH option_text IN ARRAY view_record.options LOOP
                IF option_text ILIKE '%security%' THEN
                    RAISE NOTICE '  ❌ ISSUE: Security property found: %', option_text;
                    has_issues := true;
                END IF;
            END LOOP;
        END IF;
    END LOOP;
    
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    IF has_issues THEN
        RAISE NOTICE '❌ ISSUES FOUND: Run FIX_SUPABASE_VIEW_ERRORS_NOW.sql to fix';
    ELSE
        RAISE NOTICE '✅ NO ISSUES FOUND: Views look clean';
        RAISE NOTICE '   If Supabase still shows errors, they may be cached.';
        RAISE NOTICE '   Wait a few minutes and refresh the Security Advisor page.';
    END IF;
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;



































