-- ============================================================================
-- SIMPLIFIED PRODUCTION & QUALITY CONTROL WORKFLOW
-- ============================================================================
-- This migration creates a unified table structure that simplifies tracking
-- of orders through production and quality control processes.
--
-- The new structure replaces the complex multi-table approach with a single
-- unified table that tracks the entire workflow lifecycle.
-- ============================================================================

-- ============================================================================
-- 1. CREATE UNIFIED ORDER ITEM WORKFLOW TABLE
-- ============================================================================

-- This table replaces both production_orders and quality_checks tables
-- It tracks the entire lifecycle from admin approval to ready-to-ship
CREATE TABLE IF NOT EXISTS public.order_item_workflow (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    
    -- References
    order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
    order_item_id UUID NOT NULL REFERENCES public.order_items(id) ON DELETE CASCADE,
    
    -- Unified status tracking the entire workflow
    -- Status flow: pending_approval → approved → in_production → quality_check → qc_approved → ready_to_ship
    -- Special statuses: qc_failed (needs rework), on_hold (paused), cancelled
    status TEXT NOT NULL DEFAULT 'pending_approval' 
        CHECK (status IN (
            'pending_approval',    -- Waiting for admin approval
            'approved',            -- Admin approved, ready for production
            'in_production',       -- Production team working on it
            'quality_check',       -- Production done, needs QC
            'qc_approved',         -- QC passed, ready to ship
            'qc_failed',           -- QC failed, needs rework
            'on_hold',             -- Paused/hold
            'ready_to_ship',       -- All done, ready for shipping
            'cancelled'            -- Cancelled
        )),
    
    -- Assignment
    assigned_to UUID REFERENCES public.users(id) ON DELETE SET NULL, -- Production team member
    quality_controller_id UUID REFERENCES public.users(id) ON DELETE SET NULL, -- QC person
    
    -- Priority
    priority TEXT DEFAULT 'normal' CHECK (priority IN ('low', 'normal', 'high', 'urgent')),
    
    -- Production fields
    production_started_at TIMESTAMP WITH TIME ZONE,
    production_completed_at TIMESTAMP WITH TIME ZONE,
    production_notes TEXT,
    
    -- Quality control fields
    qc_started_at TIMESTAMP WITH TIME ZONE,
    qc_completed_at TIMESTAMP WITH TIME ZONE,
    qc_notes TEXT,
    qc_defects JSONB, -- Array of defect descriptions
    qc_images TEXT[], -- Array of quality check images
    
    -- Timestamps
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT TIMEZONE('utc'::text, NOW()),
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT TIMEZONE('utc'::text, NOW()),
    
    -- Constraints
    CONSTRAINT order_item_workflow_order_item_unique UNIQUE (order_item_id)
);

-- ============================================================================
-- 2. CREATE INDEXES FOR PERFORMANCE
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_order_item_workflow_order_id 
    ON public.order_item_workflow(order_id);
    
CREATE INDEX IF NOT EXISTS idx_order_item_workflow_order_item_id 
    ON public.order_item_workflow(order_item_id);
    
CREATE INDEX IF NOT EXISTS idx_order_item_workflow_status 
    ON public.order_item_workflow(status);
    
CREATE INDEX IF NOT EXISTS idx_order_item_workflow_assigned_to 
    ON public.order_item_workflow(assigned_to);
    
CREATE INDEX IF NOT EXISTS idx_order_item_workflow_quality_controller_id 
    ON public.order_item_workflow(quality_controller_id);

-- ============================================================================
-- 3. UPDATE MATERIAL REQUESTS TO REFERENCE NEW TABLE
-- ============================================================================

-- Update material_requests to reference order_item_workflow instead of production_orders
-- This section runs AFTER order_item_workflow table is created
-- Note: This migration will be handled in MIGRATE_TO_UNIFIED_WORKFLOW.sql
-- We just add the new column here for forward compatibility

