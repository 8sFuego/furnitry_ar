-- Add order_type column to orders table
-- This allows distinguishing between regular orders and custom design orders

DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'orders' AND column_name = 'order_type'
    ) THEN
        ALTER TABLE public.orders 
        ADD COLUMN order_type TEXT DEFAULT 'regular' 
        CHECK (order_type IN ('regular', 'custom_design'));
    END IF;
END $$;

-- Add custom_design_id to orders table to link custom design orders
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'orders' AND column_name = 'custom_design_id'
    ) THEN
        ALTER TABLE public.orders 
        ADD COLUMN custom_design_id UUID REFERENCES public.custom_designs(id) ON DELETE SET NULL;
    END IF;
END $$;

-- Create index for better query performance
CREATE INDEX IF NOT EXISTS idx_orders_order_type ON public.orders(order_type);
CREATE INDEX IF NOT EXISTS idx_orders_custom_design_id ON public.orders(custom_design_id);


