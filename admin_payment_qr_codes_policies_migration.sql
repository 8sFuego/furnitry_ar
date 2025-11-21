-- Admin RLS Policies for Payment QR Codes
-- This adds policies to allow admins to manage payment QR codes

-- Drop existing policies if they exist (to avoid conflicts)
DROP POLICY IF EXISTS "Admins can view all payment QR codes" ON public.payment_qr_codes;
DROP POLICY IF EXISTS "Admins can insert payment QR codes" ON public.payment_qr_codes;
DROP POLICY IF EXISTS "Admins can update payment QR codes" ON public.payment_qr_codes;
DROP POLICY IF EXISTS "Admins can delete payment QR codes" ON public.payment_qr_codes;

-- Add admin policies for payment_qr_codes table
-- Using unified users table (with role column)

CREATE POLICY "Admins can view all payment QR codes"
    ON public.payment_qr_codes FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
        OR is_active = true  -- Public can view active QR codes
    );

CREATE POLICY "Admins can insert payment QR codes"
    ON public.payment_qr_codes FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

CREATE POLICY "Admins can update payment QR codes"
    ON public.payment_qr_codes FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

CREATE POLICY "Admins can delete payment QR codes"
    ON public.payment_qr_codes FOR DELETE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

