-- ============================================================================
-- Marks whether an order item was fulfilled from existing stock
-- ============================================================================

ALTER TABLE public.order_items
ADD COLUMN IF NOT EXISTS fulfilled_from_stock BOOLEAN DEFAULT false;

