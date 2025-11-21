-- Custom Designs Negotiation and Payment Migration
-- Adds fields for price negotiation and payment processing

-- Add new columns to custom_designs table
ALTER TABLE public.custom_designs
ADD COLUMN IF NOT EXISTS negotiation_price DECIMAL(10, 2),
ADD COLUMN IF NOT EXISTS final_price DECIMAL(10, 2),
ADD COLUMN IF NOT EXISTS payment_status TEXT DEFAULT 'pending' CHECK (payment_status IN ('pending', 'negotiating', 'accepted', 'declined', 'paid', 'payment_pending', 'payment_failed')),
ADD COLUMN IF NOT EXISTS payment_plan TEXT CHECK (payment_plan IN ('full', 'installment_3months')),
ADD COLUMN IF NOT EXISTS negotiation_history JSONB DEFAULT '[]'::jsonb,
ADD COLUMN IF NOT EXISTS payment_id UUID REFERENCES public.payments(id) ON DELETE SET NULL;

-- Update status enum to include new statuses
-- Note: PostgreSQL doesn't support ALTER TYPE easily, so we'll use CHECK constraint
-- The status field already exists, we just need to ensure it supports 'price_negotiation'

-- Create index for payment status queries
CREATE INDEX IF NOT EXISTS idx_custom_designs_payment_status ON public.custom_designs(payment_status);
CREATE INDEX IF NOT EXISTS idx_custom_designs_final_price ON public.custom_designs(final_price);

-- Add comment to explain the workflow
COMMENT ON COLUMN public.custom_designs.negotiation_price IS 'Customer counter-offer price';
COMMENT ON COLUMN public.custom_designs.final_price IS 'Agreed final price between admin and customer';
COMMENT ON COLUMN public.custom_designs.payment_status IS 'Payment status: pending, negotiating, accepted, declined, paid, payment_pending, payment_failed';
COMMENT ON COLUMN public.custom_designs.payment_plan IS 'Payment plan: full payment or 3-month installment';
COMMENT ON COLUMN public.custom_designs.negotiation_history IS 'Array of negotiation records with timestamps, prices, and notes';
COMMENT ON COLUMN public.custom_designs.payment_id IS 'Reference to payment record when customer accepts and pays';

