-- ============================================================================
-- Supabase SQL Migration for FurniTry AR App - Admin & Role-Based Features
-- This migration includes tables for Admin, Quality Controller, Production Team, and Delivery Driver
-- ============================================================================

-- Enable required extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================================
-- 1. USER ROLES AND PERMISSIONS
-- ============================================================================

-- User roles enum (stored in auth.users metadata)
-- Roles: 'customer', 'admin', 'quality_controller', 'production_team', 'delivery_driver'

-- Admin users table (extends auth.users)
CREATE TABLE IF NOT EXISTS public.admins (
    id UUID REFERENCES auth.users(id) PRIMARY KEY,
    email TEXT UNIQUE NOT NULL,
    full_name TEXT NOT NULL,
    phone_number TEXT,
    role TEXT DEFAULT 'admin' CHECK (role IN ('admin', 'super_admin')),
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Quality Controller users table
CREATE TABLE IF NOT EXISTS public.quality_controllers (
    id UUID REFERENCES auth.users(id) PRIMARY KEY,
    email TEXT UNIQUE NOT NULL,
    full_name TEXT NOT NULL,
    phone_number TEXT,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Production Team users table
CREATE TABLE IF NOT EXISTS public.production_team (
    id UUID REFERENCES auth.users(id) PRIMARY KEY,
    email TEXT UNIQUE NOT NULL,
    full_name TEXT NOT NULL,
    phone_number TEXT,
    department TEXT, -- e.g., 'woodworking', 'upholstery', 'finishing'
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Delivery Driver users table
CREATE TABLE IF NOT EXISTS public.delivery_drivers (
    id UUID REFERENCES auth.users(id) PRIMARY KEY,
    email TEXT UNIQUE NOT NULL,
    full_name TEXT NOT NULL,
    phone_number TEXT NOT NULL,
    license_number TEXT,
    vehicle_info JSONB, -- {type, plate_number, capacity}
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- ============================================================================
-- 2. QUALITY CONTROL TABLES
-- ============================================================================

-- Quality checks table
CREATE TABLE IF NOT EXISTS public.quality_checks (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    order_item_id UUID REFERENCES public.order_items(id) ON DELETE CASCADE NOT NULL,
    order_id UUID REFERENCES public.orders(id) ON DELETE CASCADE NOT NULL,
    quality_controller_id UUID REFERENCES public.quality_controllers(id) ON DELETE SET NULL,
    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'in_progress', 'passed', 'failed', 'approved')),
    check_date TIMESTAMP WITH TIME ZONE,
    notes TEXT,
    defects JSONB, -- Array of defect descriptions
    images TEXT[], -- Array of quality check images
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- ============================================================================
-- 3. PRODUCTION MANAGEMENT TABLES
-- ============================================================================

-- Production orders table (links orders to production)
CREATE TABLE IF NOT EXISTS public.production_orders (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    order_id UUID REFERENCES public.orders(id) ON DELETE CASCADE NOT NULL,
    order_item_id UUID REFERENCES public.order_items(id) ON DELETE CASCADE NOT NULL,
    assigned_to UUID REFERENCES public.production_team(id) ON DELETE SET NULL,
    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'assigned', 'in_progress', 'quality_check', 'completed', 'on_hold')),
    priority TEXT DEFAULT 'normal' CHECK (priority IN ('low', 'normal', 'high', 'urgent')),
    start_date TIMESTAMP WITH TIME ZONE,
    estimated_completion_date TIMESTAMP WITH TIME ZONE,
    actual_completion_date TIMESTAMP WITH TIME ZONE,
    production_notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Material requests table
CREATE TABLE IF NOT EXISTS public.material_requests (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    production_order_id UUID REFERENCES public.production_orders(id) ON DELETE CASCADE NOT NULL,
    requested_by UUID REFERENCES public.production_team(id) ON DELETE CASCADE NOT NULL,
    material_name TEXT NOT NULL,
    material_type TEXT, -- 'wood', 'fabric', 'hardware', 'finishing', 'other'
    quantity DECIMAL(10, 2) NOT NULL CHECK (quantity > 0),
    unit TEXT DEFAULT 'pcs', -- 'pcs', 'kg', 'm', 'sqm', etc.
    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected', 'fulfilled')),
    admin_notes TEXT,
    fulfilled_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- ============================================================================
-- 4. SHIPPING AND DELIVERY TABLES
-- ============================================================================

-- Shipping table
CREATE TABLE IF NOT EXISTS public.shipping (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    order_id UUID REFERENCES public.orders(id) ON DELETE CASCADE NOT NULL UNIQUE,
    shipping_method TEXT NOT NULL, -- 'standard', 'express', 'overnight'
    carrier TEXT, -- Shipping company name
    tracking_number TEXT UNIQUE,
    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'preparing', 'shipped', 'in_transit', 'out_for_delivery', 'delivered', 'failed')),
    shipped_at TIMESTAMP WITH TIME ZONE,
    estimated_delivery_date DATE,
    actual_delivery_date DATE,
    shipping_address JSONB NOT NULL,
    shipping_cost DECIMAL(10, 2) DEFAULT 0 CHECK (shipping_cost >= 0),
    admin_notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Delivery assignments table
CREATE TABLE IF NOT EXISTS public.delivery_assignments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    shipping_id UUID REFERENCES public.shipping(id) ON DELETE CASCADE NOT NULL,
    order_id UUID REFERENCES public.orders(id) ON DELETE CASCADE NOT NULL,
    driver_id UUID REFERENCES public.delivery_drivers(id) ON DELETE SET NULL,
    status TEXT DEFAULT 'assigned' CHECK (status IN ('assigned', 'picked_up', 'in_transit', 'out_for_delivery', 'delivered', 'failed', 'cancelled')),
    assigned_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    picked_up_at TIMESTAMP WITH TIME ZONE,
    delivery_date DATE,
    delivery_time_slot TEXT, -- 'morning', 'afternoon', 'evening'
    delivery_notes TEXT,
    proof_of_delivery JSONB, -- {signature_url, photo_urls[], notes, delivered_to}
    delivered_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- ============================================================================
-- 5. UPDATE ORDERS TABLE FOR PRODUCTION STATUS
-- ============================================================================

-- Add production status to orders if not exists
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'orders' AND column_name = 'production_status'
    ) THEN
        ALTER TABLE public.orders 
        ADD COLUMN production_status TEXT DEFAULT 'not_required' 
        CHECK (production_status IN ('not_required', 'pending', 'in_production', 'quality_check', 'ready_to_ship', 'shipped'));
    END IF;
END $$;

-- ============================================================================
-- INDEXES FOR PERFORMANCE
-- ============================================================================

-- Admin indexes
CREATE INDEX IF NOT EXISTS idx_admins_email ON public.admins(email);
CREATE INDEX IF NOT EXISTS idx_admins_active ON public.admins(is_active);

-- Quality Controller indexes
CREATE INDEX IF NOT EXISTS idx_quality_controllers_email ON public.quality_controllers(email);
CREATE INDEX IF NOT EXISTS idx_quality_checks_order_item ON public.quality_checks(order_item_id);
CREATE INDEX IF NOT EXISTS idx_quality_checks_order ON public.quality_checks(order_id);
CREATE INDEX IF NOT EXISTS idx_quality_checks_status ON public.quality_checks(status);
CREATE INDEX IF NOT EXISTS idx_quality_checks_controller ON public.quality_checks(quality_controller_id);

-- Production indexes
CREATE INDEX IF NOT EXISTS idx_production_team_email ON public.production_team(email);
CREATE INDEX IF NOT EXISTS idx_production_team_department ON public.production_team(department);
CREATE INDEX IF NOT EXISTS idx_production_orders_order ON public.production_orders(order_id);
CREATE INDEX IF NOT EXISTS idx_production_orders_status ON public.production_orders(status);
CREATE INDEX IF NOT EXISTS idx_production_orders_assigned ON public.production_orders(assigned_to);
CREATE INDEX IF NOT EXISTS idx_material_requests_production ON public.material_requests(production_order_id);
CREATE INDEX IF NOT EXISTS idx_material_requests_status ON public.material_requests(status);

-- Shipping indexes
CREATE INDEX IF NOT EXISTS idx_shipping_order ON public.shipping(order_id);
CREATE INDEX IF NOT EXISTS idx_shipping_status ON public.shipping(status);
CREATE INDEX IF NOT EXISTS idx_shipping_tracking ON public.shipping(tracking_number);
CREATE INDEX IF NOT EXISTS idx_delivery_assignments_shipping ON public.delivery_assignments(shipping_id);
CREATE INDEX IF NOT EXISTS idx_delivery_assignments_driver ON public.delivery_assignments(driver_id);
CREATE INDEX IF NOT EXISTS idx_delivery_assignments_status ON public.delivery_assignments(status);
CREATE INDEX IF NOT EXISTS idx_delivery_assignments_date ON public.delivery_assignments(delivery_date);

-- ============================================================================
-- ROW LEVEL SECURITY (RLS) POLICIES
-- ============================================================================

-- Admins: Only admins can view/update admin table
ALTER TABLE public.admins ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Admins can view all admins"
    ON public.admins FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.admins
            WHERE id = auth.uid()
        )
    );
