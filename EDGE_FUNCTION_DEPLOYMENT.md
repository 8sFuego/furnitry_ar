# Edge Function Deployment Guide - Model Proxy

This guide explains how to deploy the Edge Function proxy for 3D models to avoid CORS issues on web.

## Prerequisites

1. **Supabase CLI installed**

   **⚠️ Note:** Supabase CLI cannot be installed via `npm install -g`. Use one of these methods:

   **Option A: Using Scoop (Recommended for Windows)**
   ```powershell
   # Install Scoop if you don't have it
   Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
   irm get.scoop.sh | iex
   
   # Install Supabase CLI
   scoop bucket add supabase https://github.com/supabase/scoop-bucket.git
   scoop install supabase
   ```

   **Option B: Using Chocolatey**
   ```powershell
   # Install Chocolatey if you don't have it (run as Administrator)
   # Then install Supabase CLI
   choco install supabase
   ```

   **Option C: Using npx (No installation needed)**
   ```bash
   # Use npx to run commands without installing
   npx supabase@latest login
   npx supabase@latest link --project-ref your-project-ref
   npx supabase@latest functions deploy proxy-model
   ```

   **Option D: Direct Download**
   - Download from: https://github.com/supabase/cli/releases
   - Extract and add to PATH

   **Verify installation:**
   ```bash
   supabase --version
   ```

2. **Supabase project linked**
   ```bash
   supabase login
   supabase link --project-ref your-project-ref
   ```

   To find your project ref:
   - Go to Supabase Dashboard → Settings → General
   - Copy the "Reference ID"

## File Structure

The Edge Function files should be in this structure:

```
supabase/
└── functions/
    ├── _shared/
    │   └── cors.ts          # Shared CORS headers
    └── proxy-model/
        └── index.ts         # Main proxy function
```

## Deployment Steps

### Step 1: Verify Files Exist

Make sure these files exist:
- ✅ `supabase/functions/_shared/cors.ts`
- ✅ `supabase/functions/proxy-model/index.ts`

### Step 2: Deploy the Edge Function

From your project root directory, run:

```bash
supabase functions deploy proxy-model
```

### Step 3: Verify Deployment

After deployment, you should see output like:

```
Deploying function proxy-model...
Function proxy-model deployed successfully!
```

### Step 4: Test the Function

You can test the function using curl or your browser:

```bash
# Replace YOUR_PROJECT_URL with your Supabase project URL
# Replace MODEL_URL with a test model URL from your storage

curl "https://YOUR_PROJECT_URL.supabase.co/functions/v1/proxy-model?url=MODEL_URL"
```

Or test in browser:
```
https://YOUR_PROJECT_URL.supabase.co/functions/v1/proxy-model?url=ENCODED_MODEL_URL
```

## Configuration

### Environment Variables (Optional)

If you need to restrict which domains can access the proxy, you can add environment variables:

```bash
supabase secrets set ALLOWED_ORIGINS=https://yourdomain.com,https://www.yourdomain.com
```

Then update `proxy-model/index.ts` to use the secret:

```typescript
const allowedOrigins = Deno.env.get('ALLOWED_ORIGINS')?.split(',') || ['*']
```

### Function URL

The function will be available at:
```
https://YOUR_PROJECT_URL.supabase.co/functions/v1/proxy-model
```

This URL is automatically used by `ModelUrlHelper.getModelUrl()` in your Flutter code.

## Troubleshooting

### Error: "Function not found"

**Solution:** Make sure you've deployed the function:
```bash
supabase functions deploy proxy-model
```

### Error: "Missing url parameter"

**Solution:** The function requires a `url` query parameter. This is handled automatically by `ModelUrlHelper`, but if testing manually, make sure to include it:
```
?url=ENCODED_URL
```

### Error: "Invalid URL"

**Solution:** The function only accepts Supabase Storage URLs for security. Make sure your model URLs are from Supabase Storage.

### Error: "Failed to fetch model"

**Possible causes:**
1. The model file doesn't exist in storage
2. The storage bucket is private and the file isn't accessible
3. The URL is incorrect

**Solution:** 
- Verify the model URL is correct
- Check that the storage bucket is public or the file has proper access
- Test the direct URL in a browser first

### CORS Still Not Working

**Solution:** 
1. Make sure the Edge Function is deployed
2. Check browser console for errors
3. Verify the function URL is correct in `ModelUrlHelper`
4. Test the function directly to ensure it returns CORS headers

## Updating the Function

If you need to update the function code:

1. Edit `supabase/functions/proxy-model/index.ts`
2. Redeploy:
   ```bash
   supabase functions deploy proxy-model
   ```

## Monitoring

View function logs in Supabase Dashboard:
1. Go to **Edge Functions** in the sidebar
2. Click on **proxy-model**
3. View **Logs** tab

Or via CLI:
```bash
supabase functions logs proxy-model
```

## Security Considerations

1. **URL Validation**: The function only accepts Supabase Storage URLs to prevent abuse
2. **CORS Headers**: Currently set to `*` (allow all origins). For production, consider restricting to your domain
3. **Rate Limiting**: Consider adding rate limiting if you expect high traffic
4. **Authentication**: Currently public. Add authentication if needed:

```typescript
// Add to index.ts
const authHeader = req.headers.get('Authorization')
if (!authHeader) {
  return new Response(
    JSON.stringify({ error: 'Unauthorized' }),
    { headers: corsHeaders, status: 401 }
  )
}
```

## Next Steps

After deployment:

1. ✅ Test the function manually
2. ✅ Run your Flutter web app
3. ✅ Verify 3D models load correctly
4. ✅ Check browser console for any errors

## Rollback

If you need to remove the function:

```bash
supabase functions delete proxy-model
```

Note: This will break model viewing on web until you either:
- Redeploy the function, or
- Configure CORS on Storage buckets directly

## Support

For issues:
1. Check function logs: `supabase functions logs proxy-model`
2. Check browser console for errors
3. Verify the function URL in `ModelUrlHelper.getModelUrl()`
4. Test the function directly with curl

