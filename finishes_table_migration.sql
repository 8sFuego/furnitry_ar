-- ============================================================================
-- Finishes Table Migration for FurniTry AR App
-- This migration creates the finishes table for managing finishes applied to materials
-- Finishes rely on materials (e.g., "Oak Wood with Clear Varnish")
-- ============================================================================

-- Enable required extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Finishes table (finish treatments applied to materials)
CREATE TABLE IF NOT EXISTS public.finishes (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name TEXT NOT NULL,
    description TEXT,
    material_id UUID REFERENCES public.materials(id) ON DELETE CASCADE NOT NULL,
    finish_type TEXT NOT NULL, -- 'varnish', 'stain', 'paint', 'lacquer', 'oil', 'wax', 'powder_coating', 'anodizing', 'other'
    image_url TEXT,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    UNIQUE(material_id, name) -- Prevent duplicate finish names for the same material
);

-- Create indexes for faster filtering and joins
CREATE INDEX IF NOT EXISTS idx_finishes_material_id ON public.finishes(material_id);
CREATE INDEX IF NOT EXISTS idx_finishes_finish_type ON public.finishes(finish_type);
CREATE INDEX IF NOT EXISTS idx_finishes_is_active ON public.finishes(is_active);

-- Enable Row Level Security
ALTER TABLE public.finishes ENABLE ROW LEVEL SECURITY;

-- RLS Policies for finishes table
-- Allow admins to do everything (using unified users table with role column)
CREATE POLICY "Admins can view all finishes"
    ON public.finishes
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

CREATE POLICY "Admins can insert finishes"
    ON public.finishes
    FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

CREATE POLICY "Admins can update finishes"
    ON public.finishes
    FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

CREATE POLICY "Admins can delete finishes"
    ON public.finishes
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
CREATE OR REPLACE FUNCTION update_finishes_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = TIMEZONE('utc'::text, NOW());
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger to automatically update updated_at
CREATE TRIGGER update_finishes_updated_at
    BEFORE UPDATE ON public.finishes
    FOR EACH ROW
    EXECUTE FUNCTION update_finishes_updated_at();

