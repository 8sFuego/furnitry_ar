-- ============================================================================
-- Backfill Warranties for Existing Delivered/Completed Orders
-- Run this script ONCE to create warranties for orders that were delivered
-- before the automatic warranty creation trigger was installed
-- ============================================================================

DO $$
DECLARE
    order_record RECORD;
    order_item_record RECORD;
    delivery_date DATE;
    warranty_start_date DATE;
    warranty_end_date DATE;
    warranty_exists BOOLEAN;
    warranties_created INTEGER := 0;
    orders_processed INTEGER := 0;
BEGIN
    RAISE NOTICE 'Starting warranty backfill for existing delivered/completed orders...';
    
    FOR order_record IN
        SELECT id, customer_id, delivered_at, status, updated_at, created_at
        FROM public.orders
        WHERE status IN ('delivered', 'completed')
          AND NOT EXISTS (
              SELECT 1 FROM public.warranties
              WHERE warranties.order_id = orders.id
          )
        ORDER BY created_at DESC
    LOOP
        orders_processed := orders_processed + 1;
        
        -- Get delivery date - prefer delivered_at, fallback to updated_at or created_at
        IF order_record.delivered_at IS NOT NULL THEN
            delivery_date := order_record.delivered_at::DATE;
        ELSIF order_record.updated_at IS NOT NULL THEN
            delivery_date := order_record.updated_at::DATE;
        ELSE
            delivery_date := order_record.created_at::DATE;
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
                warranties_created := warranties_created + 1;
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
                warranties_created := warranties_created + 1;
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
                warranties_created := warranties_created + 1;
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
                warranties_created := warranties_created + 1;
            END IF;
        END LOOP;
    END LOOP;
    
    RAISE NOTICE 'Warranty backfill completed!';
    RAISE NOTICE 'Orders processed: %', orders_processed;
    RAISE NOTICE 'Warranties created: %', warranties_created;
END $$;

-- ============================================================================
-- End
-- ============================================================================








































