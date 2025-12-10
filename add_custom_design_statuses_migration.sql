-- ============================================================================
-- ADD MISSING CUSTOM DESIGN STATUSES MIGRATION
-- ============================================================================
-- This migration adds the missing statuses ('reviewing', 'in_production', 'completed')
-- to the custom_designs.status CHECK constraint to match the UI requirements.
-- ============================================================================

-- Step 1: Drop the existing CHECK constraint
-- ============================================================================
ALTER TABLE public.custom_designs 
DROP CONSTRAINT IF EXISTS custom_designs_status_check;

-- Step 2: Add the new CHECK constraint with all required statuses
-- ============================================================================
ALTER TABLE public.custom_designs
ADD CONSTRAINT custom_designs_status_check 
CHECK (status = ANY (ARRAY[
  'pending'::text,
  'reviewing'::text,      -- NEW: Admin is reviewing the design
  'approved'::text,
  'rejected'::text,
  'cancelled'::text,
  'in_production'::text,  -- NEW: Design is in production (after order created)
  'completed'::text       -- NEW: Design/order is completed
]));

-- Step 3: Add comment explaining the status flow
-- ============================================================================
COMMENT ON COLUMN public.custom_designs.status IS 
'Design status flow: pending → reviewing → approved → (order created) → in_production → completed. 
Can also be rejected or cancelled at any point.';

-- Step 4: Create function to sync custom_designs.status when order status changes
-- ============================================================================
CREATE OR REPLACE FUNCTION public.sync_custom_design_status_from_order()
RETURNS TRIGGER AS $$
DECLARE
    custom_design_id_val UUID;
    new_design_status TEXT;
BEGIN
    -- Only process custom design orders
    IF NEW.order_type != 'custom_design' OR NEW.custom_design_id IS NULL THEN
        RETURN NEW;
    END IF;
    
    custom_design_id_val := NEW.custom_design_id;
    
    -- Map order status to custom design status
    CASE NEW.status
        WHEN 'in_production' THEN
            new_design_status := 'in_production';
        WHEN 'completed' THEN
            new_design_status := 'completed';
        WHEN 'cancelled' THEN
            new_design_status := 'cancelled';
        WHEN 'rejected' THEN
            new_design_status := 'rejected';
        ELSE
            -- For other statuses, don't change custom design status
            -- It should remain at 'approved' until production starts
            RETURN NEW;
    END CASE;
    
    -- Update custom design status if it's different
    IF new_design_status IS NOT NULL THEN
        UPDATE public.custom_designs
        SET 
            status = new_design_status,
            updated_at = TIMEZONE('utc'::text, NOW())
        WHERE id = custom_design_id_val
          AND status != new_design_status
          -- Don't downgrade from completed
          AND NOT (status = 'completed' AND new_design_status != 'completed')
          -- Don't change if already rejected/cancelled (unless order is also rejected/cancelled)
          AND NOT (
            (status = 'rejected' OR status = 'cancelled') 
            AND new_design_status != 'rejected' 
            AND new_design_status != 'cancelled'
          );
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Step 5: Create trigger to sync custom design status when order status changes
-- ============================================================================
DROP TRIGGER IF EXISTS sync_custom_design_status_trigger ON public.orders;
CREATE TRIGGER sync_custom_design_status_trigger
    AFTER UPDATE OF status ON public.orders
    FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status)
    EXECUTE FUNCTION public.sync_custom_design_status_from_order();

COMMENT ON FUNCTION public.sync_custom_design_status_from_order() IS 
'Syncs custom_designs.status when orders.status changes for custom design orders. 
Maps: in_production → in_production, completed → completed, cancelled → cancelled, rejected → rejected.';

-- ============================================================================
-- VERIFICATION QUERIES
-- ============================================================================
-- Run these queries to verify the migration:

-- 1. Check constraint exists
-- SELECT conname, pg_get_constraintdef(oid) 
-- FROM pg_constraint 
-- WHERE conrelid = 'public.custom_designs'::regclass 
-- AND conname = 'custom_designs_status_check';

-- 2. Test that new statuses are accepted
-- UPDATE public.custom_designs SET status = 'reviewing' WHERE id = (SELECT id FROM public.custom_designs LIMIT 1);
-- UPDATE public.custom_designs SET status = 'in_production' WHERE id = (SELECT id FROM public.custom_designs LIMIT 1);
-- UPDATE public.custom_designs SET status = 'completed' WHERE id = (SELECT id FROM public.custom_designs LIMIT 1);

-- 3. Test that invalid status is rejected
-- UPDATE public.custom_designs SET status = 'invalid_status' WHERE id = (SELECT id FROM public.custom_designs LIMIT 1);
-- (This should fail)

-- ============================================================================
-- AFFECTED USERS & SERVICES
-- ============================================================================
-- 
-- ✅ AFFECTED SERVICES (Already using these statuses):
-- 1. AdminCustomDesignService.getCustomDesignStats()
--    - Counts designs by status including 'reviewing', 'in_production', 'completed'
--    - File: lib/services/admin_custom_design_service.dart (lines 263, 267, 268)
--
-- 2. AdminCustomDesignService.updateDesignStatus()
--    - Updates design status (now supports all 7 statuses)
--    - File: lib/services/admin_custom_design_service.dart (line 77)
--
-- 3. AdminCustomDesignService.getAllCustomDesigns()
--    - Filters by status (now supports all 7 statuses)
--    - File: lib/services/admin_custom_design_service.dart (line 8)
--
-- ✅ AFFECTED UI SCREENS:
-- 1. CustomDesignsManagementScreen
--    - Dropdown shows all 7 statuses
--    - File: lib/screens/admin/custom_designs_management_screen.dart (lines 111-117)
--
-- 2. CustomDesignDetailScreen
--    - Status dropdown shows all 7 statuses
--    - File: lib/screens/admin/custom_design_detail_screen.dart (lines 989-996)
--
-- ✅ AFFECTED USERS:
-- 1. Admin
--    - Can now set status to 'reviewing' when reviewing designs
--    - Can set status to 'in_production' when order is in production
--    - Can set status to 'completed' when order is completed
--
-- 2. Customer
--    - Can see updated status in their custom design list
--    - Status will reflect actual progress (reviewing → approved → in_production → completed)
--
-- ✅ NO BREAKING CHANGES:
-- - Existing statuses ('pending', 'approved', 'rejected', 'cancelled') remain valid
-- - All existing data remains valid
-- - Code already expects these statuses, just database was missing them
--
-- ============================================================================
-- STATUS FLOW EXPLANATION
-- ============================================================================
--
-- Custom Design Status Flow:
-- 1. 'pending' - Customer submits design
-- 2. 'reviewing' - Admin is reviewing the design (NEW)
-- 3. 'approved' - Admin approves design, sets price
-- 4. (Customer accepts price and creates order)
-- 5. 'in_production' - Order is in production (NEW)
-- 6. 'completed' - Order is completed and delivered (NEW)
--
-- Alternative paths:
-- - 'rejected' - Admin rejects design (can happen from 'pending' or 'reviewing')
-- - 'cancelled' - Design/order cancelled (can happen at any stage)
--
-- ============================================================================
-- END OF MIGRATION
-- ============================================================================

