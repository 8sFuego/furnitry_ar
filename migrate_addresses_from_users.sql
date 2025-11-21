-- ============================================================================
-- Migrate Address Data from users table to addresses table
-- This moves address fields from users table to the new addresses table
-- Handles cases where address columns may or may not exist
-- ============================================================================

-- Check if address columns exist in users table and migrate if they do
DO $$
BEGIN
    -- Check if address column exists
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'users' 
        AND column_name = 'address'
    ) THEN
        -- Migrate existing address data from users table to addresses table
        -- Only create address if user has address data
        INSERT INTO public.addresses (
            user_id,
            label,
            full_name,
            phone_number,
            address_line1,
            city,
            state,
            postal_code,
            country,
            is_default
        )
        SELECT 
            id as user_id,
            'Home' as label,
            full_name,
            phone_number,
            COALESCE(address, '') as address_line1,
            COALESCE(city, '') as city,
            COALESCE(state, '') as state,
            COALESCE(postal_code, '') as postal_code,
            COALESCE(country, 'US') as country,
            true as is_default -- Set as default since it's the only one
        FROM public.users
        WHERE (
            address IS NOT NULL AND address != ''
            OR city IS NOT NULL AND city != ''
            OR state IS NOT NULL AND state != ''
            OR postal_code IS NOT NULL AND postal_code != ''
        )
        AND NOT EXISTS (
            SELECT 1 FROM public.addresses WHERE user_id = users.id
        )
        ON CONFLICT DO NOTHING;
        
        RAISE NOTICE 'Address data migrated from users table to addresses table';
    ELSE
        RAISE NOTICE 'No address columns found in users table. Skipping migration.';
    END IF;
END $$;

-- Note: If you had address columns in users table and want to remove them after migration:
-- ALTER TABLE public.users DROP COLUMN IF EXISTS address;
-- ALTER TABLE public.users DROP COLUMN IF EXISTS city;
-- ALTER TABLE public.users DROP COLUMN IF EXISTS state;
-- ALTER TABLE public.users DROP COLUMN IF EXISTS postal_code;
-- ALTER TABLE public.users DROP COLUMN IF EXISTS country;

