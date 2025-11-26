-- ============================================================================
-- Adds requires_production and stock_deducted flags to orders
-- ============================================================================

ALTER TABLE public.orders
ADD COLUMN IF NOT EXISTS requires_production BOOLEAN DEFAULT false;

ALTER TABLE public.orders
ADD COLUMN IF NOT EXISTS stock_deducted BOOLEAN DEFAULT false;