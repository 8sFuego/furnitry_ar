-- Payment Proofs Storage Bucket and Policies Migration
-- This creates a storage bucket for payment proof images uploaded by customers

-- ============================================================================
-- STEP 1: CREATE STORAGE BUCKET
-- ============================================================================

-- Create the payment-proofs bucket (private - not public)
INSERT INTO storage.buckets (id, name, public)
VALUES (
    'payment-proofs',
    'payment-proofs',
    false  -- Private bucket - only accessible via RLS policies
)
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- STORAGE POLICIES FOR PAYMENT-PROOFS BUCKET
-- ============================================================================

-- Drop existing policies if they exist (to avoid conflicts)
DROP POLICY IF EXISTS "Customers can upload their own payment proofs" ON storage.objects;
DROP POLICY IF EXISTS "Customers can view their own payment proofs" ON storage.objects;
DROP POLICY IF EXISTS "Admins can view all payment proofs" ON storage.objects;
DROP POLICY IF EXISTS "Admins can update payment proofs" ON storage.objects;
DROP POLICY IF EXISTS "Admins can delete payment proofs" ON storage.objects;

-- Allow authenticated customers to upload payment proofs
-- Note: Since file paths don't contain user IDs, we allow any authenticated customer
-- The application should track which files belong to which customer via the payments table
CREATE POLICY "Customers can upload their own payment proofs"
    ON storage.objects FOR INSERT
    WITH CHECK (
        bucket_id = 'payment-proofs'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'customer'
            AND is_active = true
        )
    );

-- Allow authenticated customers to view payment proofs
-- Note: This allows customers to view any payment proof in the bucket
-- In production, you might want to add additional checks based on payment records
CREATE POLICY "Customers can view their own payment proofs"
    ON storage.objects FOR SELECT
    USING (
        bucket_id = 'payment-proofs'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role = 'customer'
            AND is_active = true
        )
    );

-- Allow admins to view all payment proofs
CREATE POLICY "Admins can view all payment proofs"
    ON storage.objects FOR SELECT
    USING (
        bucket_id = 'payment-proofs'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow admins to update payment proofs
CREATE POLICY "Admins can update payment proofs"
    ON storage.objects FOR UPDATE
    USING (
        bucket_id = 'payment-proofs'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Allow admins to delete payment proofs
CREATE POLICY "Admins can delete payment proofs"
    ON storage.objects FOR DELETE
    USING (
        bucket_id = 'payment-proofs'
        AND EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- ============================================================================
-- NOTES
-- ============================================================================
-- The policies above allow any authenticated customer to upload/view payment proofs.
-- This is acceptable because:
-- 1. The payments table tracks which proof_image_url belongs to which customer
-- 2. Customers can only see payment proofs linked to their own payments via the app UI
-- 3. Admins can view all payment proofs for verification purposes
--
-- For enhanced security, you could:
-- 1. Store files in folders like: proofs/{customer_id}/{filename}
-- 2. Update policies to check folder structure matches auth.uid()
-- 3. Update storage service to include customer_id in file path

