-- ============================================================================
-- Organizational Chart Roles Migration for FurniTry AR App
-- This migration sets defaults for organizational chart roles in the users table
-- Columns already exist: production_role, supervisor_id, specialization, department
-- ============================================================================

-- ============================================================================
-- 1. SET DEFAULT production_role FOR EXISTING PRODUCTION_TEAM USERS
-- ============================================================================

-- Update existing production_team users to have 'general' production_role if null
UPDATE public.users 
SET production_role = 'general' 
WHERE role = 'production_team' 
  AND production_role IS NULL;

-- ============================================================================
-- 2. INDEXES (Already exist in your schema, but safe to run)
-- ============================================================================

-- These indexes already exist in your schema, but CREATE INDEX IF NOT EXISTS is safe
CREATE INDEX IF NOT EXISTS idx_users_production_role ON public.users(production_role);
CREATE INDEX IF NOT EXISTS idx_users_supervisor ON public.users(supervisor_id);
CREATE INDEX IF NOT EXISTS idx_users_specialization ON public.users(specialization);
CREATE INDEX IF NOT EXISTS idx_users_department ON public.users(department);

-- ============================================================================
-- 3. COMMENTS
-- ============================================================================

COMMENT ON COLUMN public.users.production_role IS 'Specific role in production for users with role=production_team: head_carpenter, carpenter, carver, head_polisher, polisher, sander, or general';
COMMENT ON COLUMN public.users.supervisor_id IS 'ID of supervisor user (e.g., Head Carpenter supervises Carpenters and Carvers). Foreign key to users(id).';
COMMENT ON COLUMN public.users.specialization IS 'Area of specialization: woodworking, upholstery, finishing, carving, polishing, sanding';
COMMENT ON COLUMN public.users.department IS 'Department assignment: woodworking, upholstery, finishing, etc.';

-- ============================================================================
-- 4. ORGANIZATIONAL STRUCTURE NOTES
-- ============================================================================

-- Organizational Chart Structure (using separate columns):
-- 
-- Owner
--   └── Manager
--       ├── Admin (users with role='admin' or 'super_admin')
--       ├── Human Resource Personnel (users with role='admin' or separate role)
--       ├── Driver (users with role='delivery_driver')
--       ├── Head Carpenter (users with role='production_team' AND production_role='head_carpenter')
--       │   ├── Carver (users with role='production_team' AND production_role='carver', supervisor_id = head_carpenter user id)
--       │   └── Carpenter (users with role='production_team' AND production_role='carpenter', supervisor_id = head_carpenter user id)
--       ├── Quality Controller (users with role='quality_controller')
--       │   └── Sander (users with role='production_team' AND production_role='sander', reports to QC via assignment)
--       └── Head Polisher (users with role='production_team' AND production_role='head_polisher')
--           └── Polisher (users with role='production_team' AND production_role='polisher', supervisor_id = head_polisher user id)
--
-- Note: 
-- - The main `role` column identifies the high-level role (customer, admin, production_team, quality_controller, delivery_driver)
-- - The `production_role` column specifies the specific job for production_team members
-- - The `supervisor_id` field has a foreign key constraint to users(id) for referential integrity
-- - Quality Controller supervision of Sanders is handled through production order assignments

-- ============================================================================
-- 5. USAGE EXAMPLES
-- ============================================================================

-- Example 1: Assign a user as Head Carpenter
-- UPDATE public.users 
-- SET production_role = 'head_carpenter',
--     specialization = 'woodworking',
--     department = 'woodworking'
-- WHERE id = 'user-id-here' AND role = 'production_team';

-- Example 2: Assign a Carpenter with a supervisor
-- UPDATE public.users 
-- SET production_role = 'carpenter',
--     supervisor_id = 'head-carpenter-user-id'::uuid,
--     specialization = 'woodworking',
--     department = 'woodworking'
-- WHERE id = 'carpenter-user-id' AND role = 'production_team';

-- Example 3: Query users by production_role
-- SELECT * FROM public.users 
-- WHERE role = 'production_team' 
--   AND production_role = 'head_carpenter';

-- Example 4: Query users with their supervisor info
-- SELECT 
--     u.id,
--     u.full_name,
--     u.production_role,
--     u.specialization,
--     supervisor.full_name as supervisor_name
-- FROM public.users u
-- LEFT JOIN public.users supervisor ON u.supervisor_id = supervisor.id
-- WHERE u.role = 'production_team';

-- Example 5: Get all carpenters supervised by a specific head carpenter
-- SELECT * FROM public.users 
-- WHERE role = 'production_team'
--   AND production_role = 'carpenter'
--   AND supervisor_id = 'head-carpenter-user-id'::uuid;
