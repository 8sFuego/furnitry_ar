-- ============================================================================
-- Fabrics Table Migration for FurniTry AR App
-- This migration creates the fabrics table for managing fabric types and materials
-- ============================================================================

-- Enable required extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Fabrics table (for upholstery fabrics, textile materials, etc.)
CREATE TABLE IF NOT EXISTS public.fabrics (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name TEXT NOT NULL UNIQUE,
    description TEXT,
    type TEXT NOT NULL, -- 'cotton', 'leather', 'polyester', 'velvet', 'linen', 'silk', 'wool', 'synthetic', 'other'
    color TEXT, -- Optional color field
    image_url TEXT,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Create index on type for faster filtering
CREATE INDEX IF NOT EXISTS idx_fabrics_type ON public.fabrics(type);
CREATE INDEX IF NOT EXISTS idx_fabrics_is_active ON public.fabrics(is_active);
CREATE INDEX IF NOT EXISTS idx_fabrics_color ON public.fabrics(color);

-- Enable Row Level Security
ALTER TABLE public.fabrics ENABLE ROW LEVEL SECURITY;

-- RLS Policies for fabrics table
-- Allow admins to do everything (using unified users table with role column)
CREATE POLICY "Admins can view all fabrics"
    ON public.fabrics
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

CREATE POLICY "Admins can insert fabrics"
    ON public.fabrics
    FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

CREATE POLICY "Admins can update fabrics"
    ON public.fabrics
    FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

CREATE POLICY "Admins can delete fabrics"
    ON public.fabrics
    FOR DELETE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

-- Function to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_fabrics_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = TIMEZONE('utc'::text, NOW());
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger to automatically update updated_at
CREATE TRIGGER update_fabrics_updated_at
    BEFORE UPDATE ON public.fabrics
    FOR EACH ROW
    EXECUTE FUNCTION update_fabrics_updated_at();