CREATE POLICY "Admins can update own admin profile"
    ON public.admins FOR UPDATE
    USING (auth.uid() = id);

-- Quality Controllers: Can view own profile and assigned checks
ALTER TABLE public.quality_controllers ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Quality controllers can view own profile"
    ON public.quality_controllers FOR SELECT
    USING (auth.uid() = id);
CREATE POLICY "Quality controllers can update own profile"
    ON public.quality_controllers FOR UPDATE
    USING (auth.uid() = id);

-- Quality Checks: Quality controllers can view and update checks
ALTER TABLE public.quality_checks ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Quality controllers can view all checks"
    ON public.quality_checks FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.quality_controllers
            WHERE id = auth.uid()
        )
        OR EXISTS (
            SELECT 1 FROM public.admins
            WHERE id = auth.uid()
        )
    );
CREATE POLICY "Quality controllers can update checks"
    ON public.quality_checks FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.quality_controllers
            WHERE id = auth.uid()
        )
        OR EXISTS (
            SELECT 1 FROM public.admins
            WHERE id = auth.uid()
        )
    );
CREATE POLICY "Quality controllers can insert checks"
    ON public.quality_checks FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.quality_controllers
            WHERE id = auth.uid()
        )
        OR EXISTS (
            SELECT 1 FROM public.admins
            WHERE id = auth.uid()
        )
    );

