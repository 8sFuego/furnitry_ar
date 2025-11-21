-- ============================================================================
-- Migration to Role-Based User System
-- This consolidates all user tables (customers, admins, quality_controllers, etc.)
-- into a single 'users' table with role-based access
-- ============================================================================

-- Step 1: Create unified users table
CREATE TABLE IF NOT EXISTS public.users (
    id UUID REFERENCES auth.users(id) PRIMARY KEY,
    email TEXT UNIQUE NOT NULL,
    full_name TEXT NOT NULL,
    phone_number TEXT,
    role TEXT NOT NULL DEFAULT 'customer' CHECK (role IN (
        'customer',
        'admin',
        'super_admin',
        'quality_controller',
        'production_team',
        'delivery_driver'
    )),
    -- Role-specific fields (JSONB for flexibility)
    role_data JSONB DEFAULT '{}'::jsonb,
    -- Common fields
    address TEXT,
    city TEXT,
    state TEXT,
    postal_code TEXT,
    country TEXT DEFAULT 'US',
    avatar_url TEXT,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Step 2: Migrate existing data from separate tables to unified users table
-- Migrate customers
INSERT INTO public.users (id, email, full_name, phone_number, role, address, city, state, postal_code, country, avatar_url, is_active, created_at, updated_at)
SELECT 
    id, 
    email, 
    COALESCE(full_name, ''),
    phone_number, -- Keep NULL if not set
    'customer'::TEXT,
    address, -- Keep NULL if not set
    city, -- Keep NULL if not set
    state, -- Keep NULL if not set
    postal_code, -- Keep NULL if not set
    COALESCE(country, 'US'), -- Default to US if not set
    avatar_url, -- Keep NULL if not set
    true,
    created_at,
    updated_at
FROM public.customers
ON CONFLICT (id) DO UPDATE
SET 
    email = EXCLUDED.email,
    full_name = COALESCE(EXCLUDED.full_name, users.full_name),
    phone_number = COALESCE(EXCLUDED.phone_number, users.phone_number),
    address = COALESCE(EXCLUDED.address, users.address),
    city = COALESCE(EXCLUDED.city, users.city),
    state = COALESCE(EXCLUDED.state, users.state),
    postal_code = COALESCE(EXCLUDED.postal_code, users.postal_code),
    country = COALESCE(EXCLUDED.country, users.country),
    avatar_url = COALESCE(EXCLUDED.avatar_url, users.avatar_url),
    updated_at = EXCLUDED.updated_at;

-- Migrate admins
INSERT INTO public.users (id, email, full_name, phone_number, role, role_data, is_active, created_at, updated_at)
SELECT 
    id,
    email,
    full_name,
    phone_number,
    COALESCE(role, 'admin')::TEXT,
    jsonb_build_object('admin_role', COALESCE(role, 'admin')),
    is_active,
    created_at,
    updated_at
FROM public.admins
ON CONFLICT (id) DO UPDATE
SET 
    role = EXCLUDED.role,
    role_data = EXCLUDED.role_data,
    is_active = EXCLUDED.is_active;

-- Migrate quality_controllers
INSERT INTO public.users (id, email, full_name, phone_number, role, is_active, created_at, updated_at)
SELECT 
    id,
    email,
    full_name,
    phone_number,
    'quality_controller'::TEXT,
    is_active,
    created_at,
    updated_at
FROM public.quality_controllers
ON CONFLICT (id) DO NOTHING;

-- Migrate production_team
INSERT INTO public.users (id, email, full_name, phone_number, role, role_data, is_active, created_at, updated_at)
SELECT 
    id,
    email,
    full_name,
    phone_number,
    'production_team'::TEXT,
    jsonb_build_object('department', department),
    is_active,
    created_at,
    updated_at
FROM public.production_team
ON CONFLICT (id) DO NOTHING;

-- Migrate delivery_drivers
INSERT INTO public.users (id, email, full_name, phone_number, role, role_data, is_active, created_at, updated_at)
SELECT 
    id,
    email,
    full_name,
    phone_number,
    'delivery_driver'::TEXT,
    jsonb_build_object(
        'license_number', license_number,
        'vehicle_info', vehicle_info
    ),
    is_active,
    created_at,
    updated_at
FROM public.delivery_drivers
ON CONFLICT (id) DO NOTHING;

-- Step 3: Enable RLS on users table
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;

-- Step 4: Create RLS policies based on roles

-- Policy: Users can view their own profile
CREATE POLICY "Users can view own profile"
    ON public.users FOR SELECT
    USING (auth.uid() = id);

-- Policy: Users can update their own profile
CREATE POLICY "Users can update own profile"
    ON public.users FOR UPDATE
    USING (auth.uid() = id);

-- Policy: Users can insert their own profile (for registration)
CREATE POLICY "Users can insert own profile"
    ON public.users FOR INSERT
    WITH CHECK (auth.uid() = id);

-- Policy: Admins can view all users
CREATE POLICY "Admins can view all users"
    ON public.users FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Policy: Admins can update all users
CREATE POLICY "Admins can update all users"
    ON public.users FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Step 5: Create helper function to get user role
CREATE OR REPLACE FUNCTION public.get_user_role(user_id UUID DEFAULT auth.uid())
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    user_role TEXT;
BEGIN
    SELECT role INTO user_role
    FROM public.users
    WHERE id = user_id AND is_active = true;
    
    RETURN COALESCE(user_role, 'customer');
END;
$$;

-- Step 6: Create helper function to check if user has role
CREATE OR REPLACE FUNCTION public.has_role(
    required_role TEXT,
    user_id UUID DEFAULT auth.uid()
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    user_role TEXT;
BEGIN
    SELECT role INTO user_role
    FROM public.users
    WHERE id = user_id AND is_active = true;
    
    IF required_role = 'admin' THEN
        RETURN user_role IN ('admin', 'super_admin');
    END IF;
    
    RETURN user_role = required_role;
END;
$$;

-- Step 7: Update handle_new_user trigger to use unified users table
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
        user_phone, -- Can be NULL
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

-- Step 8: Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_users_role ON public.users(role);
CREATE INDEX IF NOT EXISTS idx_users_email ON public.users(email);
CREATE INDEX IF NOT EXISTS idx_users_is_active ON public.users(is_active);
CREATE INDEX IF NOT EXISTS idx_users_role_active ON public.users(role, is_active);

-- Step 9: Grant permissions
GRANT SELECT, INSERT, UPDATE ON public.users TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_user_role(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.has_role(TEXT, UUID) TO authenticated;

-- Step 10: Update foreign key references to point to users table
-- Note: This must be done carefully to avoid breaking existing data

-- Update quality_checks table
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.columns 
               WHERE table_name = 'quality_checks' AND column_name = 'quality_controller_id') THEN
        -- Drop old foreign key constraint
        ALTER TABLE public.quality_checks 
        DROP CONSTRAINT IF EXISTS quality_checks_quality_controller_id_fkey;
        
        -- Add new foreign key to users table
        ALTER TABLE public.quality_checks
        ADD CONSTRAINT quality_checks_quality_controller_id_fkey
        FOREIGN KEY (quality_controller_id) REFERENCES public.users(id) ON DELETE SET NULL;
    END IF;
END $$;

-- Update production_orders table
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.columns 
               WHERE table_name = 'production_orders' AND column_name = 'assigned_to') THEN
        ALTER TABLE public.production_orders 
        DROP CONSTRAINT IF EXISTS production_orders_assigned_to_fkey;
        
        ALTER TABLE public.production_orders
        ADD CONSTRAINT production_orders_assigned_to_fkey
        FOREIGN KEY (assigned_to) REFERENCES public.users(id) ON DELETE SET NULL;
    END IF;
END $$;

-- Update material_requests table
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.columns 
               WHERE table_name = 'material_requests' AND column_name = 'requested_by') THEN
        ALTER TABLE public.material_requests 
        DROP CONSTRAINT IF EXISTS material_requests_requested_by_fkey;
        
        ALTER TABLE public.material_requests
        ADD CONSTRAINT material_requests_requested_by_fkey
        FOREIGN KEY (requested_by) REFERENCES public.users(id) ON DELETE CASCADE;
    END IF;
END $$;

-- Update delivery_assignments table
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.columns 
               WHERE table_name = 'delivery_assignments' AND column_name = 'driver_id') THEN
        ALTER TABLE public.delivery_assignments 
        DROP CONSTRAINT IF EXISTS delivery_assignments_driver_id_fkey;
        
        ALTER TABLE public.delivery_assignments
        ADD CONSTRAINT delivery_assignments_driver_id_fkey
        FOREIGN KEY (driver_id) REFERENCES public.users(id) ON DELETE SET NULL;
    END IF;
END $$;

-- ============================================================================
-- IMPORTANT: After verifying the migration works correctly, you can drop the old tables:
-- 
-- DROP TABLE IF EXISTS public.customers CASCADE;
-- DROP TABLE IF EXISTS public.admins CASCADE;
-- DROP TABLE IF EXISTS public.quality_controllers CASCADE;
-- DROP TABLE IF EXISTS public.production_team CASCADE;
-- DROP TABLE IF EXISTS public.delivery_drivers CASCADE;
-- 
-- However, DO NOT drop them until you've verified:
-- 1. All data migrated correctly
-- 2. All foreign keys updated
-- 3. Application works with new users table
-- 4. All queries updated to use users table
-- ============================================================================

