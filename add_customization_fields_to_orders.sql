-- ============================================================================
-- Adds customer customization flags to orders
-- ============================================================================

ALTER TABLE public.orders
ADD COLUMN IF NOT EXISTS requires_customization BOOLEAN DEFAULT false;

ALTER TABLE public.orders
ADD COLUMN IF NOT EXISTS customization_notes TEXT;


