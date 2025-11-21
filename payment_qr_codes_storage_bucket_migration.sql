-- Payment QR Codes Storage Bucket and Policies Migration
-- This creates a storage bucket for payment QR code images uploaded by admins

-- ============================================================================
-- STEP 1: CREATE STORAGE BUCKET
-- ============================================================================

-- Create the payment-qr-codes bucket
INSERT INTO storage.buckets (id, name, public)
VALUES (
    'payment-qr-codes',
    'payment-qr-codes',
    true  -- Public read access for QR codes
)
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- STORAGE POLICIES FOR PAYMENT-QR-CODES BUCKET
-- ============================================================================

-- Drop existing policies if they exist (to avoid conflicts)
DROP POLICY IF EXISTS "Admins can upload QR code images" ON storage.objects;
DROP POLICY IF EXISTS "Everyone can view QR code images" ON storage.objects;
DROP POLICY IF EXISTS "Admins can update QR code images" ON storage.objects;
DROP POLICY IF EXISTS "Admins can delete QR code images" ON storage.objects;

-- Allow admins to upload QR code images
CREATE POLICY "Admins can upload QR code images"
    ON storage.objects FOR INSERT
    WITH CHECK (
        bucket_id = 'payment-qr-codes'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow everyone to view QR code images (public read)
CREATE POLICY "Everyone can view QR code images"
    ON storage.objects FOR SELECT
    USING (bucket_id = 'payment-qr-codes');

-- Allow admins to update QR code images
CREATE POLICY "Admins can update QR code images"
    ON storage.objects FOR UPDATE
    USING (
        bucket_id = 'payment-qr-codes'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow admins to delete QR code images
CREATE POLICY "Admins can delete QR code images"
    ON storage.objects FOR DELETE
    USING (
        bucket_id = 'payment-qr-codes'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

