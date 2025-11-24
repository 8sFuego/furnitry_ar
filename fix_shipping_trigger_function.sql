-- ============================================================================
-- Fix Shipping Trigger Function
-- This migration updates the trigger function to include shipping_method
-- which is a required NOT NULL field in the shipping table
-- ============================================================================

-- Update the trigger function to include shipping_method
CREATE OR REPLACE FUNCTION public.create_shipping_on_order_confirmed()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.status = 'confirmed' AND OLD.status != 'confirmed' THEN
        INSERT INTO public.shipping (
            order_id,
            shipping_method,
            shipping_address,
            shipping_cost,
            status
        )
        VALUES (
            NEW.id,
            'standard', -- Default shipping method, can be updated later by admin
            NEW.shipping_address,
            COALESCE(NEW.shipping_cost, 0),
            'pending'
        )
        ON CONFLICT (order_id) DO NOTHING;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

