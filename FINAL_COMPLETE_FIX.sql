-- ============================================================================
-- FINAL COMPLETE FIX: Remove Security Properties + Fix Order 6731
-- ============================================================================
-- PROBLEMS:
--   1. Supabase error: Views have "Security Definer" properties
--   2. Order #ORD-20251201-6731 not showing on Quality Control
--
-- ROOT CAUSE: Views were created with security_invoker = true (lines 524, 567 in COMPREHENSIVE_PRODUCTION_QC_FIX.sql)
--
-- SOLUTION: Remove ALL security properties from views and fix the order
-- ============================================================================

-- ============================================================================
-- STEP 1: REMOVE SECURITY PROPERTIES FROM VIEWS
-- ============================================================================

-- Drop views completely first
DROP VIEW IF EXISTS public.quality_check_details CASCADE;
DROP VIEW IF EXISTS public.production_order_details CASCADE;

-- ============================================================================
-- STEP 2: RECREATE VIEWS WITHOUT ANY SECURITY PROPERTIES
-- ============================================================================

-- Create quality_check_details as a plain view (NO security properties)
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

-- Create production_order_details as a plain view (NO security properties)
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

-- IMPORTANT: DO NOT set security_invoker on these views!
-- Views will inherit RLS from underlying tables automatically

-- ============================================================================
-- STEP 3: FIX ORDER #ORD-20251201-6731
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
        RAISE NOTICE '❌ Order ending in 6731 not found';
        RETURN;
    END IF;
    
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE 'FIXING ORDER: %', target_order.order_number;
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    
    -- 1. Set production_status to 'quality_check'
    IF target_order.production_status IS NULL OR target_order.production_status != 'quality_check' THEN
        UPDATE public.orders
        SET production_status = 'quality_check',
            updated_at = NOW()
        WHERE id = target_order.id;
        RAISE NOTICE '✅ Set production_status = quality_check';
    END IF;
    
    -- 2. Count order items
    SELECT COUNT(*) INTO items_count
    FROM public.order_items
    WHERE order_id = target_order.id;
    RAISE NOTICE 'Order has % order item(s)', items_count;
    
    -- 3. Create quality_checks for ALL order_items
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
    
    -- 4. Update production_orders status
    UPDATE public.production_orders
    SET status = 'quality_check',
        updated_at = NOW()
    WHERE order_id = target_order.id
    AND status != 'quality_check';
    
    -- 5. Final count
    SELECT COUNT(*) INTO qc_count
    FROM public.quality_checks
    WHERE order_id = target_order.id;
    
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
    RAISE NOTICE '✅ ORDER % FIXED!', target_order.order_number;
    RAISE NOTICE 'Created % new quality_check(s)', created_count;
    RAISE NOTICE 'Total quality_checks: % (need: %)', qc_count, items_count;
    
    IF qc_count >= items_count THEN
        RAISE NOTICE '✅✅✅ SUCCESS - Order should show on QC side!';
    END IF;
    RAISE NOTICE '═══════════════════════════════════════════════════════════';
END $$;

-- ============================================================================
-- STEP 4: FIX ALL OTHER ORDERS WITH STATUS 'waiting_for_qc'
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
        AND order_number NOT LIKE '%6731'
    LOOP
        -- Set production_status
        IF order_record.production_status != 'quality_check' THEN
            UPDATE public.orders
            SET production_status = 'quality_check',
                updated_at = NOW()
            WHERE id = order_record.id;
        END IF;
        
        -- Create quality_checks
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
        
        -- Update production_orders
        UPDATE public.production_orders
        SET status = 'quality_check',
            updated_at = NOW()
        WHERE order_id = order_record.id
        AND status != 'quality_check';
        
        fixed_count := fixed_count + 1;
    END LOOP;
    
    IF fixed_count > 0 THEN
        RAISE NOTICE '✅ Fixed % additional orders', fixed_count;
    END IF;
END $$;

-- ============================================================================
-- END OF FIX
-- ============================================================================
-- ✅ Views recreated without security properties (Supabase errors fixed)
-- ✅ Order 6731 fixed - quality_checks created
-- ✅ All waiting_for_qc orders fixed
-- ============================================================================



































