-- ============================================================================
-- Customer Public Read Policies Migration
-- This migration adds public read access for customers to view active materials,
-- finishes, fabrics, and add-ons when submitting custom designs
-- ============================================================================

-- ============================================================================
-- MATERIALS: Public read access for active materials
-- ============================================================================

-- Drop existing admin-only policy if it exists (we'll keep both)
-- Note: The admin policies remain for full CRUD access

CREATE POLICY "Public can view active materials"
ON public.materials
FOR SELECT
USING (is_active = true);

-- ============================================================================
-- FINISHES: Public read access for active finishes
-- ============================================================================

CREATE POLICY "Public can view active finishes"
ON public.finishes
FOR SELECT
USING (is_active = true);

-- ============================================================================
-- FABRICS: Public read access for active fabrics
-- ============================================================================

CREATE POLICY "Public can view active fabrics"
ON public.fabrics
FOR SELECT
USING (is_active = true);

-- ============================================================================
-- ADD-ONS: Public read access for active add-ons
-- ============================================================================

CREATE POLICY "Public can view active add-ons"
ON public.add_ons
FOR SELECT
USING (is_active = true);

