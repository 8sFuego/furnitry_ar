-- ============================================================================
-- Warranty Workflow Integration Migration
-- Adds warranty_claim_id foreign keys to link warranty claims with workflows
-- ============================================================================

-- ============================================================================
-- 1. ADD WARRANTY_CLAIM_ID FOREIGN KEYS
-- ============================================================================

-- Add warranty_claim_id to delivery_assignments (for pickup and return deliveries)
ALTER TABLE public.delivery_assignments 
ADD COLUMN IF NOT EXISTS warranty_claim_id UUID REFERENCES public.warranty_claims(id) ON DELETE SET NULL;

-- Add warranty_claim_id to order_item_workflow (for warranty repair workflows)
ALTER TABLE public.order_item_workflow 
ADD COLUMN IF NOT EXISTS warranty_claim_id UUID REFERENCES public.warranty_claims(id) ON DELETE SET NULL;

-- Add warranty_claim_id to production_orders (for warranty repair tracking)
ALTER TABLE public.production_orders 
ADD COLUMN IF NOT EXISTS warranty_claim_id UUID REFERENCES public.warranty_claims(id) ON DELETE SET NULL;

-- Add warranty_claim_id to quality_checks (for warranty repair QC)
ALTER TABLE public.quality_checks 
ADD COLUMN IF NOT EXISTS warranty_claim_id UUID REFERENCES public.warranty_claims(id) ON DELETE SET NULL;

-- ============================================================================
-- 2. CREATE INDEXES FOR PERFORMANCE
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_delivery_assignments_warranty_claim_id 
    ON public.delivery_assignments(warranty_claim_id);

CREATE INDEX IF NOT EXISTS idx_order_item_workflow_warranty_claim_id 
    ON public.order_item_workflow(warranty_claim_id);

CREATE INDEX IF NOT EXISTS idx_production_orders_warranty_claim_id 
    ON public.production_orders(warranty_claim_id);

CREATE INDEX IF NOT EXISTS idx_quality_checks_warranty_claim_id 
    ON public.quality_checks(warranty_claim_id);

-- ============================================================================
-- 3. UPDATE RLS POLICIES (if needed)
-- ============================================================================
-- Note: RLS policies should already allow access via order_id/order_item_id
-- The warranty_claim_id is just for filtering and linkage
-- No additional RLS policies needed as warranty_claim_id is nullable

-- ============================================================================
-- 4. TRIGGER FUNCTIONS FOR AUTOMATED WORKFLOW
-- ============================================================================

-- Function: Create pickup delivery assignment when warranty claim is approved for repair
CREATE OR REPLACE FUNCTION public.create_warranty_pickup_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    claim_order_id UUID;
    claim_order_item_id UUID;
    claim_customer_id UUID;
    order_shipping_address JSONB;
BEGIN
    -- Only proceed if claim is approved and resolution type is repair or replacement
    IF NEW.status = 'approved' 
       AND (NEW.resolution_type = 'repair' OR NEW.resolution_type = 'replacement')
       AND (OLD.status IS NULL OR OLD.status != 'approved')
    THEN
        -- Get order and customer information from warranty claim
        SELECT 
            wc.order_id,
            wc.order_item_id,
            wc.customer_id,
            o.shipping_address
        INTO 
            claim_order_id,
            claim_order_item_id,
            claim_customer_id,
            order_shipping_address
        FROM public.warranty_claims wc
        JOIN public.orders o ON o.id = wc.order_id
        WHERE wc.id = NEW.id;
        
        -- Check if pickup assignment already exists
        IF NOT EXISTS (
            SELECT 1 FROM public.delivery_assignments
            WHERE warranty_claim_id = NEW.id
            AND status IN ('assigned', 'picked_up', 'in_transit', 'out_for_delivery')
        ) THEN
            -- Create pickup delivery assignment
            INSERT INTO public.delivery_assignments (
                order_id,
                warranty_claim_id,
                shipping_address,
                shipping_method,
                status,
                assigned_at
            ) VALUES (
                claim_order_id,
                NEW.id,
                COALESCE(order_shipping_address, '{}'::jsonb),
                'warranty_pickup',
                'assigned',
                NOW()
            );
        END IF;
    END IF;
    
    RETURN NEW;
