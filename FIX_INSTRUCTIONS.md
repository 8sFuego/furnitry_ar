# Fix Instructions: Data Not Showing in App

## Problem Identified
Your user exists in `public.users` and has data (20 warranties, etc.), but the app shows empty screens. This means **the app's authenticated user ID doesn't match the user ID where your data is stored**.

## Current Situation
- **Your Data User ID**: `553e76f8-380d-4484-a28d-17c9d30effc2`
- **Your Email**: `charisseuy92@gmail.com`
- **Your Name**: `Charisse Uy`
- **You have**: 20 warranties (and likely other data)

## Next Steps

### Step 1: Run the Diagnostic Query
Run `NEXT_STEP_DIAGNOSTIC.sql` in Supabase SQL Editor to check:
1. What is your current authenticated user ID (`auth.uid()`)
2. Does it match your data user ID (`553e76f8-380d-4484-a28d-17c9d30effc2`)
3. What email is associated with your current auth user

### Step 2: Choose Your Solution

#### Solution A: Log in with the Correct Account (RECOMMENDED)
If your data belongs to `charisseuy92@gmail.com`, simply:
1. **Log out** of the app
2. **Log back in** with the email `charisseuy92@gmail.com`
3. Your data should now appear

This is the safest option because it doesn't modify any data.

#### Solution B: Move Data to Current Account
If you want to keep using your current logged-in account and move the data to it:

1. **First, verify the mismatch** by running Step 3 of `NEXT_STEP_DIAGNOSTIC.sql`
2. **If IDs don't match**, run these UPDATE queries (uncomment them in the diagnostic file):

```sql
-- Replace '553e76f8-380d-4484-a28d-17c9d30effc2' with your data user ID from the diagnostic
UPDATE public.addresses 
SET user_id = auth.uid() 
WHERE user_id = '553e76f8-380d-4484-a28d-17c9d30effc2'::uuid;

UPDATE public.orders 
SET customer_id = auth.uid() 
WHERE customer_id = '553e76f8-380d-4484-a28d-17c9d30effc2'::uuid;

UPDATE public.custom_designs 
SET customer_id = auth.uid() 
WHERE customer_id = '553e76f8-380d-4484-a28d-17c9d30effc2'::uuid;

UPDATE public.warranties 
SET customer_id = auth.uid() 
WHERE customer_id = '553e76f8-380d-4484-a28d-17c9d30effc2'::uuid;

UPDATE public.payments 
SET customer_id = auth.uid() 
WHERE customer_id = '553e76f8-380d-4484-a28d-17c9d30effc2'::uuid;
```

⚠️ **Warning**: This will move all data from the old user ID to your current user ID. Make sure you want to do this!

## Why This Happened
This typically happens when:
1. You created data with one account
2. You're now logged in with a different account
3. Or the user record in `public.users` wasn't created when you signed up

## Verification
After applying the fix, verify it worked by running:

```sql
-- Check if you now have data
SELECT 
    'Addresses' as table_name,
    COUNT(*) as count
FROM public.addresses 
WHERE user_id = auth.uid()
UNION ALL
SELECT 
    'Orders' as table_name,
    COUNT(*) as count
FROM public.orders 
WHERE customer_id = auth.uid()
UNION ALL
SELECT 
    'Custom Designs' as table_name,
    COUNT(*) as count
FROM public.custom_designs 
WHERE customer_id = auth.uid()
UNION ALL
SELECT 
    'Warranties' as table_name,
    COUNT(*) as count
FROM public.warranties 
WHERE customer_id = auth.uid();
```

All counts should be greater than 0 if the fix worked.