-- Production Team: Can view own profile and assigned orders
ALTER TABLE public.production_team ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Production team can view own profile"
    ON public.production_team FOR SELECT
    USING (auth.uid() = id);
CREATE POLICY "Production team can update own profile"
    ON public.production_team FOR UPDATE
    USING (auth.uid() = id);

-- Production Orders: Production team can view assigned orders
ALTER TABLE public.production_orders ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Production team can view assigned orders"
    ON public.production_orders FOR SELECT
    USING (
        assigned_to = auth.uid()
        OR EXISTS (
            SELECT 1 FROM public.admins
            WHERE id = auth.uid()
        )
    );
CREATE POLICY "Production team can update assigned orders"
    ON public.production_orders FOR UPDATE
    USING (
        assigned_to = auth.uid()
        OR EXISTS (
            SELECT 1 FROM public.admins
            WHERE id = auth.uid()
        )
    );

-- Material Requests: Production team can create and view own requests
ALTER TABLE public.material_requests ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Production team can view own material requests"
    ON public.material_requests FOR SELECT
    USING (
        requested_by = auth.uid()
        OR EXISTS (
            SELECT 1 FROM public.admins
            WHERE id = auth.uid()
        )
    );
CREATE POLICY "Production team can create material requests"
    ON public.material_requests FOR INSERT
    WITH CHECK (
        requested_by = auth.uid()
        AND EXISTS (
            SELECT 1 FROM public.production_team
            WHERE id = auth.uid()
        )
    );

