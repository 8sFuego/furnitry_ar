-- ============================================================================
-- Add product_details column to furniture table
-- This allows storing material_id, finish_id, fabric_id, and add_on_ids
-- ============================================================================

-- Add product_details JSONB column to furniture table
ALTER TABLE public.furniture
ADD COLUMN IF NOT EXISTS product_details JSONB DEFAULT '{}'::jsonb;

-- Create index on product_details for better query performance
CREATE INDEX IF NOT EXISTS idx_furniture_product_details 
ON public.furniture USING GIN (product_details);

-- ============================================================================
-- NOTES:
-- ============================================================================
-- The product_details JSONB column will store:
-- {
--   "material_id": "uuid",
--   "finish_id": "uuid",
--   "fabric_id": "uuid",
--   "add_on_ids": ["uuid1", "uuid2", ...]
-- }
--
-- This allows furniture items to reference:
-- - Materials (from materials table)
-- - Finishes (from finishes table, filtered by material)
-- - Fabrics (from fabrics table, for upholstered furniture)
-- - Add-ons (from add_ons table, filtered by category)
--
-- ============================================================================

