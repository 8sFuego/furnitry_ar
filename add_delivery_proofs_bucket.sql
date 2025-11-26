-- ============================================================================
-- Storage bucket for delivery proof uploads
-- ============================================================================

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'delivery-proofs',
    'delivery-proofs',
    true,
    10485760, -- 10MB
    ARRAY['image/jpeg', 'image/png', 'image/heic']
)
ON CONFLICT (id) DO NOTHING;

-- Allow anyone to view proof urls (public bucket)
DROP POLICY IF EXISTS "Delivery proofs public read" ON storage.objects;
CREATE POLICY "Delivery proofs public read"
    ON storage.objects
    FOR SELECT
    USING (bucket_id = 'delivery-proofs');

-- Allow authenticated drivers/admins to upload proofs
DROP POLICY IF EXISTS "Delivery proofs write" ON storage.objects;
CREATE POLICY "Delivery proofs write"
    ON storage.objects
    FOR INSERT
    WITH CHECK (
        bucket_id = 'delivery-proofs'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
              AND role IN ('delivery_driver', 'admin', 'super_admin')
        )
    );

-- ============================================================================
-- End
-- ============================================================================

