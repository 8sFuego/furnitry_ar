-- ============================================================================
-- Custom Design Models Bucket Migration
-- Stores GLB/GLTF previews associated with custom design requests
-- ============================================================================

-- Create bucket if it doesn't exist
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'custom-design-models',
    'custom-design-models',
    true, -- public read so customers/admins can preview models
    104857600, -- 100 MB limit
    ARRAY[
        'model/gltf-binary', -- .glb
        'model/gltf+json',   -- .gltf
        'application/octet-stream'
    ]
)
ON CONFLICT (id) DO NOTHING;

-- Allow public SELECT (needed for previews)
CREATE POLICY "Public can view custom design models"
ON storage.objects
FOR SELECT
USING (
    bucket_id = 'custom-design-models'
);

-- Allow admins to upload models
CREATE POLICY "Admins can upload custom design models"
ON storage.objects
FOR INSERT
WITH CHECK (
    bucket_id = 'custom-design-models'
    AND EXISTS (
        SELECT 1 FROM public.users
        WHERE id = auth.uid()
          AND role IN ('admin', 'super_admin')
          AND is_active = true
    )
);

-- Allow admins to update models
CREATE POLICY "Admins can update custom design models"
ON storage.objects
FOR UPDATE
USING (
    bucket_id = 'custom-design-models'
    AND EXISTS (
        SELECT 1 FROM public.users
        WHERE id = auth.uid()
          AND role IN ('admin', 'super_admin')
          AND is_active = true
    )
)
WITH CHECK (
    bucket_id = 'custom-design-models'
    AND EXISTS (
        SELECT 1 FROM public.users
        WHERE id = auth.uid()
          AND role IN ('admin', 'super_admin')
          AND is_active = true
    )
);

-- Allow admins to delete models
CREATE POLICY "Admins can delete custom design models"
ON storage.objects
FOR DELETE
USING (
    bucket_id = 'custom-design-models'
    AND EXISTS (
        SELECT 1 FROM public.users
        WHERE id = auth.uid()
          AND role IN ('admin', 'super_admin')
          AND is_active = true
    )
);

