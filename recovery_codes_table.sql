-- Recovery Codes Table
-- This table stores recovery codes that users can generate to reset their password

CREATE TABLE IF NOT EXISTS public.recovery_codes (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES public.users(id) ON DELETE CASCADE NOT NULL,
    code TEXT NOT NULL,
    used BOOLEAN DEFAULT false NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    used_at TIMESTAMP WITH TIME ZONE,
    CONSTRAINT unique_code UNIQUE (code)
);

-- Index for faster lookups
CREATE INDEX IF NOT EXISTS idx_recovery_codes_user_id ON public.recovery_codes(user_id);
CREATE INDEX IF NOT EXISTS idx_recovery_codes_code ON public.recovery_codes(code);
CREATE INDEX IF NOT EXISTS idx_recovery_codes_used ON public.recovery_codes(used);

-- Row Level Security (RLS)
ALTER TABLE public.recovery_codes ENABLE ROW LEVEL SECURITY;

-- Policy: Users can view their own recovery codes
CREATE POLICY "Users can view own recovery codes"
    ON public.recovery_codes FOR SELECT
    USING (auth.uid() = user_id);

-- Policy: Users can insert their own recovery codes
CREATE POLICY "Users can insert own recovery codes"
    ON public.recovery_codes FOR INSERT
    WITH CHECK (auth.uid() = user_id);

-- Policy: Users can update their own recovery codes (to mark as used)
CREATE POLICY "Users can update own recovery codes"
    ON public.recovery_codes FOR UPDATE
    USING (auth.uid() = user_id);

-- Policy: Allow public to verify recovery codes for password reset (but not view other data)
-- This is needed for the forgot password flow
CREATE POLICY "Public can verify recovery codes"
    ON public.recovery_codes FOR SELECT
    USING (true);

-- Policy: Allow public to mark recovery codes as used during password reset
CREATE POLICY "Public can mark recovery codes as used"
    ON public.recovery_codes FOR UPDATE
    USING (true)
    WITH CHECK (true);

