-- ============================================================================
-- Furniture Storage Bucket and Policies Migration
-- This creates storage buckets for furniture images and AR 3D models
-- ============================================================================

-- ============================================================================
-- STEP 1: CREATE FURNITURE BUCKET (for both images and 3D models)
-- ============================================================================

-- Create the furniture bucket (public - customers need to view images and download 3D models)
-- This bucket will contain:
--   - images/ folder: Furniture product images
--   - models/ folder: AR 3D model files (GLB/GLTF)
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'furniture',
    'furniture',
    true, -- Public bucket (anyone can read/view)
    104857600, -- 100MB file size limit (for 3D models which can be large)
    ARRAY[
        'image/jpeg', 
        'image/jpg', 
        'image/png', 
        'image/webp', 
        'image/gif',
        'model/gltf-binary', -- GLB files
        'application/json', -- GLTF files (JSON format)
        'application/octet-stream' -- Fallback for other 3D model formats
    ]
)
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- STORAGE POLICIES FOR FURNITURE BUCKET
-- ============================================================================

-- Policy 1: Public can view/download furniture images and 3D models
-- Anyone (including unauthenticated users) can view/download images and models
-- This is needed for customers to view product images and use AR features
CREATE POLICY "Public can view furniture images and models"
ON storage.objects
FOR SELECT
USING (bucket_id = 'furniture');

-- Policy 2: Authenticated admins can upload furniture images
-- Only admins can upload new furniture images
CREATE POLICY "Admins can upload furniture images"
ON storage.objects
FOR INSERT
WITH CHECK (
    bucket_id = 'furniture'
    AND (
        -- Allow uploads to images/ folder
        (name LIKE 'images/%')
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

-- Policy 3: Authenticated admins can upload AR 3D models
-- Only admins can upload new 3D model files
CREATE POLICY "Admins can upload AR 3D models"
ON storage.objects
FOR INSERT
WITH CHECK (
    bucket_id = 'furniture'
    AND (
        -- Allow uploads to models/ folder
        (name LIKE 'models/%')
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

-- Policy 4: Authenticated admins can update furniture images
-- Only admins can update/replace existing furniture images
CREATE POLICY "Admins can update furniture images"
ON storage.objects
FOR UPDATE
USING (
    bucket_id = 'furniture'
    AND (
        name LIKE 'images/%'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
)
WITH CHECK (
    bucket_id = 'furniture'
    AND (
        name LIKE 'images/%'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

-- Policy 5: Authenticated admins can update AR 3D models
-- Only admins can update/replace existing 3D model files
CREATE POLICY "Admins can update AR 3D models"
ON storage.objects
FOR UPDATE
USING (
    bucket_id = 'furniture'
    AND (
        name LIKE 'models/%'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
)
WITH CHECK (
    bucket_id = 'furniture'
    AND (
        name LIKE 'models/%'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

-- Policy 6: Authenticated admins can delete furniture images
-- Only admins can delete furniture images
CREATE POLICY "Admins can delete furniture images"
ON storage.objects
FOR DELETE
USING (
    bucket_id = 'furniture'
    AND (
        name LIKE 'images/%'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

-- Policy 7: Authenticated admins can delete AR 3D models
-- Only admins can delete 3D model files
CREATE POLICY "Admins can delete AR 3D models"
ON storage.objects
FOR DELETE
USING (
    bucket_id = 'furniture'
    AND (
        name LIKE 'models/%'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

-- ============================================================================
-- NOTES:
-- ============================================================================
-- 1. The furniture bucket is PUBLIC, meaning anyone can view/download files
--    This is necessary for:
--    - Customers to view product images on the website/app
--    - Customers to download 3D models for AR viewing
--
-- 2. Only authenticated admins can upload/update/delete files
--    This ensures only authorized personnel can manage furniture assets
--
-- 3. File size limit is set to 100MB to accommodate large 3D model files
--
-- 4. The bucket uses folder structure:
--    - images/ - for furniture product images
--    - models/ - for AR 3D model files (GLB/GLTF)
--
-- 5. Allowed MIME types include:
--    - Image formats: JPEG, PNG, WebP, GIF
--    - 3D model formats: GLB (model/gltf-binary), GLTF (application/json)
--
-- ============================================================================


