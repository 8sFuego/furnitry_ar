-- ============================================================================
-- CONSOLIDATED DELIVERY ASSIGNMENTS TABLE
-- ============================================================================
-- This migration creates a new consolidated delivery_assignments table
-- that combines shipping and delivery functionality into one table.
-- This simplifies the delivery driver workflow and fixes RLS issues.
--
-- IMPORTANT: This table uses the unified 'users' table with a 'role' column.
-- The driver_id references public.users(id) where role = 'delivery_driver'.
-- Admins are identified by role IN ('admin', 'super_admin') in the users table.
-- ============================================================================

-- Drop existing delivery_assignments table if it exists (will recreate)
-- Note: This will delete existing data - back up first if needed!
DROP TABLE IF EXISTS public.delivery_assignments CASCADE;

-- Create new consolidated delivery_assignments table
CREATE TABLE IF NOT EXISTS public.delivery_assignments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    order_id UUID REFERENCES public.orders(id) ON DELETE CASCADE NOT NULL,
    driver_id UUID REFERENCES public.users(id) ON DELETE SET NULL,
    
    -- Shipping information
    shipping_method TEXT DEFAULT 'standard', -- 'standard', 'express', 'overnight'
    carrier TEXT, -- Shipping company name
    tracking_number TEXT UNIQUE,
    shipping_address JSONB NOT NULL,
    shipping_cost DECIMAL(10, 2) DEFAULT 0 CHECK (shipping_cost >= 0),
    
    -- Delivery status
    status TEXT DEFAULT 'assigned' CHECK (status IN (
        'assigned',
        'picked_up',
        'in_transit',
        'out_for_delivery',
        'delivered',
        'completed',
        'failed',
        'cancelled'
    )),
    
    -- Timestamps
    assigned_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    picked_up_at TIMESTAMP WITH TIME ZONE,
    shipped_at TIMESTAMP WITH TIME ZONE,
    estimated_delivery_date DATE,
    delivery_date DATE,
    delivery_time_slot TEXT, -- 'morning', 'afternoon', 'evening'
    delivered_at TIMESTAMP WITH TIME ZONE,
    
    -- Delivery details
    delivery_notes TEXT,
    admin_notes TEXT,
    proof_of_delivery JSONB, -- {signature_url, photo_urls[], notes, delivered_to, submitted_at}
    
    -- Metadata
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- ============================================================================
-- INDEXES FOR PERFORMANCE
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_delivery_assignments_order_id 
    ON public.delivery_assignments(order_id);
CREATE INDEX IF NOT EXISTS idx_delivery_assignments_driver_id 
    ON public.delivery_assignments(driver_id);
CREATE INDEX IF NOT EXISTS idx_delivery_assignments_status 
    ON public.delivery_assignments(status);
CREATE INDEX IF NOT EXISTS idx_delivery_assignments_delivery_date 
    ON public.delivery_assignments(delivery_date);
CREATE INDEX IF NOT EXISTS idx_delivery_assignments_tracking_number 
    ON public.delivery_assignments(tracking_number) WHERE tracking_number IS NOT NULL;

-- ============================================================================
-- ROW LEVEL SECURITY (RLS) POLICIES
-- ============================================================================

ALTER TABLE public.delivery_assignments ENABLE ROW LEVEL SECURITY;

-- Delivery drivers can view their own assignments
DROP POLICY IF EXISTS "Delivery drivers can view own assignments" ON public.delivery_assignments;
CREATE POLICY "Delivery drivers can view own assignments"
    ON public.delivery_assignments FOR SELECT
    USING (
        (driver_id = auth.uid() AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'delivery_driver'
            AND is_active = true
        ))
        OR EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Delivery drivers can update their own assignments
DROP POLICY IF EXISTS "Delivery drivers can update own assignments" ON public.delivery_assignments;
CREATE POLICY "Delivery drivers can update own assignments"
    ON public.delivery_assignments FOR UPDATE
    USING (
        (driver_id = auth.uid() AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'delivery_driver'
            AND is_active = true
        ))
        OR EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
    WITH CHECK (
        (driver_id = auth.uid() AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'delivery_driver'
            AND is_active = true
        ))
        OR EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Admins can insert assignments
DROP POLICY IF EXISTS "Admins can insert delivery assignments" ON public.delivery_assignments;
CREATE POLICY "Admins can insert delivery assignments"
    ON public.delivery_assignments FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Admins can delete assignments
DROP POLICY IF EXISTS "Admins can delete delivery assignments" ON public.delivery_assignments;
CREATE POLICY "Admins can delete delivery assignments"
    ON public.delivery_assignments FOR DELETE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- ============================================================================
-- TRIGGER TO UPDATE ORDER STATUS AUTOMATICALLY
-- ============================================================================

-- Function to update order status based on delivery assignment status changes
CREATE OR REPLACE FUNCTION public.update_order_status_from_delivery()
RETURNS TRIGGER AS $$
DECLARE
    order_status_map TEXT;
BEGIN
    -- Map delivery assignment status to order status
    CASE NEW.status
        WHEN 'assigned' THEN
            order_status_map := 'ready_for_delivery';
        WHEN 'picked_up', 'in_transit', 'out_for_delivery' THEN
            order_status_map := 'out_for_delivery';
        WHEN 'delivered' THEN
            order_status_map := 'delivered';
        WHEN 'completed' THEN
            order_status_map := 'completed';
        WHEN 'failed' THEN
            order_status_map := 'failed';
        WHEN 'cancelled' THEN
            order_status_map := 'cancelled';
        ELSE
            order_status_map := NULL;
    END CASE;

    -- Update order status if mapping exists
    IF order_status_map IS NOT NULL THEN
        UPDATE public.orders
        SET 
            status = order_status_map,
            updated_at = TIMEZONE('utc'::text, NOW()),
            delivered_at = CASE 
                WHEN NEW.status IN ('delivered', 'completed') AND delivered_at IS NULL 
                THEN TIMEZONE('utc'::text, NOW())
                ELSE delivered_at
            END,
            production_status = CASE
                WHEN NEW.status IN ('picked_up', 'in_transit', 'out_for_delivery') THEN 'shipped'
                WHEN NEW.status IN ('delivered', 'completed') THEN 'shipped'
                ELSE production_status
            END
        WHERE id = NEW.order_id;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create trigger to auto-update order status when delivery assignment status changes
DROP TRIGGER IF EXISTS update_order_from_delivery_assignment ON public.delivery_assignments;
CREATE TRIGGER update_order_from_delivery_assignment
    AFTER UPDATE OF status ON public.delivery_assignments
    FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status)
    EXECUTE FUNCTION public.update_order_status_from_delivery();

-- ============================================================================
-- TRIGGER TO UPDATE updated_at TIMESTAMP
-- ============================================================================

CREATE OR REPLACE FUNCTION public.update_delivery_assignments_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = TIMEZONE('utc'::text, NOW());
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS update_delivery_assignments_updated_at ON public.delivery_assignments;
CREATE TRIGGER update_delivery_assignments_updated_at
    BEFORE UPDATE ON public.delivery_assignments
    FOR EACH ROW
    EXECUTE FUNCTION public.update_delivery_assignments_updated_at();

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================
