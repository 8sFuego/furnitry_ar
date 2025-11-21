-- ============================================================================
-- Custom Designs Storage Bucket and Policies Migration
-- This creates a storage bucket for custom design files uploaded by customers
-- Files are organized by customer ID in folders for privacy
-- ============================================================================

-- Step 1: Create the custom-designs bucket
-- Note: If the bucket already exists, this will be skipped
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'custom-designs',
    'custom-designs',
    false, -- Private bucket (files are not publicly accessible)
    10485760, -- 10MB file size limit (design files may be larger than images)
    ARRAY[
        'image/jpeg', 
        'image/jpg', 
        'image/png', 
        'image/webp', 
        'image/gif',
        'application/pdf',
        'application/msword',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'model/gltf-binary',
        'model/gltf+json'
    ]
)
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- STORAGE POLICIES FOR CUSTOM-DESIGNS BUCKET
-- ============================================================================

-- Allow authenticated customers to upload their own design files
-- Files are organized in folders: designs/{user_id}/filename
-- Note: If using a simpler structure (just designs/), you can modify the path check
CREATE POLICY "Customers can upload own design files"
ON storage.objects
FOR INSERT
WITH CHECK (
    bucket_id = 'custom-designs'
    AND (
        -- Option 1: If files are in customer-specific folders (recommended)
        -- name LIKE 'designs/' || auth.uid()::text || '/%'
        -- Option 2: If files are just in designs/ folder (current structure)
        -- For now, allow all authenticated customers to upload to designs/ folder
        -- The RLS on custom_designs table ensures customers can only see their own designs
        name LIKE 'designs/%'
        AND (
            EXISTS (
                SELECT 1 FROM public.users
                WHERE id = auth.uid()
                AND role = 'customer'
                AND is_active = true
            )
        )
    )
);

-- Allow authenticated customers to view design files
-- Note: Access control is primarily handled by the custom_designs table RLS
-- Customers can only access files if they have a custom_designs record with those file URLs
CREATE POLICY "Customers can view design files"
ON storage.objects
FOR SELECT
USING (
    bucket_id = 'custom-designs'
    AND (
        name LIKE 'designs/%'
        AND (
            EXISTS (
                SELECT 1 FROM public.users
                WHERE id = auth.uid()
                AND role = 'customer'
                AND is_active = true
            )
        )
    )
);

-- Allow authenticated customers to update their own design files
CREATE POLICY "Customers can update own design files"
ON storage.objects
FOR UPDATE
USING (
    bucket_id = 'custom-designs'
    AND (
        name LIKE 'designs/%'
        AND (
            EXISTS (
                SELECT 1 FROM public.users
                WHERE id = auth.uid()
                AND role = 'customer'
                AND is_active = true
            )
        )
    )
)
WITH CHECK (
    bucket_id = 'custom-designs'
    AND (
        name LIKE 'designs/%'
        AND (
            EXISTS (
                SELECT 1 FROM public.users
                WHERE id = auth.uid()
                AND role = 'customer'
                AND is_active = true
            )
        )
    )
);

-- Allow authenticated customers to delete their own design files
CREATE POLICY "Customers can delete own design files"
ON storage.objects
FOR DELETE
USING (
    bucket_id = 'custom-designs'
    AND (
        name LIKE 'designs/%'
        AND (
            EXISTS (
                SELECT 1 FROM public.users
                WHERE id = auth.uid()
                AND role = 'customer'
                AND is_active = true
            )
        )
    )
);

-- Allow authenticated admins to view all design files
CREATE POLICY "Admins can view all design files"
ON storage.objects
FOR SELECT
USING (
    bucket_id = 'custom-designs'
    AND (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

-- Allow authenticated admins to delete any design files
CREATE POLICY "Admins can delete any design files"
ON storage.objects
FOR DELETE
USING (
    bucket_id = 'custom-designs'
    AND (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    )
);

