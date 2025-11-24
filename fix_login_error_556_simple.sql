-- Simple Fix for Login Error 556
-- Run this in Supabase SQL Editor (not Google Cloud Console)

-- Step 1: Ensure handle_new_user function exists with SECURITY DEFINER
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
DECLARE
    user_role TEXT;
    user_full_name TEXT;
    user_phone TEXT;
BEGIN
    -- Get role from metadata, default to 'customer'
    user_role := COALESCE(NEW.raw_user_meta_data->>'role', 'customer');
    user_full_name := COALESCE(NEW.raw_user_meta_data->>'full_name', '');
    user_phone := NEW.raw_user_meta_data->>'phone_number';
    
    -- Insert into unified users table with all available data
    INSERT INTO public.users (id, email, full_name, phone_number, role)
    VALUES (
        NEW.id,
        NEW.email,
        user_full_name,
        user_phone,
        user_role
    )
    ON CONFLICT (id) DO UPDATE
    SET 
        email = EXCLUDED.email,
        full_name = COALESCE(EXCLUDED.full_name, users.full_name),
        phone_number = COALESCE(EXCLUDED.phone_number, users.phone_number),
        role = COALESCE(EXCLUDED.role, users.role);
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Step 2: Create trigger if it doesn't exist
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Step 3: Create missing user profiles for existing auth users
INSERT INTO public.users (id, email, full_name, role, is_active, created_at, updated_at)
SELECT 
    au.id,
    au.email,
    COALESCE(au.raw_user_meta_data->>'full_name', '') as full_name,
    COALESCE(au.raw_user_meta_data->>'role', 'customer')::TEXT as role,
    true as is_active,
    NOW() as created_at,
    NOW() as updated_at
FROM auth.users au
LEFT JOIN public.users u ON au.id = u.id
WHERE u.id IS NULL
ON CONFLICT (id) DO NOTHING;

-- Step 4: Grant permissions
GRANT SELECT, INSERT, UPDATE ON public.users TO authenticated;
GRANT EXECUTE ON FUNCTION public.handle_new_user() TO authenticated;

-- Done!

