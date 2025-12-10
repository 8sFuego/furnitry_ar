-- ============================================================================
-- Auto Warranty Creation Migration for FurniTry AR App
-- Automatically creates warranties when order status changes to 'delivered' or 'completed'
-- Creates 4 warranty tiers per order item:
-- 1. 7-Day Replacement Warranty
-- 2. 30-Day Functional Warranty
-- 3. 6-Month Structural Warranty
-- 4. 1-Year Manufacturer Warranty
-- ============================================================================

-- ============================================================================
-- PART 1: Update warranty_type constraint to include new warranty types
-- ============================================================================

-- Drop existing constraint if it exists
ALTER TABLE public.warranties 
DROP CONSTRAINT IF EXISTS warranties_warranty_type_check;

-- Add new constraint with all warranty types
ALTER TABLE public.warranties
ADD CONSTRAINT warranties_warranty_type_check 
CHECK (warranty_type IN (
    'standard', 
    'extended', 
    'premium',
    'replacement',      -- 7-Day Replacement Warranty
    'functional',      -- 30-Day Functional Warranty
    'structural',       -- 6-Month Structural Warranty
    'manufacturer'      -- 1-Year Manufacturer Warranty
));

-- ============================================================================
-- PART 2: Create function to automatically create warranties for delivered orders
-- ============================================================================

CREATE OR REPLACE FUNCTION public.create_warranties_for_delivered_order()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    order_item_record RECORD;
    delivery_date DATE;
    warranty_start_date DATE;
    warranty_end_date DATE;
    warranty_exists BOOLEAN;
