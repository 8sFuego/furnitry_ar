-- ============================================================================
-- Materials Storage Bucket and Policies Migration
-- This creates a storage bucket for material images with appropriate policies
-- ============================================================================

-- Step 1: Create the materials bucket
-- Note: If the bucket already exists, this will be skipped
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'materials',
    'materials',
    true, -- Public bucket (anyone can read)
    5242880, -- 5MB file size limit
    ARRAY['image/jpeg', 'image/jpg', 'image/png', 'image/webp', 'image/gif']
)
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- STORAGE POLICIES FOR MATERIALS BUCKET
-- ============================================================================

-- Allow public read access to material images (so customers can view them)
-- Anyone can view/download images from the materials bucket
CREATE POLICY "Public can view material images"
ON storage.objects
FOR SELECT
USING (bucket_id = 'materials');

-- Allow authenticated admins to upload material images
CREATE POLICY "Admins can upload material images"
ON storage.objects
FOR INSERT
WITH CHECK (
    bucket_id = 'materials'
    AND (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

-- Allow authenticated admins to update material images
CREATE POLICY "Admins can update material images"
ON storage.objects
FOR UPDATE
USING (
    bucket_id = 'materials'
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
    bucket_id = 'materials'
    AND (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

-- Allow authenticated admins to delete material images
CREATE POLICY "Admins can delete material images"
ON storage.objects
FOR DELETE
USING (
    bucket_id = 'materials'
    AND (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

