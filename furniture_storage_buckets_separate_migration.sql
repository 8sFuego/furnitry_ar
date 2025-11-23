-- ============================================================================
-- Furniture Storage Buckets (Separate) and Policies Migration
-- Alternative: Separate buckets for furniture-images and ar-models
-- Use this if you prefer separate buckets instead of folders
-- ============================================================================

-- ============================================================================
-- STEP 1: CREATE FURNITURE-IMAGES BUCKET
-- ============================================================================

-- Create the furniture-images bucket for furniture product images
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'furniture-images',
    'furniture-images',
    true, -- Public bucket (customers need to view product images)
    10485760, -- 10MB file size limit (sufficient for images)
    ARRAY['image/jpeg', 'image/jpg', 'image/png', 'image/webp', 'image/gif']
)
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- STORAGE POLICIES FOR FURNITURE-IMAGES BUCKET
-- ============================================================================

-- Policy 1: Public can view furniture images
CREATE POLICY "Public can view furniture images"
ON storage.objects
FOR SELECT
USING (bucket_id = 'furniture-images');

-- Policy 2: Authenticated admins can upload furniture images
CREATE POLICY "Admins can upload furniture images"
ON storage.objects
FOR INSERT
WITH CHECK (
    bucket_id = 'furniture-images'
    AND EXISTS (
        SELECT 1 FROM public.users
        WHERE id = auth.uid()
        AND role IN ('admin', 'super_admin')
        AND is_active = true
    )
);

-- Policy 3: Authenticated admins can update furniture images
CREATE POLICY "Admins can update furniture images"
ON storage.objects
FOR UPDATE
USING (
    bucket_id = 'furniture-images'
    AND EXISTS (
        SELECT 1 FROM public.users
        WHERE id = auth.uid()
        AND role IN ('admin', 'super_admin')
        AND is_active = true
    )
)
WITH CHECK (
    bucket_id = 'furniture-images'
    AND EXISTS (
        SELECT 1 FROM public.users
        WHERE id = auth.uid()
        AND role IN ('admin', 'super_admin')
        AND is_active = true
    )
);

-- Policy 4: Authenticated admins can delete furniture images
CREATE POLICY "Admins can delete furniture images"
ON storage.objects
FOR DELETE
USING (
    bucket_id = 'furniture-images'
    AND EXISTS (
        SELECT 1 FROM public.users
        WHERE id = auth.uid()
        AND role IN ('admin', 'super_admin')
        AND is_active = true
    )
);

-- ============================================================================
-- STEP 2: CREATE AR-MODELS BUCKET
-- ============================================================================

-- Create the ar-models bucket for AR 3D model files
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'ar-models',
    'ar-models',
    true, -- Public bucket (customers need to download models for AR viewing)
    104857600, -- 100MB file size limit (3D models can be large)
    ARRAY[
        'model/gltf-binary', -- GLB files
        'application/json', -- GLTF files (JSON format)
        'application/octet-stream' -- Fallback for other 3D model formats
    ]
)
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- STORAGE POLICIES FOR AR-MODELS BUCKET
-- ============================================================================

-- Policy 1: Public can view/download AR 3D models
CREATE POLICY "Public can view AR 3D models"
ON storage.objects
FOR SELECT
USING (bucket_id = 'ar-models');

-- Policy 2: Authenticated admins can upload AR 3D models
CREATE POLICY "Admins can upload AR 3D models"
ON storage.objects
FOR INSERT
WITH CHECK (
    bucket_id = 'ar-models'
    AND EXISTS (
        SELECT 1 FROM public.users
        WHERE id = auth.uid()
        AND role IN ('admin', 'super_admin')
        AND is_active = true
    )
);

-- Policy 3: Authenticated admins can update AR 3D models
CREATE POLICY "Admins can update AR 3D models"
ON storage.objects
FOR UPDATE
USING (
    bucket_id = 'ar-models'
    AND EXISTS (
        SELECT 1 FROM public.users
        WHERE id = auth.uid()
        AND role IN ('admin', 'super_admin')
        AND is_active = true
    )
)
WITH CHECK (
    bucket_id = 'ar-models'
    AND EXISTS (
        SELECT 1 FROM public.users
        WHERE id = auth.uid()
        AND role IN ('admin', 'super_admin')
        AND is_active = true
    )
);

-- Policy 4: Authenticated admins can delete AR 3D models
CREATE POLICY "Admins can delete AR 3D models"
ON storage.objects
FOR DELETE
USING (
    bucket_id = 'ar-models'
    AND EXISTS (
        SELECT 1 FROM public.users
        WHERE id = auth.uid()
        AND role IN ('admin', 'super_admin')
        AND is_active = true
    )
);

-- ============================================================================
-- NOTES:
-- ============================================================================
-- 1. This creates TWO separate buckets:
--    - furniture-images: For furniture product images
--    - ar-models: For AR 3D model files (GLB/GLTF)
--
-- 2. Both buckets are PUBLIC for customer access
--
-- 3. Only authenticated admins can upload/update/delete files
--
-- 4. If using this approach, you'll need to update the storage service:
--    - Change 'furniture' bucket to 'furniture-images' for images
--    - Change 'furniture' bucket to 'ar-models' for 3D models
--    - Remove folder paths (images/ and models/)
--
-- ============================================================================