BEGIN
    -- Process when status changes to 'delivered' or 'completed'
    -- Also check if order was already delivered/completed but warranties don't exist
    IF (NEW.status IN ('delivered', 'completed') AND (OLD.status IS NULL OR OLD.status NOT IN ('delivered', 'completed')))
       OR (NEW.status IN ('delivered', 'completed') AND NOT EXISTS (
           SELECT 1 FROM public.warranties WHERE order_id = NEW.id LIMIT 1
       )) THEN
        -- Get delivery date from delivered_at or use current date
        IF NEW.delivered_at IS NOT NULL THEN
            delivery_date := NEW.delivered_at::DATE;
        ELSE
            delivery_date := CURRENT_DATE;
            -- Update delivered_at if it's null
            UPDATE public.orders 
            SET delivered_at = NOW() 
            WHERE id = NEW.id;
        END IF;
        
        warranty_start_date := delivery_date;
        
        -- Loop through all order items for this order
        FOR order_item_record IN
            SELECT 
                oi.id as order_item_id,
                oi.furniture_id,
                oi.furniture_name,
                NEW.customer_id,
                NEW.id as order_id
            FROM public.order_items oi
            WHERE oi.order_id = NEW.id
        LOOP
            -- Create 7-Day Replacement Warranty
            SELECT NOT EXISTS(
                SELECT 1 FROM public.warranties
                WHERE order_id = order_item_record.order_id
                  AND order_item_id = order_item_record.order_item_id
                  AND warranty_type = 'replacement'
            ) INTO warranty_exists;
            
            IF warranty_exists THEN
                warranty_end_date := warranty_start_date + INTERVAL '7 days';
                INSERT INTO public.warranties (
                    order_id,
                    order_item_id,
                    customer_id,
                    furniture_id,
                    warranty_type,
                    warranty_period_months,
                    warranty_start_date,
                    warranty_end_date,
                    coverage_description,
                    terms_and_conditions,
                    status
                ) VALUES (
                    order_item_record.order_id,
                    order_item_record.order_item_id,
                    order_item_record.customer_id,
                    order_item_record.furniture_id,
                    'replacement',
                    1, -- Approximate 0.23 months, stored as 1 for display
                    warranty_start_date,
                    warranty_end_date,
                    'Covers replacement or repair within 7 days if: item arrives damaged, visible factory defects, wrong item or missing parts, major scratches/dents/cracks, furniture does not match photos/specifications. Excludes: change of mind, damage caused by misuse or assembly error.',
                    '7-Day Replacement Warranty - Valid for 7 days from delivery date. Contact support immediately if you notice any issues covered under this warranty.',
                    'active'
                );
            END IF;
            
            -- Create 30-Day Functional Warranty
            SELECT NOT EXISTS(
                SELECT 1 FROM public.warranties
                WHERE order_id = order_item_record.order_id
                  AND order_item_id = order_item_record.order_item_id
                  AND warranty_type = 'functional'
            ) INTO warranty_exists;
            
            IF warranty_exists THEN
                warranty_end_date := warranty_start_date + INTERVAL '30 days';
                INSERT INTO public.warranties (
                    order_id,
                    order_item_id,
                    customer_id,
                    furniture_id,
                    warranty_type,
                    warranty_period_months,
                    warranty_start_date,
                    warranty_end_date,
                    coverage_description,
                    terms_and_conditions,
                    status
                ) VALUES (
                    order_item_record.order_id,
                    order_item_record.order_item_id,
                    order_item_record.customer_id,
                    order_item_record.furniture_id,
                    'functional',
                    1, -- 1 month
                    warranty_start_date,
                    warranty_end_date,
                    'Covers early-use issues such as: wobbly or unstable legs, misaligned parts, drawer slide problems, loose screws or joints, early wood warping. If the issue can be repaired, a service will be provided. If not, replacement applies.',
                    '30-Day Functional Warranty - Valid for 30 days from delivery date. Covers functional issues that appear during early use.',
                    'active'
                );
            END IF;
            
            -- Create 6-Month Structural Warranty
            SELECT NOT EXISTS(
                SELECT 1 FROM public.warranties
                WHERE order_id = order_item_record.order_id
                  AND order_item_id = order_item_record.order_item_id
                  AND warranty_type = 'structural'
            ) INTO warranty_exists;
            
            IF warranty_exists THEN
                warranty_end_date := warranty_start_date + INTERVAL '6 months';
                INSERT INTO public.warranties (
                    order_id,
                    order_item_id,
                    customer_id,
                    furniture_id,
                    warranty_type,
                    warranty_period_months,
                    warranty_start_date,
                    warranty_end_date,
                    coverage_description,
                    terms_and_conditions,
                    status
                ) VALUES (
                    order_item_record.order_id,
                    order_item_record.order_item_id,
                    order_item_record.customer_id,
                    order_item_record.furniture_id,
                    'structural',
                    6, -- 6 months
                    warranty_start_date,
                    warranty_end_date,
                    'Covers the main structure of the furniture: broken frame or joints, cracked or detached wood panels, damaged slats or support beams (beds), hardware defects (hinges, slides, connectors). Does not cover: damage caused by water, moisture, heat, or overloading, natural wear and tear.',
                    '6-Month Structural Warranty - Valid for 6 months from delivery date. Covers structural defects and hardware issues.',
                    'active'
                );
            END IF;
            
            -- Create 1-Year Manufacturer Warranty
            SELECT NOT EXISTS(
                SELECT 1 FROM public.warranties
                WHERE order_id = order_item_record.order_id
                  AND order_item_id = order_item_record.order_item_id
                  AND warranty_type = 'manufacturer'
            ) INTO warranty_exists;
            
            IF warranty_exists THEN
                warranty_end_date := warranty_start_date + INTERVAL '1 year';
                INSERT INTO public.warranties (
                    order_id,
                    order_item_id,
                    customer_id,
                    furniture_id,
                    warranty_type,
                    warranty_period_months,
                    warranty_start_date,
                    warranty_end_date,
                    coverage_description,
                    terms_and_conditions,
                    status
                ) VALUES (
                    order_item_record.order_id,
                    order_item_record.order_item_id,
                    order_item_record.customer_id,
                    order_item_record.furniture_id,
                    'manufacturer',
                    12, -- 12 months
                    warranty_start_date,
                    warranty_end_date,
                    'Applies to long-term construction and material defects: structural failure under normal use, severe warping or cracking, rusting of metal parts (if product is rust-resistant), defective welding or joinery. Does not include: damage from accidents, drops, or improper handling, exposure to weather or outdoor use (unless product is outdoor-rated), stains, discoloration, or surface fading due to normal use.',
                    '1-Year Manufacturer Warranty - Valid for 1 year from delivery date. Covers long-term construction and material defects under normal use conditions.',
                    'active'
                );
            END IF;
        END LOOP;
    END IF;
    
    RETURN NEW;
