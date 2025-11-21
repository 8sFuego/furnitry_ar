-- ============================================================================
-- Payment System Updates - Installment Payments, GCash/Maya, Proof Images
-- ============================================================================

-- Add columns to payments table for installment and proof
DO $$ 
BEGIN
    -- Add installment fields
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'payments' AND column_name = 'payment_type'
    ) THEN
        ALTER TABLE public.payments 
        ADD COLUMN payment_type TEXT DEFAULT 'full' CHECK (payment_type IN ('full', 'installment'));
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'payments' AND column_name = 'installment_months'
    ) THEN
        ALTER TABLE public.payments 
        ADD COLUMN installment_months INTEGER DEFAULT 1 CHECK (installment_months >= 1);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'payments' AND column_name = 'installment_number'
    ) THEN
        ALTER TABLE public.payments 
        ADD COLUMN installment_number INTEGER DEFAULT 1 CHECK (installment_number >= 1);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'payments' AND column_name = 'total_installments'
    ) THEN
        ALTER TABLE public.payments 
        ADD COLUMN total_installments INTEGER DEFAULT 1 CHECK (total_installments >= 1);
    END IF;

    -- Add reference number and proof image
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'payments' AND column_name = 'reference_number'
    ) THEN
        ALTER TABLE public.payments 
        ADD COLUMN reference_number TEXT;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'payments' AND column_name = 'proof_image_url'
    ) THEN
        ALTER TABLE public.payments 
        ADD COLUMN proof_image_url TEXT;
    END IF;
END $$;

-- Create payment installments table for tracking installment payments
CREATE TABLE IF NOT EXISTS public.payment_installments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    payment_id UUID REFERENCES public.payments(id) ON DELETE CASCADE NOT NULL,
    order_id UUID REFERENCES public.orders(id) ON DELETE CASCADE NOT NULL,
    installment_number INTEGER NOT NULL CHECK (installment_number >= 1),
    amount DECIMAL(10, 2) NOT NULL CHECK (amount > 0),
    due_date DATE NOT NULL,
    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'paid', 'overdue', 'cancelled')),
    reference_number TEXT,
    proof_image_url TEXT,
    paid_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Create payment QR codes table (for storing GCash/Maya QR codes)
CREATE TABLE IF NOT EXISTS public.payment_qr_codes (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    payment_method TEXT NOT NULL CHECK (payment_method IN ('gcash', 'maya')),
    qr_code_image_url TEXT NOT NULL,
    account_name TEXT,
    account_number TEXT,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_payment_installments_payment ON public.payment_installments(payment_id);
CREATE INDEX IF NOT EXISTS idx_payment_installments_order ON public.payment_installments(order_id);
CREATE INDEX IF NOT EXISTS idx_payment_installments_status ON public.payment_installments(status);
CREATE INDEX IF NOT EXISTS idx_payment_qr_codes_method ON public.payment_qr_codes(payment_method);
CREATE INDEX IF NOT EXISTS idx_payment_qr_codes_active ON public.payment_qr_codes(is_active);

-- RLS for payment_installments
ALTER TABLE public.payment_installments ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Customers can view own payment installments"
    ON public.payment_installments FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.orders
            WHERE orders.id = payment_installments.order_id
            AND orders.customer_id = auth.uid()
        )
    );

-- RLS for payment_qr_codes (public read for active QR codes)
ALTER TABLE public.payment_qr_codes ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Everyone can view active QR codes"
    ON public.payment_qr_codes FOR SELECT
    USING (is_active = true);

-- Trigger for updated_at
CREATE TRIGGER update_payment_installments_updated_at
    BEFORE UPDATE ON public.payment_installments
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

CREATE TRIGGER update_payment_qr_codes_updated_at
    BEFORE UPDATE ON public.payment_qr_codes
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

