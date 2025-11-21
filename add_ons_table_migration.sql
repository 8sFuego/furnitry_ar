-- ============================================================================
-- Add-ons Table Migration for FurniTry AR App
-- This migration creates the add_ons table for managing furniture add-ons
-- Add-ons can be associated with one or multiple furniture types
-- ============================================================================

-- Enable required extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Add-ons table (for furniture accessories and additions)
CREATE TABLE IF NOT EXISTS public.add_ons (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name TEXT NOT NULL UNIQUE,
    description TEXT,
    furniture_types TEXT[] NOT NULL DEFAULT '{}', -- Array of furniture types: 'chair', 'table', 'bed', 'bench', 'drawer'
    price DECIMAL(10, 2), -- Optional price for the add-on
    image_url TEXT,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    CHECK (array_length(furniture_types, 1) > 0) -- Ensure at least one furniture type is selected
);

-- Create indexes for faster filtering
CREATE INDEX IF NOT EXISTS idx_add_ons_furniture_types ON public.add_ons USING GIN(furniture_types); -- GIN index for array searches
CREATE INDEX IF NOT EXISTS idx_add_ons_is_active ON public.add_ons(is_active);
CREATE INDEX IF NOT EXISTS idx_add_ons_price ON public.add_ons(price) WHERE price IS NOT NULL;

-- Enable Row Level Security
ALTER TABLE public.add_ons ENABLE ROW LEVEL SECURITY;

-- RLS Policies for add_ons table
-- Allow admins to do everything (using unified users table with role column)
CREATE POLICY "Admins can view all add-ons"
    ON public.add_ons
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

CREATE POLICY "Admins can insert add-ons"
    ON public.add_ons
    FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

CREATE POLICY "Admins can update add-ons"
    ON public.add_ons
    FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.users
            WHERE id = auth.uid()
            AND role IN ('admin', 'super_admin')
            AND is_active = true
        )
    );

CREATE POLICY "Admins can delete add-ons"
    ON public.add_ons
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
CREATE OR REPLACE FUNCTION update_add_ons_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = TIMEZONE('utc'::text, NOW());
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger to automatically update updated_at
CREATE TRIGGER update_add_ons_updated_at
    BEFORE UPDATE ON public.add_ons
    FOR EACH ROW
    EXECUTE FUNCTION update_add_ons_updated_at();

