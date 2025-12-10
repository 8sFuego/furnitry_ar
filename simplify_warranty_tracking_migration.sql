-- ============================================================================
-- Simplify Warranty Tracking: Remove warranty_claim_id from workflow tables
-- ============================================================================
-- This migration removes warranty_claim_id foreign keys from tables that
-- cause duplicate key conflicts. We'll use order_id + order_item_id to query
-- warranty_claims when needed instead.
-- ============================================================================

-- ============================================================================
-- 1. DROP TRIGGERS THAT DEPEND ON WARRANTY_CLAIM_ID COLUMNS
-- ============================================================================
-- Must drop triggers first before dropping columns they depend on

-- Drop trigger on production_orders that checks warranty_claim_id
DROP TRIGGER IF EXISTS create_warranty_qc_on_repair_complete ON public.production_orders;

-- Drop trigger on quality_checks that checks warranty_claim_id
DROP TRIGGER IF EXISTS create_return_delivery_on_qc_approval ON public.quality_checks;

-- Note: Keep trigger on delivery_assignments (create_repair_workflow_on_pickup)
-- because delivery_assignments keeps warranty_claim_id

-- ============================================================================
-- 2. REMOVE WARRANTY_CLAIM_ID FROM ORDER_ITEM_WORKFLOW
-- ============================================================================
-- This causes duplicate key errors because order_item_id has UNIQUE constraint
-- and we're trying to update existing workflows with warranty_claim_id

ALTER TABLE public.order_item_workflow 
DROP COLUMN IF EXISTS warranty_claim_id;

-- ============================================================================
-- 3. REMOVE WARRANTY_CLAIM_ID FROM PRODUCTION_ORDERS
-- ============================================================================
-- We'll query warranty_claims by order_id + order_item_id when needed

ALTER TABLE public.production_orders 
DROP COLUMN IF EXISTS warranty_claim_id;

-- ============================================================================
-- 4. REMOVE WARRANTY_CLAIM_ID FROM QUALITY_CHECKS
-- ============================================================================
-- We'll query warranty_claims by order_id + order_item_id when needed

ALTER TABLE public.quality_checks 
DROP COLUMN IF EXISTS warranty_claim_id;

-- ============================================================================
-- 5. KEEP WARRANTY_CLAIM_ID IN DELIVERY_ASSIGNMENTS
-- ============================================================================
-- This is working correctly and doesn't cause conflicts
-- No change needed - delivery_assignments keeps warranty_claim_id

-- ============================================================================
-- 6. ADD INDEX FOR PERFORMANCE
-- ============================================================================
-- Index to speed up warranty claim lookups by order_id + order_item_id

CREATE INDEX IF NOT EXISTS idx_warranty_claims_order_item_status 
ON public.warranty_claims(order_id, order_item_id, status);

-- ============================================================================
-- 7. UPDATE TRIGGER FUNCTIONS (Remove warranty_claim_id references)
-- ============================================================================

-- Update create_warranty_repair_workflow trigger function
CREATE OR REPLACE FUNCTION public.create_warranty_repair_workflow()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    claim_record RECORD;
    existing_workflow_id UUID;
