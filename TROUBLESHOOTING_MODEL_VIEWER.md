# Troubleshooting Model Viewer on Web

## Current Status

Based on your terminal output, the code is working correctly:
- ✅ Proxy URL is being generated: `https://jzxplueozbrkalcqsvwf.supabase.co/functions/v1/proxy-model?url=...`
- ✅ ModelViewer is receiving the URL
- ⚠️ Edge Function needs to be deployed

## Step 1: Deploy the Edge Function

The HTML encoding you see (`https:&#47;&#47;`) is just how it appears in the terminal - the actual HTML is correct. But you need to deploy the Edge Function first:

```powershell
# Using npx (no installation needed)
npx supabase@latest login
npx supabase@latest link --project-ref YOUR_PROJECT_REF
npx supabase@latest functions deploy proxy-model
```

## Step 2: Verify Deployment

After deploying, test the function directly in your browser:

```
https://jzxplueozbrkalcqsvwf.supabase.co/functions/v1/proxy-model?url=https%3A%2F%2Fjzxplueozbrkalcqsvwf.supabase.co%2Fstorage%2Fv1%2Fobject%2Fpublic%2Ffurniture%2Fmodels%2F1764137064897_model.glb
```

You should see:
- **If deployed correctly**: The GLB file downloads or displays
- **If not deployed**: 404 error or "Function not found"

## Step 3: Check Browser Console

1. Open your Flutter web app
2. Open browser DevTools (F12)
3. Go to **Console** tab
4. Look for errors related to:
   - CORS
   - Network requests
   - Model loading

## Common Issues

### Issue 1: "Function not found" or 404

**Cause:** Edge Function not deployed

**Solution:**
```powershell
npx supabase@latest functions deploy proxy-model
```

### Issue 2: "Failed to fetch model"

**Cause:** The model file doesn't exist or bucket is private

**Solution:**
- Verify the model URL is correct
- Check that the storage bucket is public
- Test the direct URL: `https://jzxplueozbrkalcqsvwf.supabase.co/storage/v1/object/public/furniture/models/1764137064897_model.glb`

### Issue 3: CORS errors still appearing

**Cause:** Edge Function not returning CORS headers correctly

**Solution:**
1. Check function logs:
   ```powershell
   npx supabase@latest functions logs proxy-model
   ```
2. Verify the function code in `supabase/functions/proxy-model/index.ts`
3. Make sure `corsHeaders` is imported correctly

### Issue 4: Model loads but doesn't display

**Cause:** Content-Type header issue

**Solution:**
- Check browser Network tab
- Verify the response has `Content-Type: model/gltf-binary` for GLB files
- Check function logs for errors

### Issue 5: HTML encoding in terminal

**What you see:** `https:&#47;&#47;`

**Reality:** This is just how HTML is displayed in the terminal. The actual HTML sent to the browser is correct.

**Verify:** Check the browser's Network tab - the actual request URL should be correct.

## Testing Checklist

- [ ] Edge Function deployed successfully
- [ ] Function URL accessible (test in browser)
- [ ] Direct model URL accessible (test in browser)
- [ ] Browser console shows no CORS errors
- [ ] Network tab shows successful request to proxy
- [ ] Model displays in the viewer

## Quick Test

1. **Test Edge Function:**
   ```
   https://jzxplueozbrkalcqsvwf.supabase.co/functions/v1/proxy-model?url=https%3A%2F%2Fjzxplueozbrkalcqsvwf.supabase.co%2Fstorage%2Fv1%2Fobject%2Fpublic%2Ffurniture%2Fmodels%2F1764137064897_model.glb
   ```

2. **Test Direct Model URL:**
   ```
   https://jzxplueozbrkalcqsvwf.supabase.co/storage/v1/object/public/furniture/models/1764137064897_model.glb
   ```

3. **Check Browser Console:**
   - Open DevTools (F12)
   - Go to Console tab
   - Look for errors

## Next Steps

1. Deploy the Edge Function (see above)
2. Refresh your Flutter web app
3. Check browser console for any errors
4. Verify the model loads

If you still have issues after deploying, check the function logs and browser console for specific error messages.

