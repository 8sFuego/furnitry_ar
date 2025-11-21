-- ============================================================================
-- Fabrics Storage Bucket and Policies Migration
-- This creates a storage bucket for fabric images with appropriate policies
-- ============================================================================

-- Step 1: Create the fabrics bucket
-- Note: If the bucket already exists, this will be skipped
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'fabrics',
    'fabrics',
    true, -- Public bucket (anyone can read)
    5242880, -- 5MB file size limit
    ARRAY['image/jpeg', 'image/jpg', 'image/png', 'image/webp', 'image/gif']
)
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- STORAGE POLICIES FOR FABRICS BUCKET
-- ============================================================================

-- Allow public read access to fabric images (so customers can view them)
-- Anyone can view/download images from the fabrics bucket
CREATE POLICY "Public can view fabric images"
ON storage.objects
FOR SELECT
USING (bucket_id = 'fabrics');

-- Allow authenticated admins to upload fabric images
CREATE POLICY "Admins can upload fabric images"
ON storage.objects
FOR INSERT
WITH CHECK (
    bucket_id = 'fabrics'
    AND (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

-- Allow authenticated admins to update fabric images
CREATE POLICY "Admins can update fabric images"
ON storage.objects
FOR UPDATE
USING (
    bucket_id = 'fabrics'
    AND (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
)
WITH CHECK (
    bucket_id = 'fabrics'
    AND (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

-- Allow authenticated admins to delete fabric images
CREATE POLICY "Admins can delete fabric images"
ON storage.objects
FOR DELETE
USING (
    bucket_id = 'fabrics'
    AND (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

