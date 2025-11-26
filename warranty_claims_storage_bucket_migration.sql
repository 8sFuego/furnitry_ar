-- ============================================================================
-- Warranty Claims Storage Bucket Migration
-- Creates storage bucket for warranty claim images
-- ============================================================================

-- Create the warranty-claims bucket for warranty claim images
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'warranty-claims',
    'warranty-claims',
    true, -- Public so customers can view their claim images
    10485760, -- 10MB file size limit
    ARRAY[
        'image/jpeg',
        'image/jpg',
        'image/png',
        'image/webp'
    ]
)
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- STORAGE POLICIES
-- ============================================================================

-- Policy 1: Public can view warranty claim images
CREATE POLICY "Public can view warranty claim images"
    ON storage.objects FOR SELECT
    USING (bucket_id = 'warranty-claims');

-- Policy 2: Authenticated customers can upload warranty claim images
CREATE POLICY "Customers can upload warranty claim images"
    ON storage.objects FOR INSERT
    WITH CHECK (
        bucket_id = 'warranty-claims'
        AND auth.role() = 'authenticated'
    );

-- Policy 3: Customers can update their own warranty claim images
CREATE POLICY "Customers can update own warranty claim images"
    ON storage.objects FOR UPDATE
    USING (
        bucket_id = 'warranty-claims'
        AND auth.role() = 'authenticated'
    );

-- Policy 4: Admins can manage all warranty claim images
DROP POLICY IF EXISTS "Admins can manage warranty claim images" ON storage.objects;

CREATE POLICY "Admins can manage warranty claim images"
    ON storage.objects FOR ALL
    USING (
        bucket_id = 'warranty-claims'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid() AND role IN ('admin', 'super_admin')
        )
    );

-- ============================================================================
-- NOTES
-- ============================================================================

-- This bucket stores warranty claim images uploaded by customers
-- - Folder structure: images/{timestamp}_{filename}
-- - Public access for viewing images
-- - Customers can upload images when filing warranty claims
-- - Admins have full access to manage all images

