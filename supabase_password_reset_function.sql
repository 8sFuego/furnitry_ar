-- Function to get user email by phone number for password reset
-- This function bypasses RLS to allow unauthenticated password reset lookups
CREATE OR REPLACE FUNCTION public.get_user_email_by_phone(phone_input TEXT)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    user_email TEXT;
    cleaned_input TEXT;
BEGIN
    -- Validate input
    IF phone_input IS NULL OR phone_input = '' THEN
        RETURN NULL;
    END IF;
    
    -- Clean the input phone number (remove all non-digits)
    cleaned_input := REGEXP_REPLACE(phone_input, '[^0-9]', '', 'g');
    
    -- Normalize: if starts with 63, replace with 0; if 10 digits, add 0
    IF cleaned_input LIKE '63%' AND LENGTH(cleaned_input) = 12 THEN
        cleaned_input := '0' || SUBSTRING(cleaned_input FROM 3);
    ELSIF LENGTH(cleaned_input) = 10 THEN
        cleaned_input := '0' || cleaned_input;
    END IF;
    
    -- Try exact match first (multiple formats)
    BEGIN
        SELECT email INTO user_email
        FROM public.users
        WHERE phone_number IS NOT NULL
          AND (
            phone_number = phone_input
            OR phone_number = cleaned_input
            OR phone_number = REPLACE(phone_input, '+63', '0')
            OR phone_number = REPLACE(phone_input, '63', '0')
            OR phone_number = '+' || cleaned_input
          )
        LIMIT 1;
    EXCEPTION
        WHEN OTHERS THEN
            -- If users table doesn't exist or has issues, return NULL
            RETURN NULL;
    END;
    
    -- If not found, try flexible matching by cleaning stored phone numbers
    IF user_email IS NULL AND cleaned_input IS NOT NULL AND LENGTH(cleaned_input) >= 10 THEN
        BEGIN
            SELECT email INTO user_email
            FROM public.users
            WHERE phone_number IS NOT NULL
              AND REGEXP_REPLACE(phone_number, '[^0-9]', '', 'g') = cleaned_input
            LIMIT 1;
        EXCEPTION
            WHEN OTHERS THEN
                -- Ignore errors in flexible matching
                NULL;
        END;
    END IF;
    
    RETURN user_email;
END;
$$;

-- Grant execute permission to anonymous users for password reset
GRANT EXECUTE ON FUNCTION public.get_user_email_by_phone(TEXT) TO anon, authenticated;