DO $$ 
BEGIN
    -- Add new column for workflow reference (if it doesn't exist)
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'material_requests' 
        AND column_name = 'workflow_id'
    ) THEN
        ALTER TABLE public.material_requests 
        ADD COLUMN workflow_id UUID REFERENCES public.order_item_workflow(id) ON DELETE CASCADE;
    END IF;
    
    -- Note: We don't drop the old foreign key or migrate data here
    -- This is handled in MIGRATE_TO_UNIFIED_WORKFLOW.sql after workflow records are created
    -- This allows material_requests to work with both old and new systems during transition
END $$;

-- ============================================================================
-- 4. ROW LEVEL SECURITY (RLS) POLICIES
-- ============================================================================

ALTER TABLE public.order_item_workflow ENABLE ROW LEVEL SECURITY;

-- Helper function to check if user is admin (works with both role tables and users.role)
CREATE OR REPLACE FUNCTION public.is_admin(user_id UUID)
RETURNS BOOLEAN AS $$
BEGIN
    -- First check if admins table exists and user is in it
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'admins') THEN
        IF EXISTS (SELECT 1 FROM public.admins WHERE id = user_id) THEN
            RETURN TRUE;
        END IF;
    END IF;
    
    -- Fallback: check users.role field
    IF EXISTS (SELECT 1 FROM public.users WHERE id = user_id AND role IN ('admin', 'super_admin')) THEN
        RETURN TRUE;
    END IF;
    
    RETURN FALSE;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Helper function to check if user is production team (works with both approaches)
CREATE OR REPLACE FUNCTION public.is_production_team(user_id UUID)
RETURNS BOOLEAN AS $$
BEGIN
    -- First check if production_team table exists and user is in it
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'production_team') THEN
        IF EXISTS (SELECT 1 FROM public.production_team WHERE id = user_id) THEN
            RETURN TRUE;
        END IF;
    END IF;
    
    -- Fallback: check users.role field
    IF EXISTS (SELECT 1 FROM public.users WHERE id = user_id AND role = 'production_team') THEN
        RETURN TRUE;
    END IF;
    
    RETURN FALSE;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Helper function to check if user is quality controller (works with both approaches)
CREATE OR REPLACE FUNCTION public.is_quality_controller(user_id UUID)
RETURNS BOOLEAN AS $$
BEGIN
    -- First check if quality_controllers table exists and user is in it
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'quality_controllers') THEN
        IF EXISTS (SELECT 1 FROM public.quality_controllers WHERE id = user_id) THEN
            RETURN TRUE;
        END IF;
    END IF;
    
    -- Fallback: check users.role field
    IF EXISTS (SELECT 1 FROM public.users WHERE id = user_id AND role = 'quality_controller') THEN
        RETURN TRUE;
    END IF;
    
    RETURN FALSE;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Admins can view and update all workflow records
CREATE POLICY "Admins can view all workflow records"
    ON public.order_item_workflow FOR SELECT
    USING (public.is_admin(auth.uid()));

CREATE POLICY "Admins can update all workflow records"
    ON public.order_item_workflow FOR UPDATE
    USING (public.is_admin(auth.uid()));

CREATE POLICY "Admins can insert workflow records"
    ON public.order_item_workflow FOR INSERT
    WITH CHECK (public.is_admin(auth.uid()));

-- Production team can view and update assigned workflow records
CREATE POLICY "Production team can view assigned workflow records"
    ON public.order_item_workflow FOR SELECT
    USING (
        assigned_to = auth.uid()
        OR status IN ('approved', 'in_production', 'quality_check')
        OR public.is_admin(auth.uid())
        OR public.is_production_team(auth.uid())
    );

CREATE POLICY "Production team can update assigned workflow records"
    ON public.order_item_workflow FOR UPDATE
    USING (
        assigned_to = auth.uid()
        OR (status IN ('approved', 'in_production') AND public.is_production_team(auth.uid()))
        OR public.is_admin(auth.uid())
    );

-- Quality controllers can view and update QC workflow records
CREATE POLICY "Quality controllers can view QC workflow records"
    ON public.order_item_workflow FOR SELECT
    USING (
        status IN ('quality_check', 'qc_approved', 'qc_failed')
        OR quality_controller_id = auth.uid()
        OR public.is_admin(auth.uid())
        OR public.is_quality_controller(auth.uid())
    );

