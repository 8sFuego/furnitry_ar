# Edge Function Proxy - Quick Start Guide

## ✅ What's Been Done

1. ✅ Created Edge Function files:
   - `supabase/functions/_shared/cors.ts` - Shared CORS headers
   - `supabase/functions/proxy-model/index.ts` - Model proxy function

2. ✅ Created Flutter helper utility:
   - `lib/utils/model_url_helper.dart` - Automatically uses proxy on web

3. ✅ Updated all ModelViewer usages:
   - `lib/screens/admin/custom_design_detail_screen.dart`
   - `lib/screens/custom_design_detail_screen.dart`
   - `lib/screens/admin/furniture_management_screen.dart`

## 🚀 Next Steps

### 1. Install Supabase CLI (if not already installed)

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

**Option B: Using npx (No installation needed - Easiest)**
```bash
# Use npx to run commands without installing globally
npx supabase@latest login
npx supabase@latest link --project-ref YOUR_PROJECT_REF
npx supabase@latest functions deploy proxy-model
```

**Option C: Using Chocolatey**
```powershell
choco install supabase
```

**Verify installation:**
```bash
supabase --version
```

### 2. Login to Supabase

**If using npx:**
```bash
npx supabase@latest login
```

**If installed via Scoop/Chocolatey:**
```bash
supabase login
```

### 3. Link Your Project

**Get your project ref from Supabase Dashboard → Settings → General**

**If using npx:**
```bash
npx supabase@latest link --project-ref YOUR_PROJECT_REF
```

**If installed via Scoop/Chocolatey:**
```bash
supabase link --project-ref YOUR_PROJECT_REF
```

### 4. Deploy the Edge Function

**If using npx:**
```bash
npx supabase@latest functions deploy proxy-model
```

**If installed via Scoop/Chocolatey:**
```bash
supabase functions deploy proxy-model
```

### 5. Test Your App

Run your Flutter web app and verify 3D models load correctly!

```bash
flutter run -d chrome
```

## 📝 How It Works

- **On Web**: Models are automatically proxied through the Edge Function (no CORS issues)
- **On Mobile**: Models use direct URLs (no proxy needed)

The `ModelUrlHelper.getModelUrl()` automatically handles this for you!

## 🔍 Verify It's Working

1. Open your Flutter web app
2. Navigate to a page with a 3D model
3. Check browser DevTools → Network tab
4. Look for requests to `/functions/v1/proxy-model`
5. Models should load without CORS errors

## ❌ Troubleshooting

**Function not found?**
- Make sure you deployed: `supabase functions deploy proxy-model`

**Still getting CORS errors?**
- Check function logs: `supabase functions logs proxy-model`
- Verify the function URL in browser console
- Test function directly: `https://YOUR_PROJECT.supabase.co/functions/v1/proxy-model?url=MODEL_URL`

**Models not loading?**
- Check that model URLs are valid Supabase Storage URLs
- Verify storage buckets are public or accessible
- Check browser console for specific errors

## 📚 Full Documentation

See `EDGE_FUNCTION_DEPLOYMENT.md` for detailed deployment instructions and troubleshooting.

