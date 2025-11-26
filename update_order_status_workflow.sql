-- ============================================================================
-- Order Workflow Status Updates
-- ============================================================================

ALTER TABLE public.orders
ALTER COLUMN status SET DEFAULT 'pending_admin_approval';

UPDATE public.orders
SET status = 'pending_admin_approval'
WHERE status = 'pending' AND requires_production IS NOT NULL;

ALTER TABLE public.orders
  DROP CONSTRAINT IF EXISTS orders_status_check;

ALTER TABLE public.orders
  ADD CONSTRAINT orders_status_check
  CHECK (status IN (
    'pending_admin_approval',
    'pending',
    'waiting_for_production',
    'in_production',
    'waiting_for_qc',
    'ready_for_delivery',
    'out_for_delivery',
    'completed',
    'rejected',
    'cancelled'
  ));

ALTER TABLE public.orders
  DROP CONSTRAINT IF EXISTS orders_production_status_check;

ALTER TABLE public.orders
  ADD CONSTRAINT orders_production_status_check
  CHECK (production_status IN (
    'not_required',
    'pending',
    'in_progress',
    'quality_check',
    'ready_for_delivery',
    'ready_to_ship',
    'completed',
    'on_hold',
    'shipped'
  ));

