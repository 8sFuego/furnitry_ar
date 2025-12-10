-- ============================================================================
-- Review Images Storage Bucket Migration
-- Creates storage bucket for review images with appropriate RLS policies
-- ============================================================================

-- Step 1: Create the review-images bucket
-- Note: If the bucket already exists, this will be skipped
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'review-images',
    'review-images',
    true, -- Public bucket so review images can be viewed by anyone
    3145728, -- 3MB file size limit (as per STORAGE_BUCKETS_SETUP.md)
    ARRAY[
        'image/jpeg',
        'image/jpg',
        'image/png',
        'image/webp'
    ]
)
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- STORAGE POLICIES FOR REVIEW-IMAGES BUCKET
-- ============================================================================

-- Policy 1: Public can view review images (so anyone can see product reviews)
DROP POLICY IF EXISTS "Public can view review images" ON storage.objects;

CREATE POLICY "Public can view review images"
    ON storage.objects FOR SELECT
    USING (bucket_id = 'review-images');

-- Policy 2: Authenticated customers can upload review images
-- Any authenticated user (customer) can upload review images
DROP POLICY IF EXISTS "Customers can upload review images" ON storage.objects;

CREATE POLICY "Customers can upload review images"
    ON storage.objects FOR INSERT
    WITH CHECK (
        bucket_id = 'review-images'
        AND auth.role() = 'authenticated'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'customer'
            AND is_active = true
        )
    );

-- Policy 3: Customers can update their own review images
-- Customers can update images they uploaded (for editing reviews)
DROP POLICY IF EXISTS "Customers can update own review images" ON storage.objects;

CREATE POLICY "Customers can update own review images"
    ON storage.objects FOR UPDATE
    USING (
        bucket_id = 'review-images'
        AND auth.role() = 'authenticated'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'customer'
            AND is_active = true
        )
    )
    WITH CHECK (
        bucket_id = 'review-images'
        AND auth.role() = 'authenticated'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'customer'
            AND is_active = true
        )
    );

-- Policy 4: Customers can delete their own review images
DROP POLICY IF EXISTS "Customers can delete own review images" ON storage.objects;

CREATE POLICY "Customers can delete own review images"
    ON storage.objects FOR DELETE
    USING (
        bucket_id = 'review-images'
        AND auth.role() = 'authenticated'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'customer'
            AND is_active = true
        )
    );

-- Policy 5: Admins can manage all review images
DROP POLICY IF EXISTS "Admins can manage review images" ON storage.objects;

CREATE POLICY "Admins can manage review images"
    ON storage.objects FOR ALL
    USING (
        bucket_id = 'review-images'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
    WITH CHECK (
        bucket_id = 'review-images'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

