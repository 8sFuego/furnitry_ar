-- Update password_reset_codes table to use phone_number instead of email
-- This migration updates the existing table structure

-- First, check if the table exists and has the old email column
DO $$
BEGIN
    -- Check if email column exists
    IF EXISTS (
        SELECT 1 
        FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'password_reset_codes' 
        AND column_name = 'email'
    ) THEN
        -- Add phone_number column if it doesn't exist
        IF NOT EXISTS (
            SELECT 1 
            FROM information_schema.columns 
            WHERE table_schema = 'public' 
            AND table_name = 'password_reset_codes' 
            AND column_name = 'phone_number'
        ) THEN
            ALTER TABLE public.password_reset_codes 
            ADD COLUMN phone_number TEXT;
        END IF;
        
        -- Migrate data from email to phone_number if possible
        -- Note: This assumes you want to keep existing codes, but they won't have phone numbers
        -- You may want to delete existing codes instead:
        -- DELETE FROM public.password_reset_codes;
        
        -- Drop the old email column
        ALTER TABLE public.password_reset_codes 
        DROP COLUMN IF EXISTS email;
        
        -- Drop old index on email if it exists
        DROP INDEX IF EXISTS idx_password_reset_codes_email;
        
        -- Create new index on phone_number
        CREATE INDEX IF NOT EXISTS idx_password_reset_codes_phone_number 
        ON public.password_reset_codes(phone_number);
        
        -- Make phone_number NOT NULL (optional, uncomment if you want to enforce it)
        -- ALTER TABLE public.password_reset_codes 
        -- ALTER COLUMN phone_number SET NOT NULL;
    END IF;
END $$;

