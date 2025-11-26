-- ============================================================================
-- Function: deduct_furniture_stock
-- Deducts furniture stock for a given order after successful payment submission
-- Run this script in the Supabase SQL editor (schema: public)
-- ============================================================================

CREATE OR REPLACE FUNCTION public.deduct_furniture_stock(
    p_order_id UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_requestor_id UUID := auth.uid();
    v_customer_id UUID;
    v_is_admin BOOLEAN;
    v_item RECORD;
    v_current_stock INTEGER;
BEGIN
    IF v_requestor_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    SELECT customer_id
    INTO v_customer_id
    FROM public.orders
    WHERE id = p_order_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Order % not found', p_order_id;
    END IF;

    -- Check if requestor owns the order or is an admin
    IF v_customer_id <> v_requestor_id THEN
        SELECT EXISTS(
            SELECT 1
            FROM public.users
            WHERE id = v_requestor_id
              AND role IN ('admin', 'super_admin')
              AND is_active = true
        )
        INTO v_is_admin;

        IF NOT v_is_admin THEN
            RAISE EXCEPTION 'Not authorized to update this order';
        END IF;
    END IF;

    FOR v_item IN
        SELECT
            oi.furniture_id,
            oi.quantity
        FROM public.order_items oi
        WHERE oi.order_id = p_order_id
    LOOP
        SELECT stock_quantity
        INTO v_current_stock
        FROM public.furniture
        WHERE id = v_item.furniture_id
        FOR UPDATE;

        IF v_current_stock IS NULL THEN
            RAISE EXCEPTION 'Furniture % not found', v_item.furniture_id;
        END IF;

        IF v_current_stock < v_item.quantity THEN
            RAISE EXCEPTION 'Insufficient stock for furniture %. Available: %, Requested: %',
                v_item.furniture_id, v_current_stock, v_item.quantity;
        END IF;

        UPDATE public.furniture
        SET stock_quantity = stock_quantity - v_item.quantity
        WHERE id = v_item.furniture_id;
    END LOOP;
END;
$$;

GRANT EXECUTE ON FUNCTION public.deduct_furniture_stock(UUID) TO authenticated;

-- ============================================================================
-- End of script
-- ============================================================================

