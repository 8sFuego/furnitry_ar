-- ============================================================================
-- Add preview_model_url column to custom_designs
-- Stores a direct reference to a custom design model in storage
-- ============================================================================

ALTER TABLE public.custom_designs
ADD COLUMN IF NOT EXISTS preview_model_url TEXT;

-- Optional: index for quick filtering if needed later
CREATE INDEX IF NOT EXISTS idx_custom_designs_preview_model
ON public.custom_designs (preview_model_url);

