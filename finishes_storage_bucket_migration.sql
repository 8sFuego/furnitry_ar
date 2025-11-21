-- ============================================================================
-- Finishes Storage Bucket and Policies Migration
-- This creates a storage bucket for finish images with appropriate policies
-- ============================================================================

-- Step 1: Create the finishes bucket
-- Note: If the bucket already exists, this will be skipped
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'finishes',
    'finishes',
    true, -- Public bucket (anyone can read)
    5242880, -- 5MB file size limit
    ARRAY['image/jpeg', 'image/jpg', 'image/png', 'image/webp', 'image/gif']
)
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- STORAGE POLICIES FOR FINISHES BUCKET
-- ============================================================================

-- Allow public read access to finish images (so customers can view them)
-- Anyone can view/download images from the finishes bucket
CREATE POLICY "Public can view finish images"
ON storage.objects
FOR SELECT
USING (bucket_id = 'finishes');

-- Allow authenticated admins to upload finish images
CREATE POLICY "Admins can upload finish images"
ON storage.objects
FOR INSERT
WITH CHECK (
    bucket_id = 'finishes'
    AND (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

-- Allow authenticated admins to update finish images
CREATE POLICY "Admins can update finish images"
ON storage.objects
FOR UPDATE
USING (
    bucket_id = 'finishes'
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
    bucket_id = 'finishes'
    AND (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

-- Allow authenticated admins to delete finish images
CREATE POLICY "Admins can delete finish images"
ON storage.objects
FOR DELETE
USING (
    bucket_id = 'finishes'
    AND (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

