-- ============================================================================
-- REVERT Organizational Roles Migration
-- This script removes any changes made by organizational_roles_migration.sql
-- ============================================================================

-- ============================================================================
-- IMPORTANT: Check if you actually need to run this!
-- ============================================================================
-- 
-- The original migration likely FAILED because:
-- - It tried to add columns to `public.production_team` table
-- - That table doesn't exist in your setup
-- - So nothing was actually added
--
-- However, if somehow columns were added to `public.production_team` table,
-- this script will remove them.
--
-- ============================================================================

-- ============================================================================
-- 1. REMOVE COLUMNS FROM production_team TABLE (if they exist)
-- ============================================================================

-- Only run this if production_team table exists and has these columns
DO $$ 
BEGIN
    -- Check if production_team table exists
    IF EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_schema = 'public' AND table_name = 'production_team'
    ) THEN
        -- Remove role column if it exists
        IF EXISTS (
            SELECT 1 FROM information_schema.columns 
            WHERE table_name = 'production_team' AND column_name = 'role'
        ) THEN
            ALTER TABLE public.production_team DROP COLUMN role;
            RAISE NOTICE 'Dropped role column from production_team';
        END IF;

        -- Remove supervisor_id column if it exists
        IF EXISTS (
            SELECT 1 FROM information_schema.columns 
            WHERE table_name = 'production_team' AND column_name = 'supervisor_id'
        ) THEN
            ALTER TABLE public.production_team DROP COLUMN supervisor_id;
            RAISE NOTICE 'Dropped supervisor_id column from production_team';
        END IF;

        -- Remove specialization column if it exists
        IF EXISTS (
            SELECT 1 FROM information_schema.columns 
            WHERE table_name = 'production_team' AND column_name = 'specialization'
        ) THEN
            ALTER TABLE public.production_team DROP COLUMN specialization;
            RAISE NOTICE 'Dropped specialization column from production_team';
        END IF;
    ELSE
        RAISE NOTICE 'production_team table does not exist - nothing to revert';
    END IF;
END $$;

-- ============================================================================
-- 2. REMOVE INDEXES (if they exist on production_team table)
-- ============================================================================

DROP INDEX IF EXISTS idx_production_team_role;
DROP INDEX IF EXISTS idx_production_team_supervisor;
DROP INDEX IF EXISTS idx_production_team_specialization;

-- ============================================================================
-- 3. REMOVE COMMENTS (if they exist)
-- ============================================================================

-- Comments are automatically removed when columns are dropped, but we can
-- explicitly remove them if needed (PostgreSQL doesn't have DROP COMMENT IF EXISTS)

-- ============================================================================
-- NOTE ABOUT YOUR users TABLE
-- ============================================================================
--
-- This revert script does NOT touch your `users` table columns:
-- - production_role
-- - supervisor_id  
-- - specialization
-- - department
--
-- These columns in your `users` table are NOT from the organizational_roles
-- migration - they were already in your schema before.
--
-- If you want to remove these from `users` table, you would need a separate
-- script, but I don't recommend it since they're part of your existing schema.
--
-- ============================================================================

