-- ============================================================================
-- Organizational Chart Roles Migration (Using role_data JSONB)
-- Alternative approach: Store organizational roles in role_data JSONB column
-- ============================================================================

-- ============================================================================
-- 1. UPDATE EXISTING PRODUCTION_TEAM USERS
-- ============================================================================

-- Update existing production_team users to have 'general' production_role in role_data if not set
UPDATE public.users 
SET role_data = COALESCE(role_data, '{}'::jsonb) || 
    jsonb_build_object(
        'production_role', 
        COALESCE((role_data->>'production_role'), 'general')
    )
WHERE role = 'production_team' 
  AND (role_data->>'production_role') IS NULL;

-- ============================================================================
-- 2. HELPER FUNCTIONS FOR ROLE_DATA
-- ============================================================================

-- Function to get production_role from role_data
CREATE OR REPLACE FUNCTION get_production_role(user_id UUID)
RETURNS TEXT AS $$
BEGIN
    RETURN (SELECT role_data->>'production_role' FROM public.users WHERE id = user_id);
END;
$$ LANGUAGE plpgsql;

-- Function to get supervisor_id from role_data (returns UUID as text, convert if needed)
CREATE OR REPLACE FUNCTION get_supervisor_id(user_id UUID)
RETURNS TEXT AS $$
BEGIN
    RETURN (SELECT role_data->>'supervisor_id' FROM public.users WHERE id = user_id);
END;
$$ LANGUAGE plpgsql;

-- Function to update production_role in role_data
CREATE OR REPLACE FUNCTION set_production_role(user_id UUID, new_role TEXT)
RETURNS VOID AS $$
BEGIN
    UPDATE public.users
    SET role_data = COALESCE(role_data, '{}'::jsonb) || jsonb_build_object('production_role', new_role)
    WHERE id = user_id;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- 3. INDEXES FOR JSONB QUERIES
-- ============================================================================

-- Create GIN index for efficient JSONB queries on role_data
CREATE INDEX IF NOT EXISTS idx_users_role_data_gin ON public.users USING GIN (role_data);

-- Create expression index for production_role queries
CREATE INDEX IF NOT EXISTS idx_users_role_data_production_role 
ON public.users ((role_data->>'production_role'))
WHERE role = 'production_team';

-- Create expression index for supervisor_id queries
CREATE INDEX IF NOT EXISTS idx_users_role_data_supervisor 
ON public.users ((role_data->>'supervisor_id'))
WHERE role = 'production_team';

-- ============================================================================
-- 4. COMMENTS
-- ============================================================================

COMMENT ON COLUMN public.users.role_data IS 'JSONB object storing role-specific data. For production_team: {production_role, supervisor_id, specialization, department}';

-- ============================================================================
-- 5. USAGE EXAMPLES
-- ============================================================================

-- Example: Set production_role for a user
-- UPDATE public.users 
-- SET role_data = COALESCE(role_data, '{}'::jsonb) || 
--     '{"production_role": "head_carpenter", "specialization": "woodworking"}'::jsonb
-- WHERE id = 'user-id-here';

-- Example: Set supervisor_id (store as text UUID)
-- UPDATE public.users 
-- SET role_data = COALESCE(role_data, '{}'::jsonb) || 
--     jsonb_build_object('supervisor_id', 'supervisor-user-id-here')
-- WHERE id = 'user-id-here';

-- Example: Query users by production_role
-- SELECT * FROM public.users 
-- WHERE role = 'production_team' 
--   AND role_data->>'production_role' = 'head_carpenter';

-- Example: Query users with their supervisor info
-- SELECT 
--     u.id,
--     u.full_name,
--     u.role_data->>'production_role' as production_role,
--     u.role_data->>'specialization' as specialization,
--     supervisor.full_name as supervisor_name
-- FROM public.users u
-- LEFT JOIN public.users supervisor ON (u.role_data->>'supervisor_id')::uuid = supervisor.id
-- WHERE u.role = 'production_team';