END;
$$;

-- Function: Create production workflow when warranty pickup is complete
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
            -- Check if workflow already exists for this order_item_id
            SELECT id INTO existing_workflow_id
            FROM public.order_item_workflow
            WHERE order_item_id = claim_record.order_item_id
            AND warranty_claim_id = claim_record.claim_id;
            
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
                updated_at = NOW()
            WHERE order_item_workflow.order_item_id = claim_record.order_item_id;
            
            -- Set existing_workflow_id for production_order creation
            SELECT id INTO existing_workflow_id
            FROM public.order_item_workflow
            WHERE order_item_id = claim_record.order_item_id;
            
            IF existing_workflow_id IS NOT NULL THEN
                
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

-- Function: Create quality check when warranty repair production is complete
CREATE OR REPLACE FUNCTION public.create_warranty_qc()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    claim_record RECORD;
    existing_qc_id UUID;
BEGIN
    -- Only proceed if production is complete and this is a warranty repair
    IF NEW.status = 'completed' 
       AND NEW.warranty_claim_id IS NOT NULL
       AND (OLD.status IS NULL OR OLD.status != 'completed')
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
            -- Check if QC already exists
            SELECT id INTO existing_qc_id
            FROM public.quality_checks
            WHERE order_item_id = claim_record.order_item_id
            AND warranty_claim_id = claim_record.claim_id;
            
            IF existing_qc_id IS NULL THEN
                -- Update workflow status to quality_check
                UPDATE public.order_item_workflow
                SET 
                    status = 'quality_check',
                    production_completed_at = NOW(),
                    updated_at = NOW()
                WHERE order_item_id = claim_record.order_item_id
                AND warranty_claim_id = claim_record.claim_id;
                
                -- Create quality check for warranty repair
                INSERT INTO public.quality_checks (
                    order_id,
                    order_item_id,
                    warranty_claim_id,
                    status,
                    created_at,
                    updated_at
                ) VALUES (
                    claim_record.order_id,
                    claim_record.order_item_id,
                    claim_record.claim_id,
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

-- Function: Create return delivery assignment when warranty QC is approved
CREATE OR REPLACE FUNCTION public.create_warranty_return_delivery()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    claim_record RECORD;
    order_shipping_address JSONB;
    existing_return_assignment_id UUID;
BEGIN
    -- Only proceed if QC is approved and this is a warranty repair
    IF NEW.status = 'approved' 
       AND NEW.warranty_claim_id IS NOT NULL
       AND (OLD.status IS NULL OR OLD.status != 'approved')
    THEN
        -- Get warranty claim and order details
        SELECT 
            wc.order_id,
            wc.order_item_id,
            wc.id as claim_id,
            o.shipping_address
        INTO claim_record
        FROM public.warranty_claims wc
        JOIN public.orders o ON o.id = wc.order_id
        WHERE wc.id = NEW.warranty_claim_id;
        
        IF claim_record.order_id IS NOT NULL THEN
            -- Check if return delivery assignment already exists
            SELECT id INTO existing_return_assignment_id
            FROM public.delivery_assignments
            WHERE warranty_claim_id = claim_record.claim_id
            AND shipping_method = 'warranty_return'
            AND status NOT IN ('delivered', 'completed', 'cancelled');
            
            IF existing_return_assignment_id IS NULL THEN
                -- Update workflow status to ready_to_ship
                UPDATE public.order_item_workflow
                SET 
                    status = 'ready_to_ship',
                    qc_completed_at = NOW(),
                    updated_at = NOW()
                WHERE order_item_id = claim_record.order_item_id
                AND warranty_claim_id = claim_record.claim_id;
                
                -- Create return delivery assignment
                INSERT INTO public.delivery_assignments (
                    order_id,
                    warranty_claim_id,
                    shipping_address,
                    shipping_method,
                    status,
                    assigned_at
                ) VALUES (
                    claim_record.order_id,
                    claim_record.claim_id,
                    COALESCE(claim_record.shipping_address, '{}'::jsonb),
                    'warranty_return',
                    'assigned',
                    NOW()
                );
            END IF;
        END IF;
    END IF;
    
    RETURN NEW;
END;
$$;

-- Function: Resolve warranty claim when return delivery is complete
CREATE OR REPLACE FUNCTION public.resolve_warranty_claim()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- Only proceed if delivery is complete and this is a warranty return
    IF NEW.status = 'delivered' 
       AND NEW.warranty_claim_id IS NOT NULL
       AND (OLD.status IS NULL OR OLD.status != 'delivered')
       AND NEW.shipping_method = 'warranty_return'
    THEN
        -- Update warranty claim as resolved
        UPDATE public.warranty_claims
        SET 
            status = 'resolved',
            resolved_at = NOW(),
            updated_at = NOW()
        WHERE id = NEW.warranty_claim_id
        AND status != 'resolved';
    END IF;
    
    RETURN NEW;
END;
$$;

-- ============================================================================
-- 5. CREATE TRIGGERS
-- ============================================================================

-- Trigger: Auto-create pickup assignment when claim approved
DROP TRIGGER IF EXISTS create_pickup_assignment_on_claim_approval ON public.warranty_claims;
CREATE TRIGGER create_pickup_assignment_on_claim_approval
    AFTER UPDATE OF status, resolution_type ON public.warranty_claims
    FOR EACH ROW
    WHEN (NEW.status = 'approved' AND (NEW.resolution_type = 'repair' OR NEW.resolution_type = 'replacement'))
    EXECUTE FUNCTION public.create_warranty_pickup_assignment();

-- Trigger: Auto-create production workflow when pickup complete
DROP TRIGGER IF EXISTS create_repair_workflow_on_pickup ON public.delivery_assignments;
CREATE TRIGGER create_repair_workflow_on_pickup
    AFTER UPDATE OF status ON public.delivery_assignments
    FOR EACH ROW
    WHEN (NEW.status = 'picked_up' AND NEW.warranty_claim_id IS NOT NULL)
    EXECUTE FUNCTION public.create_warranty_repair_workflow();

-- Trigger: Auto-create QC when repair production complete
DROP TRIGGER IF EXISTS create_warranty_qc_on_repair_complete ON public.production_orders;
CREATE TRIGGER create_warranty_qc_on_repair_complete
    AFTER UPDATE OF status ON public.production_orders
    FOR EACH ROW
    WHEN (NEW.status = 'completed' AND NEW.warranty_claim_id IS NOT NULL)
    EXECUTE FUNCTION public.create_warranty_qc();

-- Trigger: Auto-create return delivery when QC approved
DROP TRIGGER IF EXISTS create_return_delivery_on_qc_approval ON public.quality_checks;
CREATE TRIGGER create_return_delivery_on_qc_approval
    AFTER UPDATE OF status ON public.quality_checks
    FOR EACH ROW
    WHEN (NEW.status = 'approved' AND NEW.warranty_claim_id IS NOT NULL)
    EXECUTE FUNCTION public.create_warranty_return_delivery();

-- Trigger: Auto-resolve claim when return delivered
DROP TRIGGER IF EXISTS resolve_claim_on_return_delivery ON public.delivery_assignments;
CREATE TRIGGER resolve_claim_on_return_delivery
    AFTER UPDATE OF status ON public.delivery_assignments
    FOR EACH ROW
    WHEN (NEW.status = 'delivered' AND NEW.warranty_claim_id IS NOT NULL AND NEW.shipping_method = 'warranty_return')
    EXECUTE FUNCTION public.resolve_warranty_claim();

-- ============================================================================
-- 6. GRANT PERMISSIONS
-- ============================================================================

GRANT EXECUTE ON FUNCTION public.create_warranty_pickup_assignment() TO authenticated;
GRANT EXECUTE ON FUNCTION public.create_warranty_repair_workflow() TO authenticated;
GRANT EXECUTE ON FUNCTION public.create_warranty_qc() TO authenticated;
GRANT EXECUTE ON FUNCTION public.create_warranty_return_delivery() TO authenticated;
GRANT EXECUTE ON FUNCTION public.resolve_warranty_claim() TO authenticated;

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

