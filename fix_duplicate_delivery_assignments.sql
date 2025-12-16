-- ============================================================================
-- Fix Duplicate Delivery Assignments for Warranty Claims
-- ============================================================================
-- This migration adds a unique constraint to prevent duplicate delivery
-- assignments for the same warranty claim and shipping method combination.
-- ============================================================================

-- ============================================================================
-- 1. ADD UNIQUE CONSTRAINT FOR WARRANTY ASSIGNMENTS
-- ============================================================================
-- Prevent duplicate warranty pickup/return assignments for the same claim
-- Note: This allows multiple assignments per order_id (for regular + warranty),
-- but prevents duplicate warranty assignments for the same claim

-- First, clean up any existing duplicates (keep the most recent one)
WITH duplicates AS (
    SELECT 
        id,
        warranty_claim_id,
        shipping_method,
        ROW_NUMBER() OVER (
            PARTITION BY warranty_claim_id, shipping_method 
            ORDER BY created_at DESC
        ) as rn
    FROM public.delivery_assignments
    WHERE warranty_claim_id IS NOT NULL
)
DELETE FROM public.delivery_assignments
WHERE id IN (
    SELECT id FROM duplicates WHERE rn > 1
);

-- Add unique constraint for warranty assignments
-- This ensures one pickup and one return assignment per warranty claim
CREATE UNIQUE INDEX IF NOT EXISTS idx_delivery_assignments_warranty_unique
ON public.delivery_assignments(warranty_claim_id, shipping_method)
WHERE warranty_claim_id IS NOT NULL 
  AND shipping_method IN ('warranty_pickup', 'warranty_return');

-- ============================================================================
-- 2. ADD INDEX FOR PERFORMANCE
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_delivery_assignments_warranty_claim_id 
ON public.delivery_assignments(warranty_claim_id)
WHERE warranty_claim_id IS NOT NULL;

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

-- VERIFICATION:
-- 1. Check that unique constraint exists:
--    SELECT indexname, indexdef 
--    FROM pg_indexes 
--    WHERE tablename = 'delivery_assignments' 
--    AND indexname = 'idx_delivery_assignments_warranty_unique';
--    (Should return 1 row)
--
-- 2. Test duplicate prevention:
--    -- Try to insert duplicate warranty pickup (should fail)
--    INSERT INTO delivery_assignments (order_id, warranty_claim_id, shipping_method, shipping_address, status)
--    VALUES ('ORDER_ID', 'CLAIM_ID', 'warranty_pickup', '{}', 'assigned');
--    -- Run same INSERT again - should fail with unique constraint violation



