END;
$$;

-- ============================================================================
-- PART 3: Create trigger to automatically create warranties
-- ============================================================================

-- Drop existing trigger if it exists
DROP TRIGGER IF EXISTS trigger_create_warranties_on_delivery ON public.orders;

-- Create trigger that fires when order status changes to 'delivered' or 'completed'
CREATE TRIGGER trigger_create_warranties_on_delivery
    AFTER UPDATE OF status ON public.orders
    FOR EACH ROW
    WHEN (NEW.status IN ('delivered', 'completed') AND (OLD.status IS NULL OR OLD.status NOT IN ('delivered', 'completed')))
    EXECUTE FUNCTION public.create_warranties_for_delivered_order();

-- ============================================================================
-- PART 4: Grant necessary permissions
-- ============================================================================

-- Grant execute permission on the function
GRANT EXECUTE ON FUNCTION public.create_warranties_for_delivered_order() TO authenticated;
GRANT EXECUTE ON FUNCTION public.create_warranties_for_delivered_order() TO service_role;

-- ============================================================================
-- PART 5: Create warranties for existing delivered/completed orders (BACKFILL)
-- ============================================================================

-- This will create warranties for orders that are already delivered/completed
-- Run this ONCE to backfill warranties for existing orders
DO $$
DECLARE
    order_record RECORD;
    order_item_record RECORD;
    delivery_date DATE;
    warranty_start_date DATE;
    warranty_end_date DATE;
    warranty_exists BOOLEAN;
