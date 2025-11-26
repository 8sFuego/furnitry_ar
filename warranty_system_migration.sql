-- ============================================================================
-- Warranty System Migration for FurniTry AR App
-- This migration adds warranty tracking and claim management
-- ============================================================================

-- Enable required extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================================
-- 1. WARRANTY TABLE
-- ============================================================================

-- Warranties table - tracks warranty information for orders/products
CREATE TABLE IF NOT EXISTS public.warranties (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    order_id UUID REFERENCES public.orders(id) ON DELETE CASCADE NOT NULL,
    order_item_id UUID REFERENCES public.order_items(id) ON DELETE CASCADE NOT NULL,
    customer_id UUID REFERENCES public.users(id) ON DELETE CASCADE NOT NULL,
    furniture_id UUID REFERENCES public.furniture(id) ON DELETE SET NULL,
    warranty_period_months INTEGER NOT NULL DEFAULT 12 CHECK (warranty_period_months > 0),
    warranty_start_date DATE NOT NULL DEFAULT CURRENT_DATE,
    warranty_end_date DATE NOT NULL,
    warranty_type TEXT DEFAULT 'standard' CHECK (warranty_type IN ('standard', 'extended', 'premium')),
    coverage_description TEXT, -- What is covered (damage, defects, delivery issues, etc.)
    terms_and_conditions TEXT, -- Warranty terms
    status TEXT DEFAULT 'active' CHECK (status IN ('active', 'expired', 'voided', 'cancelled')),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- ============================================================================
-- 2. WARRANTY CLAIMS TABLE
-- ============================================================================

-- Warranty claims table - tracks customer warranty claims
CREATE TABLE IF NOT EXISTS public.warranty_claims (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    warranty_id UUID REFERENCES public.warranties(id) ON DELETE CASCADE NOT NULL,
    order_id UUID REFERENCES public.orders(id) ON DELETE CASCADE NOT NULL,
    order_item_id UUID REFERENCES public.order_items(id) ON DELETE CASCADE NOT NULL,
    customer_id UUID REFERENCES public.users(id) ON DELETE CASCADE NOT NULL,
    claim_number TEXT UNIQUE NOT NULL, -- Auto-generated claim number
    claim_type TEXT NOT NULL CHECK (claim_type IN ('damage', 'defect', 'delivery_issue', 'other')),
    description TEXT NOT NULL, -- Customer's description of the issue
    issue_details JSONB, -- Detailed information about the issue
    images TEXT[], -- Array of image URLs showing the issue
    status TEXT DEFAULT 'submitted' CHECK (status IN ('submitted', 'under_review', 'approved', 'rejected', 'in_progress', 'resolved', 'closed')),
    admin_notes TEXT, -- Admin's notes about the claim
    resolution_notes TEXT, -- How the claim was resolved
    resolution_type TEXT CHECK (resolution_type IN ('repair', 'replacement', 'refund', 'partial_refund', 'denied')),
    estimated_repair_cost DECIMAL(10, 2),
    actual_repair_cost DECIMAL(10, 2),
    resolved_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- ============================================================================
-- 3. INDEXES FOR PERFORMANCE
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_warranties_order_id ON public.warranties(order_id);
CREATE INDEX IF NOT EXISTS idx_warranties_customer_id ON public.warranties(customer_id);
CREATE INDEX IF NOT EXISTS idx_warranties_status ON public.warranties(status);
CREATE INDEX IF NOT EXISTS idx_warranties_warranty_end_date ON public.warranties(warranty_end_date);

CREATE INDEX IF NOT EXISTS idx_warranty_claims_warranty_id ON public.warranty_claims(warranty_id);
CREATE INDEX IF NOT EXISTS idx_warranty_claims_order_id ON public.warranty_claims(order_id);
CREATE INDEX IF NOT EXISTS idx_warranty_claims_customer_id ON public.warranty_claims(customer_id);
CREATE INDEX IF NOT EXISTS idx_warranty_claims_status ON public.warranty_claims(status);
CREATE INDEX IF NOT EXISTS idx_warranty_claims_claim_number ON public.warranty_claims(claim_number);

-- ============================================================================
-- 4. FUNCTIONS AND TRIGGERS
-- ============================================================================

-- Function to auto-generate warranty claim numbers
CREATE OR REPLACE FUNCTION generate_warranty_claim_number()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.claim_number IS NULL OR NEW.claim_number = '' THEN
        NEW.claim_number := 'WC-' || TO_CHAR(NOW(), 'YYYYMMDD') || '-' || 
                            LPAD(NEXTVAL('warranty_claim_seq')::TEXT, 4, '0');
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create sequence for warranty claim numbers
CREATE SEQUENCE IF NOT EXISTS warranty_claim_seq START 1;

-- Trigger to auto-generate warranty claim numbers
DROP TRIGGER IF EXISTS trigger_generate_warranty_claim_number ON public.warranty_claims;
CREATE TRIGGER trigger_generate_warranty_claim_number
    BEFORE INSERT ON public.warranty_claims
    FOR EACH ROW
    EXECUTE FUNCTION generate_warranty_claim_number();

-- Function to calculate warranty end date
CREATE OR REPLACE FUNCTION calculate_warranty_end_date()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.warranty_end_date IS NULL THEN
        NEW.warranty_end_date := NEW.warranty_start_date + (NEW.warranty_period_months || ' months')::INTERVAL;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger to auto-calculate warranty end date
DROP TRIGGER IF EXISTS trigger_calculate_warranty_end_date ON public.warranties;
CREATE TRIGGER trigger_calculate_warranty_end_date
    BEFORE INSERT OR UPDATE ON public.warranties
    FOR EACH ROW
    EXECUTE FUNCTION calculate_warranty_end_date();

-- Function to update warranty status based on end date
CREATE OR REPLACE FUNCTION update_warranty_status()
RETURNS TRIGGER AS $$
BEGIN
    -- Auto-expire warranties past their end date
    UPDATE public.warranties
    SET status = 'expired'
    WHERE status = 'active' 
    AND warranty_end_date < CURRENT_DATE;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger to auto-update warranty status (runs daily via cron or on access)
DROP TRIGGER IF EXISTS trigger_update_warranty_status ON public.warranties;
-- Note: This would typically be run via a scheduled job, but we can trigger on SELECT
-- For production, consider using pg_cron extension

-- Function to auto-update timestamps
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = TIMEZONE('utc'::text, NOW());
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Triggers for updated_at
DROP TRIGGER IF EXISTS update_warranties_updated_at ON public.warranties;
CREATE TRIGGER update_warranties_updated_at
    BEFORE UPDATE ON public.warranties
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_warranty_claims_updated_at ON public.warranty_claims;
CREATE TRIGGER update_warranty_claims_updated_at
    BEFORE UPDATE ON public.warranty_claims
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- ============================================================================
-- 5. ROW LEVEL SECURITY (RLS) POLICIES
-- ============================================================================

-- Drop existing policies if they exist (in case of re-running migration)
DROP POLICY IF EXISTS "Customers can view own warranties" ON public.warranties;
DROP POLICY IF EXISTS "Admins can view all warranties" ON public.warranties;
DROP POLICY IF EXISTS "Admins can insert warranties" ON public.warranties;
DROP POLICY IF EXISTS "Admins can update warranties" ON public.warranties;

DROP POLICY IF EXISTS "Customers can view own warranty claims" ON public.warranty_claims;
DROP POLICY IF EXISTS "Customers can create warranty claims" ON public.warranty_claims;
DROP POLICY IF EXISTS "Customers can update own warranty claims (only if submitted)" ON public.warranty_claims;
DROP POLICY IF EXISTS "Admins can view all warranty claims" ON public.warranty_claims;
DROP POLICY IF EXISTS "Admins can update warranty claims" ON public.warranty_claims;

-- Warranties: Customers can view their own warranties, admins can view all
ALTER TABLE public.warranties ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Customers can view own warranties"
    ON public.warranties FOR SELECT
    USING (auth.uid() = customer_id);

CREATE POLICY "Admins can view all warranties"
    ON public.warranties FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid() AND role IN ('admin', 'super_admin')
        )
    );

