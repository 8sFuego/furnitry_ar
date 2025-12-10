# Edge Function Authentication Fix

## Issue

The Edge Function was returning `401: Missing authorization header` because Supabase Edge Functions require authentication by default, but the `model-viewer` web component cannot send custom HTTP headers.

## Solution

We've updated the implementation to pass the API key as a query parameter instead of a header, since `model-viewer` can only make simple GET requests.

## Changes Made

### 1. Updated `lib/utils/model_url_helper.dart`

The proxy URL now includes the anon key as a query parameter:
```dart
return '$supabaseUrl/functions/v1/proxy-model?url=$encodedUrl&apikey=$encodedKey';
```

### 2. Updated `supabase/functions/proxy-model/index.ts`

The Edge Function now:
- Accepts API key from query parameter (`?apikey=...`)
- Also accepts API key from headers (for direct API calls)
- Validates the API key before processing
- Returns 401 if API key is missing or invalid

## Security Note

The anon key is safe to expose in the URL because:
- It's already public (used in client-side code)
- It only grants access to public resources
- The Edge Function still validates the URL (only allows Supabase Storage URLs)
- The anon key has limited permissions (defined by your RLS policies)

## Deployment

After making these changes, redeploy the Edge Function:

```powershell
npx supabase@latest functions deploy proxy-model
```

## Testing

After deployment, test the function:

1. **Direct test in browser:**
   ```
   https://YOUR_PROJECT.supabase.co/functions/v1/proxy-model?url=MODEL_URL&apikey=YOUR_ANON_KEY
   ```

2. **In your Flutter app:**
   - The `ModelUrlHelper` automatically includes the API key
   - Models should now load without 401 errors

## Alternative: Make Function Public (Advanced)

If you want to make the function completely public (no auth required), you would need to:

1. Configure the function in Supabase Dashboard
2. Set it to allow anonymous access
3. Remove API key validation from the function code

However, the current approach (using anon key) is more secure and recommended.

