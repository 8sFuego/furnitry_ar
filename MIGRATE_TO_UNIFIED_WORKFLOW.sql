-- ============================================================================
-- DATA MIGRATION: OLD TABLES TO UNIFIED WORKFLOW TABLE
-- ============================================================================
-- This script migrates existing data from production_orders and quality_checks
-- tables to the new unified order_item_workflow table.
--
-- Run this AFTER creating the order_item_workflow table.
-- ============================================================================

-- ============================================================================
-- STEP 1: Migrate from production_orders to order_item_workflow
-- ============================================================================

INSERT INTO public.order_item_workflow (
    order_id,
    order_item_id,
    status,
    assigned_to,
    priority,
    production_started_at,
    production_completed_at,
    production_notes,
    created_at,
    updated_at
)
SELECT 
    po.order_id,
    po.order_item_id,
    CASE 
        WHEN po.status = 'pending' THEN 'approved'
        WHEN po.status = 'assigned' THEN 'approved'
        WHEN po.status = 'in_progress' THEN 'in_production'
        WHEN po.status = 'quality_check' THEN 'quality_check'
        WHEN po.status = 'completed' THEN 'quality_check' -- Should be in QC if completed
        WHEN po.status = 'on_hold' THEN 'on_hold'
        ELSE 'approved'
    END as status,
    po.assigned_to,
    po.priority,
    po.start_date,
    po.actual_completion_date,
    po.production_notes,
    po.created_at,
    po.updated_at
FROM public.production_orders po
WHERE NOT EXISTS (
    SELECT 1 FROM public.order_item_workflow wf
    WHERE wf.order_item_id = po.order_item_id
)
ON CONFLICT (order_item_id) DO NOTHING;

-- ============================================================================
-- STEP 2: Update workflow records with quality check data
-- ============================================================================

UPDATE public.order_item_workflow wf
SET 
    quality_controller_id = qc.quality_controller_id,
    qc_started_at = qc.check_date,
    qc_completed_at = CASE 
        WHEN qc.status IN ('approved', 'passed') THEN qc.updated_at
        ELSE NULL
    END,
    qc_notes = qc.notes,
    qc_defects = qc.defects,
    qc_images = qc.images,
    status = CASE 
        WHEN qc.status = 'approved' OR qc.status = 'passed' THEN 'qc_approved'
        WHEN qc.status = 'failed' THEN 'qc_failed'
        WHEN qc.status = 'in_progress' THEN 'quality_check'
        ELSE wf.status
    END,
    updated_at = GREATEST(wf.updated_at, qc.updated_at)
FROM public.quality_checks qc
WHERE wf.order_item_id = qc.order_item_id
AND qc.status IN ('approved', 'passed', 'failed', 'in_progress');

-- ============================================================================
-- STEP 3: Handle items that have quality_checks but no production_orders
-- ============================================================================

INSERT INTO public.order_item_workflow (
    order_id,
    order_item_id,
    status,
    quality_controller_id,
    qc_started_at,
    qc_completed_at,
    qc_notes,
    qc_defects,
    qc_images,
    created_at,
    updated_at
)
SELECT 
    qc.order_id,
    qc.order_item_id,
    CASE 
        WHEN qc.status = 'approved' OR qc.status = 'passed' THEN 'qc_approved'
        WHEN qc.status = 'failed' THEN 'qc_failed'
        WHEN qc.status = 'in_progress' THEN 'quality_check'
        ELSE 'quality_check'
    END as status,
    qc.quality_controller_id,
    qc.check_date,
    CASE 
        WHEN qc.status IN ('approved', 'passed') THEN qc.updated_at
        ELSE NULL
    END,
    qc.notes,
    qc.defects,
    qc.images,
    qc.created_at,
    qc.updated_at
FROM public.quality_checks qc
WHERE NOT EXISTS (
    SELECT 1 FROM public.order_item_workflow wf
    WHERE wf.order_item_id = qc.order_item_id
)
ON CONFLICT (order_item_id) DO NOTHING;

-- ============================================================================
-- STEP 4: Create workflow records for order items that don't have any
--         production_orders or quality_checks yet (pending approval)
-- ============================================================================

INSERT INTO public.order_item_workflow (
    order_id,
    order_item_id,
    status,
    created_at,
    updated_at
)
SELECT 
    oi.order_id,
    oi.id,
    CASE 
        WHEN o.status = 'pending_admin_approval' THEN 'pending_approval'
        WHEN o.requires_production = true THEN 'approved'
        WHEN o.requires_production = false THEN 'quality_check'
        ELSE 'pending_approval'
    END as status,
    oi.created_at,
    NOW()
FROM public.order_items oi
JOIN public.orders o ON oi.order_id = o.id
WHERE NOT EXISTS (
    SELECT 1 FROM public.order_item_workflow wf
    WHERE wf.order_item_id = oi.id
)
ON CONFLICT (order_item_id) DO NOTHING;

-- ============================================================================
-- STEP 5: Update orders.production_status based on workflow status
-- ============================================================================

-- Update production_status to reflect the aggregated workflow status
UPDATE public.orders o
SET production_status = CASE 
    WHEN EXISTS (
        SELECT 1 FROM public.order_item_workflow wf
        WHERE wf.order_id = o.id
        AND wf.status = 'in_production'
    ) THEN 'in_progress'
    
    WHEN EXISTS (
        SELECT 1 FROM public.order_item_workflow wf
        WHERE wf.order_id = o.id
        AND wf.status IN ('quality_check', 'qc_failed')
    ) THEN 'quality_check'
    
    WHEN EXISTS (
        SELECT 1 FROM public.order_item_workflow wf
        WHERE wf.order_id = o.id
        AND wf.status = 'qc_approved'
    ) AND NOT EXISTS (
        SELECT 1 FROM public.order_item_workflow wf
        WHERE wf.order_id = o.id
        AND wf.status NOT IN ('qc_approved', 'ready_to_ship', 'cancelled')
    ) THEN 'ready_for_delivery'
    
    WHEN EXISTS (
        SELECT 1 FROM public.order_item_workflow wf
        WHERE wf.order_id = o.id
        AND wf.status = 'approved'
    ) THEN 'pending'
    
    ELSE 'not_required'
END
WHERE EXISTS (
    SELECT 1 FROM public.order_item_workflow wf
    WHERE wf.order_id = o.id
);

-- ============================================================================
-- VERIFICATION QUERIES
-- ============================================================================

-- Check migration results
SELECT 
    'Total workflow records' as metric,
    COUNT(*) as count
FROM public.order_item_workflow
UNION ALL
SELECT 
    'Workflow records by status',
    COUNT(*)
FROM public.order_item_workflow
GROUP BY status
UNION ALL
SELECT 
    'Orders with workflow records',
    COUNT(DISTINCT order_id)
FROM public.order_item_workflow;

-- Compare counts
SELECT 
    'Old production_orders count' as source,
    COUNT(*) as count
FROM public.production_orders
UNION ALL
SELECT 
    'Old quality_checks count',
    COUNT(*)
FROM public.quality_checks
UNION ALL
SELECT 
    'New workflow records count',
    COUNT(*)
FROM public.order_item_workflow;

-- ============================================================================
-- MIGRATION COMPLETE
-- ============================================================================
-- After verifying the migration, you can:
-- 1. Test the application with the new unified table
-- 2. Once confirmed working, optionally drop old tables:
--    DROP TABLE IF EXISTS public.quality_checks CASCADE;
--    DROP TABLE IF EXISTS public.production_orders CASCADE;
-- ============================================================================


