CREATE POLICY "Admins can insert warranties"
    ON public.warranties FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid() AND role IN ('admin', 'super_admin')
        )
    );

CREATE POLICY "Admins can update warranties"
    ON public.warranties FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid() AND role IN ('admin', 'super_admin')
        )
    );

-- Warranty Claims: Customers can view and create their own claims, admins can view and manage all
ALTER TABLE public.warranty_claims ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Customers can view own warranty claims"
    ON public.warranty_claims FOR SELECT
    USING (auth.uid() = customer_id);

CREATE POLICY "Customers can create warranty claims"
    ON public.warranty_claims FOR INSERT
    WITH CHECK (auth.uid() = customer_id);

CREATE POLICY "Customers can update own warranty claims (only if submitted)"
    ON public.warranty_claims FOR UPDATE
    USING (
        auth.uid() = customer_id 
        AND status = 'submitted'
    );

CREATE POLICY "Admins can view all warranty claims"
    ON public.warranty_claims FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid() AND role IN ('admin', 'super_admin')
        )
    );

CREATE POLICY "Admins can update warranty claims"
    ON public.warranty_claims FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid() AND role IN ('admin', 'super_admin')
        )
    );

-- ============================================================================
-- 6. COMMENTS
-- ============================================================================

COMMENT ON TABLE public.warranties IS 'Tracks warranty information for orders and products';
COMMENT ON TABLE public.warranty_claims IS 'Tracks customer warranty claims for damage, defects, or delivery issues';

COMMENT ON COLUMN public.warranties.warranty_period_months IS 'Warranty period in months (default 12 months)';
COMMENT ON COLUMN public.warranties.warranty_type IS 'Type of warranty: standard, extended, or premium';
COMMENT ON COLUMN public.warranties.coverage_description IS 'Description of what is covered under warranty';
COMMENT ON COLUMN public.warranty_claims.claim_type IS 'Type of claim: damage, defect, delivery_issue, or other';
COMMENT ON COLUMN public.warranty_claims.resolution_type IS 'How the claim was resolved: repair, replacement, refund, partial_refund, or denied';

