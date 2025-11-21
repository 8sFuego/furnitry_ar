-- ============================================================================
-- Add-ons Storage Bucket and Policies Migration
-- This creates a storage bucket for add-on images with appropriate policies
-- ============================================================================

-- Step 1: Create the add_ons bucket
-- Note: If the bucket already exists, this will be skipped
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'add_ons',
    'add_ons',
    true, -- Public bucket (anyone can read)
    5242880, -- 5MB file size limit
    ARRAY['image/jpeg', 'image/jpg', 'image/png', 'image/webp', 'image/gif']
)
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- STORAGE POLICIES FOR ADD-ONS BUCKET
-- ============================================================================

-- Allow public read access to add-on images (so customers can view them)
-- Anyone can view/download images from the add_ons bucket
CREATE POLICY "Public can view add-on images"
ON storage.objects
FOR SELECT
USING (bucket_id = 'add_ons');

-- Allow authenticated admins to upload add-on images
CREATE POLICY "Admins can upload add-on images"
ON storage.objects
FOR INSERT
WITH CHECK (
    bucket_id = 'add_ons'
    AND (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

-- Allow authenticated admins to update add-on images
CREATE POLICY "Admins can update add-on images"
ON storage.objects
FOR UPDATE
USING (
    bucket_id = 'add_ons'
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
    bucket_id = 'add_ons'
    AND (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

-- Allow authenticated admins to delete add-on images
CREATE POLICY "Admins can delete add-on images"
ON storage.objects
FOR DELETE
USING (
    bucket_id = 'add_ons'
    AND (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