CREATE POLICY "Quality controllers can update QC workflow records"
    ON public.order_item_workflow FOR UPDATE
    USING (
        status IN ('quality_check', 'qc_failed')
        OR quality_controller_id = auth.uid()
        OR public.is_quality_controller(auth.uid())
        OR public.is_admin(auth.uid())
    );

-- ============================================================================
-- 5. TRIGGERS
-- ============================================================================

-- Update updated_at timestamp trigger
CREATE TRIGGER update_order_item_workflow_updated_at
    BEFORE UPDATE ON public.order_item_workflow
    FOR EACH ROW 
    EXECUTE FUNCTION public.handle_updated_at();

-- ============================================================================
-- 6. HELPER FUNCTIONS
-- ============================================================================

-- Function to automatically create workflow records when order is approved
CREATE OR REPLACE FUNCTION public.create_workflow_on_order_approval()
RETURNS TRIGGER AS $$
BEGIN
    -- Only create workflow records when order status changes to approved states
    IF NEW.status IN ('waiting_for_production', 'in_production', 'waiting_for_qc') 
       AND (OLD.status IS NULL OR OLD.status = 'pending_admin_approval') THEN
        
        -- Create workflow records for all order items
        INSERT INTO public.order_item_workflow (order_id, order_item_id, status)
        SELECT 
            NEW.id,
            oi.id,
            CASE 
                WHEN NEW.requires_production = true THEN 'approved'
                WHEN NEW.requires_production = false THEN 'quality_check'
                ELSE 'approved'
            END
        FROM public.order_items oi
        WHERE oi.order_id = NEW.id
        AND NOT EXISTS (
            SELECT 1 FROM public.order_item_workflow wf
            WHERE wf.order_item_id = oi.id
        );
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create trigger for automatic workflow creation
DROP TRIGGER IF EXISTS trigger_create_workflow_on_order_approval ON public.orders;
CREATE TRIGGER trigger_create_workflow_on_order_approval
    AFTER UPDATE OF status ON public.orders
    FOR EACH ROW
    EXECUTE FUNCTION public.create_workflow_on_order_approval();

-- ============================================================================
-- 7. VIEWS FOR EASIER QUERYING
-- ============================================================================

-- View for production team to see their assigned items
CREATE OR REPLACE VIEW public.production_workflow_view AS
SELECT 
    wf.*,
    o.order_number,
    o.customer_id,
    oi.furniture_name,
    oi.quantity,
    oi.furniture_price,
    u.full_name as customer_name,
    u.email as customer_email
FROM public.order_item_workflow wf
JOIN public.orders o ON wf.order_id = o.id
JOIN public.order_items oi ON wf.order_item_id = oi.id
LEFT JOIN public.users u ON o.customer_id = u.id
WHERE wf.status IN ('approved', 'in_production', 'quality_check');

-- View for quality controllers to see items needing QC
CREATE OR REPLACE VIEW public.qc_workflow_view AS
SELECT 
    wf.*,
    o.order_number,
    o.customer_id,
    oi.furniture_name,
    oi.quantity,
    oi.furniture_price,
    u.full_name as customer_name,
    u.email as customer_email
FROM public.order_item_workflow wf
JOIN public.orders o ON wf.order_id = o.id
JOIN public.order_items oi ON wf.order_item_id = oi.id
LEFT JOIN public.users u ON o.customer_id = u.id
WHERE wf.status IN ('quality_check', 'qc_failed');

-- ============================================================================
-- 8. MIGRATION NOTES
-- ============================================================================
-- 
-- IMPORTANT: After running this migration, you need to:
-- 
-- 1. Migrate existing data from production_orders and quality_checks tables:
--    Run the data migration script: MIGRATE_TO_UNIFIED_WORKFLOW.sql
--
-- 2. Update application code to use order_item_workflow table instead of
--    production_orders and quality_checks tables
--
-- 3. After verifying everything works, you can optionally drop the old tables:
--    DROP TABLE IF EXISTS public.quality_checks;
--    DROP TABLE IF EXISTS public.production_orders;
--
-- ============================================================================

