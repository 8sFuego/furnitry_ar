-- ============================================================================
-- Fix: Warranty Workflow Duplicate Key Error
-- ============================================================================
-- This migration fixes the duplicate key error when updating warranty pickup
-- status. The order_item_workflow table has a UNIQUE constraint on order_item_id,
-- so we need to UPDATE existing workflows instead of creating duplicates.
-- ============================================================================

-- ============================================================================
-- 1. UPDATE WARRANTY REPAIR WORKFLOW TRIGGER FUNCTION
-- ============================================================================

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
            -- Create or update order_item_workflow for warranty repair
            -- Note: order_item_workflow has UNIQUE constraint on order_item_id
            -- So we use ON CONFLICT to update existing workflow instead of creating duplicate
            INSERT INTO public.order_item_workflow (
                order_id,
                order_item_id,
                warranty_claim_id,
                status,
                priority,
                created_at,
                updated_at
            ) VALUES (
                claim_record.order_id,
                claim_record.order_item_id,
                claim_record.claim_id,
                'approved', -- Ready for production
                'high', -- Warranty repairs are high priority
                NOW(),
                NOW()
            )
            ON CONFLICT (order_item_id) 
            DO UPDATE SET
                warranty_claim_id = claim_record.claim_id,
                status = 'approved',
                priority = 'high',
                updated_at = NOW();
            
            -- Get workflow ID for production_order creation
            SELECT id INTO existing_workflow_id
            FROM public.order_item_workflow
            WHERE order_item_id = claim_record.order_item_id;
            
            IF existing_workflow_id IS NOT NULL THEN
                -- Check if production_order already exists
                IF NOT EXISTS (
                    SELECT 1 FROM public.production_orders
                    WHERE order_item_id = claim_record.order_item_id
                    AND warranty_claim_id = claim_record.claim_id
                ) THEN
                    -- Create production_order for warranty repair
                    INSERT INTO public.production_orders (
                        order_id,
                        order_item_id,
                        warranty_claim_id,
                        status,
                        priority,
                        created_at,
                        updated_at
                    ) VALUES (
                        claim_record.order_id,
                        claim_record.order_item_id,
                        claim_record.claim_id,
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

-- ============================================================================
-- 2. VERIFY TRIGGER EXISTS
-- ============================================================================
-- The trigger should already exist, but we'll ensure it's using the updated function
-- No need to recreate the trigger, just the function is updated

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

-- TESTING:
-- To verify this works:
-- 1. Create a warranty claim and approve it (creates pickup assignment)
-- 2. Assign driver to pickup
-- 3. Driver marks pickup as 'picked_up'
-- 4. Check that workflow is updated (not duplicated)
-- SELECT * FROM order_item_workflow WHERE warranty_claim_id = 'YOUR_CLAIM_ID';
-- SELECT * FROM production_orders WHERE warranty_claim_id = 'YOUR_CLAIM_ID';




























