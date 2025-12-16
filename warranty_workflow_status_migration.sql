-- ============================================================================
-- Warranty Workflow Status Enhancement Migration
-- ============================================================================
-- This migration adds customer confirmation step to warranty workflow
-- and enhances status tracking for warranty claims
-- ============================================================================

-- ============================================================================
-- 1. ADD NEW STATUS TO WARRANTY_CLAIMS
-- ============================================================================
-- Add 'awaiting_customer_confirmation' status for customer confirmation step

ALTER TABLE public.warranty_claims 
DROP CONSTRAINT IF EXISTS warranty_claims_status_check;

ALTER TABLE public.warranty_claims 
ADD CONSTRAINT warranty_claims_status_check 
CHECK (status = ANY (ARRAY[
  'submitted'::text, 
  'under_review'::text, 
  'approved'::text, 
  'rejected'::text, 
  'in_progress'::text, 
  'awaiting_customer_confirmation'::text,  -- NEW: After return delivery, before customer confirms
  'resolved'::text, 
  'closed'::text
]));

-- ============================================================================
-- 2. ADD OPTIONAL TRACKING FIELDS
-- ============================================================================

-- Track when customer confirms warranty return
ALTER TABLE public.warranty_claims 
ADD COLUMN IF NOT EXISTS customer_confirmed_at TIMESTAMP WITH TIME ZONE;

-- Track return delivery assignment for warranty claim
ALTER TABLE public.warranty_claims 
ADD COLUMN IF NOT EXISTS return_delivery_assignment_id UUID REFERENCES public.delivery_assignments(id);

-- ============================================================================
-- 3. UPDATE TRIGGER FUNCTION: resolve_warranty_claim()
-- ============================================================================
-- Change to set status to 'awaiting_customer_confirmation' instead of 'resolved'

CREATE OR REPLACE FUNCTION public.resolve_warranty_claim()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- Only proceed if delivery is complete and this is a warranty return
    IF NEW.status = 'delivered' 
       AND NEW.warranty_claim_id IS NOT NULL
       AND (OLD.status IS NULL OR OLD.status != 'delivered')
       AND NEW.shipping_method = 'warranty_return'
    THEN
        -- Update warranty claim to awaiting customer confirmation (NOT resolved yet)
        UPDATE public.warranty_claims
        SET 
            status = 'awaiting_customer_confirmation',  -- CHANGED: Was 'resolved', now awaiting confirmation
            return_delivery_assignment_id = NEW.id,    -- Track return assignment
            updated_at = NOW()
        WHERE id = NEW.warranty_claim_id
        AND status != 'awaiting_customer_confirmation';  -- Only update if not already set
    END IF;
    
    RETURN NEW;
END;
$$;

-- ============================================================================
-- 4. ADD INDEX FOR PERFORMANCE
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_warranty_claims_return_assignment 
ON public.warranty_claims(return_delivery_assignment_id);

CREATE INDEX IF NOT EXISTS idx_warranty_claims_customer_confirmation 
ON public.warranty_claims(status) 
WHERE status = 'awaiting_customer_confirmation';

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

-- VERIFICATION QUERIES:
-- 1. Check that new status is allowed:
--    SELECT constraint_name, check_clause 
--    FROM information_schema.check_constraints 
--    WHERE constraint_name = 'warranty_claims_status_check';
--    (Should include 'awaiting_customer_confirmation')
--
-- 2. Check that new columns exist:
--    SELECT column_name FROM information_schema.columns 
--    WHERE table_name = 'warranty_claims' 
--    AND column_name IN ('customer_confirmed_at', 'return_delivery_assignment_id');
--    (Should return 2 rows)
--
-- 3. Test warranty claim status update:
--    UPDATE warranty_claims 
--    SET status = 'awaiting_customer_confirmation' 
--    WHERE id = 'YOUR_CLAIM_ID';
--    (Should succeed)



