BEGIN
    -- Only proceed if pickup is complete and this is a warranty claim
    IF NEW.status = 'picked_up' 
       AND NEW.warranty_claim_id IS NOT NULL
       AND (OLD.status IS NULL OR OLD.status != 'picked_up')
    THEN
        -- Get warranty claim details
        SELECT 
            wc.order_id,
            wc.order_item_id,
            wc.id as claim_id
        INTO claim_record
        FROM public.warranty_claims wc
        WHERE wc.id = NEW.warranty_claim_id;
        
        IF claim_record.order_id IS NOT NULL AND claim_record.order_item_id IS NOT NULL THEN
            -- Update existing workflow (don't try to insert - causes duplicate key error)
            -- Use ON CONFLICT to handle existing workflow
            UPDATE public.order_item_workflow
            SET
                status = 'approved', -- Ready for production
                priority = 'high', -- Warranty repairs are high priority
                updated_at = NOW()
            WHERE order_item_id = claim_record.order_item_id;
            
            -- Get workflow ID for production_order creation
            SELECT id INTO existing_workflow_id
            FROM public.order_item_workflow
            WHERE order_item_id = claim_record.order_item_id;
            
            IF existing_workflow_id IS NOT NULL THEN
                -- Check if production_order already exists
                IF NOT EXISTS (
                    SELECT 1 FROM public.production_orders
                    WHERE order_item_id = claim_record.order_item_id
                    AND order_id = claim_record.order_id
                ) THEN
                    -- Create production_order for warranty repair (no warranty_claim_id)
                    INSERT INTO public.production_orders (
                        order_id,
                        order_item_id,
                        status,
                        priority,
                        created_at,
                        updated_at
                    ) VALUES (
                        claim_record.order_id,
                        claim_record.order_item_id,
                        'pending',
                        'high',
                        NOW(),
                        NOW()
                    );
                END IF;
                
                -- Update warranty claim status
                UPDATE public.warranty_claims
                SET 
                    status = 'in_progress',
                    updated_at = NOW()
                WHERE id = claim_record.claim_id;
            END IF;
        END IF;
    END IF;
    
    RETURN NEW;
END;
$$;

-- Update create_warranty_qc trigger function
CREATE OR REPLACE FUNCTION public.create_warranty_qc()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    claim_record RECORD;
BEGIN
    -- Only proceed if production is complete
    -- Check if this is a warranty repair by querying warranty_claims
    IF NEW.status = 'completed' 
       AND (OLD.status IS NULL OR OLD.status != 'completed')
    THEN
        -- Get warranty claim by order_id + order_item_id
        SELECT 
            wc.id as claim_id,
            wc.order_id,
            wc.order_item_id
        INTO claim_record
        FROM public.warranty_claims wc
        WHERE wc.order_id = NEW.order_id
        AND wc.order_item_id = NEW.order_item_id
        AND wc.status IN ('approved', 'in_progress')
        ORDER BY wc.created_at DESC
        LIMIT 1;
        
        IF claim_record.claim_id IS NOT NULL THEN
            -- This is a warranty repair - update workflow status to quality_check
            UPDATE public.order_item_workflow
            SET
                status = 'quality_check',
                production_completed_at = NOW(),
                updated_at = NOW()
            WHERE order_item_id = claim_record.order_item_id;
            
            -- Create quality check (no warranty_claim_id stored)
            IF NOT EXISTS (
                SELECT 1 FROM public.quality_checks
                WHERE order_item_id = claim_record.order_item_id
                AND order_id = claim_record.order_id
            ) THEN
                INSERT INTO public.quality_checks (
                    order_id,
                    order_item_id,
                    status,
                    created_at,
                    updated_at
                ) VALUES (
                    claim_record.order_id,
                    claim_record.order_item_id,
                    'pending',
                    NOW(),
                    NOW()
                );
            END IF;
        END IF;
    END IF;
    
    RETURN NEW;
END;
$$;

-- Update create_warranty_return_delivery trigger function
CREATE OR REPLACE FUNCTION public.create_warranty_return_delivery()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    claim_record RECORD;
BEGIN
    -- Only proceed if QC is approved
    -- Check if this is a warranty repair by querying warranty_claims
    IF NEW.status IN ('approved', 'passed')
       AND (OLD.status IS NULL OR OLD.status NOT IN ('approved', 'passed'))
    THEN
        -- Get warranty claim by order_id + order_item_id
        SELECT 
            wc.id as claim_id,
            wc.order_id,
            wc.order_item_id,
            o.shipping_address
        INTO claim_record
        FROM public.warranty_claims wc
        JOIN public.orders o ON o.id = wc.order_id
        WHERE wc.order_id = NEW.order_id
        AND wc.order_item_id = NEW.order_item_id
        AND wc.status IN ('approved', 'in_progress')
        ORDER BY wc.created_at DESC
        LIMIT 1;
        
        IF claim_record.claim_id IS NOT NULL THEN
            -- This is a warranty repair - update workflow status to ready_to_ship
            UPDATE public.order_item_workflow
            SET
                status = 'ready_to_ship',
                qc_completed_at = NOW(),
                updated_at = NOW()
            WHERE order_item_id = claim_record.order_item_id;
            
            -- Check if return delivery assignment already exists
            IF NOT EXISTS (
                SELECT 1 FROM public.delivery_assignments
                WHERE warranty_claim_id = claim_record.claim_id
                AND shipping_method = 'warranty_return'
                AND status IN ('assigned', 'picked_up', 'in_transit', 'out_for_delivery')
            ) THEN
                -- Create return delivery assignment
                INSERT INTO public.delivery_assignments (
                    order_id,
                    warranty_claim_id,
                    shipping_address,
                    shipping_method,
                    status,
                    assigned_at,
                    shipping_cost
                ) VALUES (
                    claim_record.order_id,
                    claim_record.claim_id,
                    COALESCE(claim_record.shipping_address, '{}'::jsonb),
                    'warranty_return',
                    'assigned',
                    NOW(),
                    0
                );
            END IF;
        END IF;
    END IF;
    
    RETURN NEW;
END;
$$;

-- ============================================================================
-- 8. RECREATE TRIGGERS WITH UPDATED LOGIC
-- ============================================================================

-- Recreate trigger on production_orders (no warranty_claim_id check in WHEN clause)
-- The function will query warranty_claims by order_id + order_item_id
DROP TRIGGER IF EXISTS create_warranty_qc_on_repair_complete ON public.production_orders;
CREATE TRIGGER create_warranty_qc_on_repair_complete
    AFTER UPDATE OF status ON public.production_orders
    FOR EACH ROW
    WHEN (NEW.status = 'completed' AND (OLD.status IS NULL OR OLD.status != 'completed'))
    EXECUTE FUNCTION public.create_warranty_qc();

-- Recreate trigger on quality_checks (no warranty_claim_id check in WHEN clause)
-- The function will query warranty_claims by order_id + order_item_id
DROP TRIGGER IF EXISTS create_return_delivery_on_qc_approval ON public.quality_checks;
CREATE TRIGGER create_return_delivery_on_qc_approval
    AFTER UPDATE OF status ON public.quality_checks
    FOR EACH ROW
    WHEN (NEW.status IN ('approved', 'passed') AND (OLD.status IS NULL OR OLD.status NOT IN ('approved', 'passed')))
    EXECUTE FUNCTION public.create_warranty_return_delivery();

-- Note: The trigger on delivery_assignments (create_repair_workflow_on_pickup) 
-- remains unchanged because delivery_assignments keeps warranty_claim_id

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

-- VERIFICATION QUERIES:
-- 1. Check that warranty_claim_id columns are removed:
--    SELECT column_name FROM information_schema.columns 
--    WHERE table_name = 'order_item_workflow' AND column_name = 'warranty_claim_id';
--    (Should return 0 rows)
--
-- 2. Check that index exists:
--    SELECT indexname FROM pg_indexes 
--    WHERE indexname = 'idx_warranty_claims_order_item_status';
--    (Should return 1 row)
--
-- 3. Test warranty claim lookup:
--    SELECT * FROM warranty_claims 
--    WHERE order_id = 'YOUR_ORDER_ID' 
--    AND order_item_id = 'YOUR_ORDER_ITEM_ID' 
--    AND status IN ('approved', 'in_progress');