-- Delivery Drivers: Can view own profile and assignments
ALTER TABLE public.delivery_drivers ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Delivery drivers can view own profile"
    ON public.delivery_drivers FOR SELECT
    USING (auth.uid() = id);
CREATE POLICY "Delivery drivers can update own profile"
    ON public.delivery_drivers FOR UPDATE
    USING (auth.uid() = id);

-- Delivery Assignments: Drivers can view and update own assignments
ALTER TABLE public.delivery_assignments ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Delivery drivers can view own assignments"
    ON public.delivery_assignments FOR SELECT
    USING (
        driver_id = auth.uid()
        OR EXISTS (
            SELECT 1 FROM public.admins
            WHERE id = auth.uid()
        )
    );
CREATE POLICY "Delivery drivers can update own assignments"
    ON public.delivery_assignments FOR UPDATE
    USING (
        driver_id = auth.uid()
        OR EXISTS (
            SELECT 1 FROM public.admins
            WHERE id = auth.uid()
        )
    );

-- Shipping: Admins can manage, drivers can view assigned
ALTER TABLE public.shipping ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Admins and drivers can view shipping"
    ON public.shipping FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.admins
            WHERE id = auth.uid()
        )
        OR EXISTS (
            SELECT 1 FROM public.delivery_assignments da
            JOIN public.delivery_drivers dd ON dd.id = da.driver_id
            WHERE da.shipping_id = shipping.id
            AND dd.id = auth.uid()
        )
    );

-- ============================================================================
-- TRIGGERS AND FUNCTIONS
-- ============================================================================

-- Function to update updated_at timestamp
CREATE OR REPLACE FUNCTION public.handle_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = TIMEZONE('utc'::text, NOW());
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Apply updated_at triggers
CREATE TRIGGER update_admins_updated_at
    BEFORE UPDATE ON public.admins
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

CREATE TRIGGER update_quality_controllers_updated_at
    BEFORE UPDATE ON public.quality_controllers
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

CREATE TRIGGER update_production_team_updated_at
    BEFORE UPDATE ON public.production_team
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

CREATE TRIGGER update_delivery_drivers_updated_at
    BEFORE UPDATE ON public.delivery_drivers
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

CREATE TRIGGER update_quality_checks_updated_at
    BEFORE UPDATE ON public.quality_checks
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

CREATE TRIGGER update_production_orders_updated_at
    BEFORE UPDATE ON public.production_orders
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

CREATE TRIGGER update_material_requests_updated_at
    BEFORE UPDATE ON public.material_requests
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

CREATE TRIGGER update_shipping_updated_at
    BEFORE UPDATE ON public.shipping
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

CREATE TRIGGER update_delivery_assignments_updated_at
    BEFORE UPDATE ON public.delivery_assignments
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

-- Function to auto-create shipping record when order is confirmed
CREATE OR REPLACE FUNCTION public.create_shipping_on_order_confirmed()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.status = 'confirmed' AND OLD.status != 'confirmed' THEN
        INSERT INTO public.shipping (
            order_id,
            shipping_address,
            shipping_cost,
            status
        )
        VALUES (
            NEW.id,
            NEW.shipping_address,
            NEW.shipping_cost,
            'pending'
        )
        ON CONFLICT (order_id) DO NOTHING;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER create_shipping_on_order_confirmed
    AFTER UPDATE ON public.orders
    FOR EACH ROW
    EXECUTE FUNCTION public.create_shipping_on_order_confirmed();

-- ============================================================================
-- GRANT PERMISSIONS
-- ============================================================================

GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT ALL ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO authenticated;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO authenticated;

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

