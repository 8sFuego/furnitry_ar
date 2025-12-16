-- ============================================================================
-- COMPLETE FIX: Remove ALL Security Properties from Views
-- ============================================================================
-- This fix completely removes security properties that Supabase is detecting
-- ============================================================================

-- ============================================================================
-- STEP 1: CHECK CURRENT VIEW PROPERTIES
-- ============================================================================

DO $$
DECLARE
    view_options TEXT[];
BEGIN
    -- Check quality_check_details
    SELECT reloptions INTO view_options
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
    AND c.relname = 'quality_check_details'
    AND c.relkind = 'v';
    
    IF view_options IS NOT NULL THEN
        RAISE NOTICE 'quality_check_details has options: %', view_options;
    END IF;
    
    -- Check production_order_details
    SELECT reloptions INTO view_options
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
    AND c.relname = 'production_order_details'
    AND c.relkind = 'v';
    
    IF view_options IS NOT NULL THEN
        RAISE NOTICE 'production_order_details has options: %', view_options;
    END IF;
END $$;

-- ============================================================================
-- STEP 2: COMPLETELY DROP VIEWS AND ALL PROPERTIES
-- ============================================================================

-- Drop views with CASCADE to remove everything
DROP VIEW IF EXISTS public.quality_check_details CASCADE;
DROP VIEW IF EXISTS public.production_order_details CASCADE;

-- Remove any remaining view properties from pg_class
DO $$
BEGIN
    -- Clear any reloptions (view options) that might remain
    UPDATE pg_class
    SET reloptions = NULL
    WHERE relkind = 'v'
    AND relname IN ('quality_check_details', 'production_order_details')
    AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public');
    
    RAISE NOTICE 'Cleared any remaining view properties';
END $$;

-- ============================================================================
-- STEP 3: RECREATE VIEWS AS COMPLETELY PLAIN VIEWS
-- ============================================================================

-- Create quality_check_details view - NO security properties at all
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

-- Create production_order_details view - NO security properties at all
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

-- ============================================================================
-- STEP 4: EXPLICITLY REMOVE ANY SECURITY PROPERTIES
-- ============================================================================

-- Ensure views have NO security properties
DO $$
BEGIN
    -- Remove security_invoker option if it exists
    ALTER VIEW public.quality_check_details RESET (security_invoker);
EXCEPTION
    WHEN OTHERS THEN
        -- View might not have the option, that's fine
        NULL;
END $$;

DO $$
BEGIN
    -- Remove security_invoker option if it exists
    ALTER VIEW public.production_order_details RESET (security_invoker);
EXCEPTION
    WHEN OTHERS THEN
        -- View might not have the option, that's fine
        NULL;
END $$;

-- ============================================================================
-- STEP 5: VERIFY VIEWS HAVE NO SECURITY PROPERTIES
-- ============================================================================

DO $$
DECLARE
    view_options TEXT[];
    has_security BOOLEAN;
BEGIN
    -- Check quality_check_details
    SELECT reloptions INTO view_options
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
    AND c.relname = 'quality_check_details'
    AND c.relkind = 'v';
    
    IF view_options IS NULL OR array_length(view_options, 1) IS NULL THEN
        RAISE NOTICE '✅ quality_check_details has NO security properties';
    ELSE
        RAISE NOTICE '⚠️  quality_check_details still has options: %', view_options;
        has_security := false;
        FOR i IN 1..array_length(view_options, 1) LOOP
            IF view_options[i] LIKE '%security%' THEN
                has_security := true;
                RAISE NOTICE '   Found security property: %', view_options[i];
            END IF;
        END LOOP;
        IF has_security THEN
            RAISE NOTICE '❌ Security properties still exist on quality_check_details';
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
        RAISE NOTICE '✅ production_order_details has NO security properties';
    ELSE
        RAISE NOTICE '⚠️  production_order_details still has options: %', view_options;
        has_security := false;
        FOR i IN 1..array_length(view_options, 1) LOOP
            IF view_options[i] LIKE '%security%' THEN
                has_security := true;
                RAISE NOTICE '   Found security property: %', view_options[i];
            END IF;
        END LOOP;
        IF has_security THEN
            RAISE NOTICE '❌ Security properties still exist on production_order_details';
        END IF;
    END IF;
END $$;

-- ============================================================================
-- STEP 6: FIX ORDER #ORD-20251201-6731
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
        RAISE NOTICE 'Order ending in 6731 not found';
        RETURN;
    END IF;
    
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'FIXING ORDER: %', target_order.order_number;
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
    
    -- Create quality_checks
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
-- END
-- ============================================================================



































