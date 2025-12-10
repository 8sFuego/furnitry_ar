# Supabase Storage CORS Configuration for Model Viewer

## Overview

The `model_viewer_plus` package requires CORS (Cross-Origin Resource Sharing) headers to be properly configured on your Supabase Storage buckets when loading 3D models (GLB/GLTF files) on web platforms.

## Important: Storage CORS vs Edge Functions CORS

**This guide is for Storage CORS**, which is different from Edge Functions CORS:

- **Storage CORS**: Required for loading files (images, 3D models) from Supabase Storage buckets in the browser
- **Edge Functions CORS**: Only needed if you're calling Supabase Edge Functions from the browser (not used in this codebase)

For the `model_viewer_plus` web issue, you only need to configure **Storage CORS** as described below.

## Required CORS Configuration

For web browsers to load 3D models from Supabase Storage, the storage buckets must include the `Access-Control-Allow-Origin: *` header (or specific origins).

## Buckets That Need CORS Configuration

The following buckets store 3D model files and **must** have CORS enabled:

1. **`furniture`** - Stores furniture 3D models (GLB/GLTF files)
2. **`custom-design-models`** - Stores custom design 3D models

## How to Configure CORS in Supabase

### Option 1: Using Supabase Dashboard (Recommended)

1. Go to your Supabase project dashboard
2. Navigate to **Storage** in the left sidebar
3. Click on the bucket you want to configure (e.g., `furniture`)
4. Go to **Settings** tab
5. Scroll down to **CORS Configuration**
6. Add the following CORS rule:

```
Allowed Origins: *
Allowed Methods: GET, HEAD
Allowed Headers: *
Max Age: 3600
```

7. Click **Save**

### Option 2: Using SQL (Advanced)

You can also configure CORS using SQL commands in the Supabase SQL Editor:

```sql
-- Enable CORS for furniture bucket (3D models)
-- Note: This requires Supabase Storage API access

-- For the furniture bucket
-- Go to Storage > Settings > CORS and configure:
-- Origin: *
-- Methods: GET, HEAD
-- Headers: *
-- Max Age: 3600

-- For custom-design-models bucket
-- Same configuration as above
```

### Option 3: Using Supabase CLI

If you have Supabase CLI installed:

```bash
# Update storage CORS configuration
supabase storage update cors <bucket-name> --allowed-origins "*" --allowed-methods "GET,HEAD" --allowed-headers "*"
```

## Verification

After configuring CORS, verify it's working:

1. **Test in Browser Console:**
   ```javascript
   fetch('https://your-project.supabase.co/storage/v1/object/public/furniture/models/your-model.glb', {
     method: 'HEAD'
   })
   .then(response => {
     console.log('CORS Headers:', response.headers.get('Access-Control-Allow-Origin'));
   });
   ```

2. **Check Network Tab:**
   - Open browser DevTools (F12)
   - Go to Network tab
   - Load a page with a 3D model
   - Check the request for the GLB/GLTF file
   - Verify the response includes `Access-Control-Allow-Origin: *` header

## Important Notes

1. **Public vs Private Buckets:**
   - For `model_viewer_plus` to work on web, the 3D model files **must be in public buckets** or have public read access
   - Private buckets with signed URLs may not work with model-viewer web component

2. **Security Consideration:**
   - Using `Access-Control-Allow-Origin: *` allows any website to access your files
   - For production, consider restricting to specific origins:
     ```
     Allowed Origins: https://yourdomain.com, https://www.yourdomain.com
     ```

3. **Content-Type Headers:**
   - Make sure GLB files are uploaded with `Content-Type: model/gltf-binary`
   - GLTF files should use `Content-Type: model/gltf+json` or `application/json`

## Troubleshooting

### Models Not Loading on Web

1. **Check CORS Headers:**
   - Open browser DevTools > Network tab
   - Look for the GLB/GLTF file request
   - Check if `Access-Control-Allow-Origin` header is present

2. **Check Bucket Privacy:**
   - Ensure the bucket is set to **Public** or has public read policies
   - Private buckets require authentication which model-viewer can't handle

3. **Check URL Format:**
   - URLs should be public URLs from `getPublicUrl()`
   - Format: `https://[project].supabase.co/storage/v1/object/public/[bucket]/[path]`

4. **Check Browser Console:**
   - Look for CORS errors like:
     ```
     Access to fetch at '...' from origin '...' has been blocked by CORS policy
     ```

### Common Errors

**Error: "Failed to load model"**
- **Cause:** CORS not configured or bucket is private
- **Solution:** Configure CORS and ensure bucket is public

**Error: "Network request failed"**
- **Cause:** Invalid URL or file doesn't exist
- **Solution:** Verify the URL is correct and file exists in storage

**Error: "CORS policy blocked"**
- **Cause:** Missing or incorrect CORS headers
- **Solution:** Configure CORS as described above

## Current Bucket Configuration Status

Based on the codebase, ensure these buckets have CORS enabled:

- ✅ **furniture** - Used for furniture 3D models (`models/` folder)
- ✅ **custom-design-models** - Used for custom design 3D models

## Edge Functions CORS (Not Required for Model Viewer)

**Note:** Edge Functions CORS is different from Storage CORS and is **not needed** for the model viewer issue. Only configure this if you plan to call Supabase Edge Functions from the browser.

If you need to call Edge Functions from the browser in the future, you'll need to:

1. Create a `_shared/cors.ts` file in your Edge Functions directory:
   ```typescript
   export const corsHeaders = {
     'Access-Control-Allow-Origin': '*',
     'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
   }
   ```

2. Handle OPTIONS requests in your Edge Function:
   ```typescript
   import { corsHeaders } from '../_shared/cors.ts'

   Deno.serve(async (req) => {
     // Handle CORS preflight
     if (req.method === 'OPTIONS') {
       return new Response('ok', { headers: corsHeaders })
     }

     // Your function logic here
     return new Response(JSON.stringify(data), {
       headers: { ...corsHeaders, 'Content-Type': 'application/json' },
       status: 200,
     })
   })
   ```

For more details, see: [Supabase Edge Functions CORS Documentation](https://supabase.com/docs/guides/functions/cors)

## Additional Resources

- [Supabase Storage Documentation](https://supabase.com/docs/guides/storage)
- [Supabase Edge Functions Documentation](https://supabase.com/docs/guides/functions)
- [model_viewer_plus Package](https://pub.dev/packages/model_viewer_plus)
- [MDN CORS Documentation](https://developer.mozilla.org/en-US/docs/Web/HTTP/CORS)

