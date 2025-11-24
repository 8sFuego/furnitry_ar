-- Create table for storing password reset security codes
-- This table stores temporary security codes sent via SMS

CREATE TABLE IF NOT EXISTS public.password_reset_codes (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    phone_number TEXT NOT NULL,
    code TEXT NOT NULL,
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Create index on phone_number for faster lookups
CREATE INDEX IF NOT EXISTS idx_password_reset_codes_phone_number ON public.password_reset_codes(phone_number);

-- Create index on expires_at for cleanup queries
CREATE INDEX IF NOT EXISTS idx_password_reset_codes_expires_at ON public.password_reset_codes(expires_at);

-- Enable Row Level Security (RLS)
ALTER TABLE public.password_reset_codes ENABLE ROW LEVEL SECURITY;

-- Policy: Allow anyone to insert codes (for password reset)
CREATE POLICY "Allow insert password reset codes"
    ON public.password_reset_codes
    FOR INSERT
    WITH CHECK (true);

-- Policy: Allow anyone to read codes (for verification)
CREATE POLICY "Allow read password reset codes"
    ON public.password_reset_codes
    FOR SELECT
    USING (true);

-- Policy: Allow anyone to delete codes (after verification)
CREATE POLICY "Allow delete password reset codes"
    ON public.password_reset_codes
    FOR DELETE
    USING (true);

-- Function to automatically clean up expired codes
CREATE OR REPLACE FUNCTION public.cleanup_expired_codes()
RETURNS void AS $$
BEGIN
    DELETE FROM public.password_reset_codes
    WHERE expires_at < NOW();
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Optional: Create a scheduled job to clean up expired codes
-- This can be done via pg_cron extension if available
-- SELECT cron.schedule('cleanup-expired-codes', '0 * * * *', 'SELECT public.cleanup_expired_codes()');