BEGIN
    FOR order_record IN
        SELECT id, customer_id, delivered_at, status, updated_at
        FROM public.orders
        WHERE status IN ('delivered', 'completed')
          AND NOT EXISTS (
              SELECT 1 FROM public.warranties
              WHERE warranties.order_id = orders.id
          )
    LOOP
        -- Get delivery date
        IF order_record.delivered_at IS NOT NULL THEN
            delivery_date := order_record.delivered_at::DATE;
        ELSE
            -- Use updated_at or created_at as fallback
            delivery_date := COALESCE(order_record.updated_at::DATE, CURRENT_DATE);
        END IF;
        
        warranty_start_date := delivery_date;
        
        -- Loop through order items
        FOR order_item_record IN
            SELECT 
                oi.id as order_item_id,
                oi.furniture_id
            FROM public.order_items oi
            WHERE oi.order_id = order_record.id
        LOOP
            -- Create 7-Day Replacement Warranty
            SELECT NOT EXISTS(
                SELECT 1 FROM public.warranties
                WHERE order_id = order_record.id
                  AND order_item_id = order_item_record.order_item_id
                  AND warranty_type = 'replacement'
            ) INTO warranty_exists;
            
            IF warranty_exists THEN
                warranty_end_date := warranty_start_date + INTERVAL '7 days';
                INSERT INTO public.warranties (
                    order_id, order_item_id, customer_id, furniture_id,
                    warranty_type, warranty_period_months, warranty_start_date, warranty_end_date,
                    coverage_description, terms_and_conditions, status
                ) VALUES (
                    order_record.id, order_item_record.order_item_id, order_record.customer_id, order_item_record.furniture_id,
                    'replacement', 1, warranty_start_date, warranty_end_date,
                    'Covers replacement or repair within 7 days if: item arrives damaged, visible factory defects, wrong item or missing parts, major scratches/dents/cracks, furniture does not match photos/specifications. Excludes: change of mind, damage caused by misuse or assembly error.',
                    '7-Day Replacement Warranty - Valid for 7 days from delivery date. Contact support immediately if you notice any issues covered under this warranty.',
                    'active'
                );
            END IF;
            
            -- Create 30-Day Functional Warranty
            SELECT NOT EXISTS(
                SELECT 1 FROM public.warranties
                WHERE order_id = order_record.id
                  AND order_item_id = order_item_record.order_item_id
                  AND warranty_type = 'functional'
            ) INTO warranty_exists;
            
            IF warranty_exists THEN
                warranty_end_date := warranty_start_date + INTERVAL '30 days';
                INSERT INTO public.warranties (
                    order_id, order_item_id, customer_id, furniture_id,
                    warranty_type, warranty_period_months, warranty_start_date, warranty_end_date,
                    coverage_description, terms_and_conditions, status
                ) VALUES (
                    order_record.id, order_item_record.order_item_id, order_record.customer_id, order_item_record.furniture_id,
                    'functional', 1, warranty_start_date, warranty_end_date,
                    'Covers early-use issues such as: wobbly or unstable legs, misaligned parts, drawer slide problems, loose screws or joints, early wood warping. If the issue can be repaired, a service will be provided. If not, replacement applies.',
                    '30-Day Functional Warranty - Valid for 30 days from delivery date. Covers functional issues that appear during early use.',
                    'active'
                );
            END IF;
            
            -- Create 6-Month Structural Warranty
            SELECT NOT EXISTS(
                SELECT 1 FROM public.warranties
                WHERE order_id = order_record.id
                  AND order_item_id = order_item_record.order_item_id
                  AND warranty_type = 'structural'
            ) INTO warranty_exists;
            
            IF warranty_exists THEN
                warranty_end_date := warranty_start_date + INTERVAL '6 months';
                INSERT INTO public.warranties (
                    order_id, order_item_id, customer_id, furniture_id,
                    warranty_type, warranty_period_months, warranty_start_date, warranty_end_date,
                    coverage_description, terms_and_conditions, status
                ) VALUES (
                    order_record.id, order_item_record.order_item_id, order_record.customer_id, order_item_record.furniture_id,
                    'structural', 6, warranty_start_date, warranty_end_date,
                    'Covers the main structure of the furniture: broken frame or joints, cracked or detached wood panels, damaged slats or support beams (beds), hardware defects (hinges, slides, connectors). Does not cover: damage caused by water, moisture, heat, or overloading, natural wear and tear.',
                    '6-Month Structural Warranty - Valid for 6 months from delivery date. Covers structural defects and hardware issues.',
                    'active'
                );
            END IF;
            
            -- Create 1-Year Manufacturer Warranty
            SELECT NOT EXISTS(
                SELECT 1 FROM public.warranties
                WHERE order_id = order_record.id
                  AND order_item_id = order_item_record.order_item_id
                  AND warranty_type = 'manufacturer'
            ) INTO warranty_exists;
            
            IF warranty_exists THEN
                warranty_end_date := warranty_start_date + INTERVAL '1 year';
                INSERT INTO public.warranties (
                    order_id, order_item_id, customer_id, furniture_id,
                    warranty_type, warranty_period_months, warranty_start_date, warranty_end_date,
                    coverage_description, terms_and_conditions, status
                ) VALUES (
                    order_record.id, order_item_record.order_item_id, order_record.customer_id, order_item_record.furniture_id,
                    'manufacturer', 12, warranty_start_date, warranty_end_date,
                    'Applies to long-term construction and material defects: structural failure under normal use, severe warping or cracking, rusting of metal parts (if product is rust-resistant), defective welding or joinery. Does not include: damage from accidents, drops, or improper handling, exposure to weather or outdoor use (unless product is outdoor-rated), stains, discoloration, or surface fading due to normal use.',
                    '1-Year Manufacturer Warranty - Valid for 1 year from delivery date. Covers long-term construction and material defects under normal use conditions.',
                    'active'
                );
            END IF;
        END LOOP;
    END LOOP;
END $$;

-- ============================================================================
-- End
-- ============================================================================

