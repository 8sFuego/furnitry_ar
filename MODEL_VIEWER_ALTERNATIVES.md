# Alternative Solutions for 3D Model Viewer on Web

This document outlines alternative approaches to handle 3D model viewing on web without requiring direct CORS configuration on Supabase Storage.

## Current Approach

**Current:** Using `model_viewer_plus` with direct Supabase Storage URLs (requires CORS configuration)

## Alternative Solutions

### Option 1: CORS Proxy via Supabase Edge Function ⭐ **Recommended**

Create a Supabase Edge Function that acts as a proxy, fetching the model file and adding CORS headers.

#### Advantages:
- ✅ No need to configure CORS on Storage buckets
- ✅ Can add authentication/authorization
- ✅ Can cache models
- ✅ Works with private buckets

#### Implementation:

1. **Create Edge Function** (`supabase/functions/proxy-model/index.ts`):

```typescript
import { corsHeaders } from '../_shared/cors.ts'

Deno.serve(async (req) => {
  // Handle CORS preflight
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    const url = new URL(req.url)
    const modelUrl = url.searchParams.get('url')
    
    if (!modelUrl) {
      return new Response(
        JSON.stringify({ error: 'Missing url parameter' }),
        { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 400 }
      )
    }

    // Fetch the model from Supabase Storage
    const response = await fetch(modelUrl)
    const modelData = await response.arrayBuffer()

    // Return with CORS headers
    return new Response(modelData, {
      headers: {
        ...corsHeaders,
        'Content-Type': response.headers.get('Content-Type') || 'model/gltf-binary',
        'Cache-Control': 'public, max-age=3600',
      },
      status: 200,
    })
  } catch (error) {
    return new Response(
      JSON.stringify({ error: error.message }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 500 }
    )
  }
})
```

2. **Create shared CORS file** (`supabase/functions/_shared/cors.ts`):

```typescript
export const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}
```

3. **Update Flutter code to use proxy:**

```dart
// In your storage service or model viewer widget
String getProxiedModelUrl(String originalUrl) {
  if (kIsWeb) {
    // Use Edge Function proxy on web
    final supabaseUrl = SupabaseConfig.supabaseUrl;
    final encodedUrl = Uri.encodeComponent(originalUrl);
    return '$supabaseUrl/functions/v1/proxy-model?url=$encodedUrl';
  }
  // Use direct URL on mobile
  return originalUrl;
}

// Usage
ModelViewer(
  src: getProxiedModelUrl(_previewModelUrl!),
  autoRotate: true,
  cameraControls: true,
  backgroundColor: Colors.white,
  ar: false,
)
```

#### Deploy Edge Function:

```bash
supabase functions deploy proxy-model
```

---

### Option 2: Use Alternative Package (`o3d`)

Switch to the `o3d` package which may handle CORS differently.

#### Advantages:
- ✅ Different implementation might work better
- ✅ Simpler API

#### Disadvantages:
- ⚠️ Still requires CORS headers on the server
- ⚠️ Less mature than `model_viewer_plus`
- ⚠️ iOS limitations on iOS 16+

#### Implementation:

1. **Add to `pubspec.yaml`:**
```yaml
dependencies:
  o3d: ^1.0.0
```

2. **Replace ModelViewer:**
```dart
import 'package:o3d/o3d.dart';

O3d(
  controller: O3dController(
    src: _previewModelUrl!,
    autoRotate: true,
    cameraControls: true,
  ),
)
```

**Note:** This still requires CORS headers, so it doesn't solve the root issue.

---

### Option 3: Use iframe with Separate Viewer Page

Create a separate HTML page that loads the model and embed it in an iframe.

#### Advantages:
- ✅ Complete control over CORS handling
- ✅ Can use any 3D viewer library
- ✅ Works around Flutter web limitations

#### Disadvantages:
- ⚠️ More complex setup
- ⚠️ iframe communication needed
- ⚠️ Less integrated with Flutter UI

#### Implementation:

1. **Create viewer HTML** (`web/model-viewer.html`):

```html
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <script type="module" src="https://ajax.googleapis.com/ajax/libs/model-viewer/3.3.0/model-viewer.min.js"></script>
  <style>
    body, model-viewer {
      width: 100%;
      height: 100%;
      margin: 0;
      padding: 0;
    }
  </style>
</head>
<body>
  <model-viewer
    id="viewer"
    src=""
    camera-controls
    auto-rotate
    style="width: 100%; height: 100%; background-color: white;">
  </model-viewer>
  <script>
    // Get model URL from query parameter
    const urlParams = new URLSearchParams(window.location.search);
    const modelUrl = urlParams.get('url');
    if (modelUrl) {
      document.getElementById('viewer').src = decodeURIComponent(modelUrl);
    }
  </script>
</body>
</html>
```

2. **Use HtmlElementView in Flutter:**

```dart
import 'dart:html' as html;
import 'package:flutter/foundation.dart' show kIsWeb;

Widget _buildModelViewer(String modelUrl) {
  if (kIsWeb) {
    final encodedUrl = Uri.encodeComponent(modelUrl);
    return HtmlElementView(
      viewType: 'iframe',
      onPlatformViewCreated: (int viewId) {
        // Configure iframe
      },
    );
  } else {
    return ModelViewer(
      src: modelUrl,
      autoRotate: true,
      cameraControls: true,
      backgroundColor: Colors.white,
      ar: false,
    );
  }
}
```

**Note:** This approach is complex and not recommended unless other options don't work.

---

### Option 4: Host Models on CDN with CORS

Move 3D models to a CDN that already has CORS configured (e.g., Cloudflare, AWS CloudFront).

#### Advantages:
- ✅ CDN handles CORS automatically
- ✅ Better performance
- ✅ No code changes needed

#### Disadvantages:
- ⚠️ Additional service/cost
- ⚠️ Need to sync models between Supabase and CDN
- ⚠️ More complex deployment

#### Implementation:

1. Upload models to CDN (Cloudflare R2, AWS S3, etc.)
2. Configure CDN CORS policy
3. Update model URLs in database to point to CDN

---

### Option 5: Use Signed URLs with CORS Proxy

Generate signed URLs from Supabase and proxy them through Edge Function.

#### Advantages:
- ✅ Works with private buckets
- ✅ Time-limited access
- ✅ Secure

#### Implementation:

Similar to Option 1, but generate signed URLs first:

```dart
// Generate signed URL
final signedUrl = await _supabase.storage
    .from('furniture')
    .createSignedUrl('models/model.glb', 3600);

// Use proxy
final proxiedUrl = getProxiedModelUrl(signedUrl);
```

---

### Option 6: Convert Models to Images/Video

Pre-render 3D models as images or videos for web display.

#### Advantages:
- ✅ No CORS issues
- ✅ Works everywhere
- ✅ Smaller file sizes (for images)

#### Disadvantages:
- ⚠️ No interactivity
- ⚠️ Less immersive
- ⚠️ Need to generate previews

#### Implementation:

1. Generate preview images/videos when uploading models
2. Show preview on web, full 3D model on mobile
3. Use `Image.network()` or `VideoPlayer` widget

---

## Comparison Table

| Option | Complexity | CORS Required | Works with Private | Performance | Recommended |
|-------|-----------|---------------|-------------------|-------------|-------------|
| **1. Edge Function Proxy** | Medium | No | Yes | Good | ⭐⭐⭐⭐⭐ |
| **2. Alternative Package** | Low | Yes | No | Good | ⭐⭐ |
| **3. iframe Viewer** | High | No | Yes | Medium | ⭐⭐ |
| **4. CDN Hosting** | Medium | No* | Yes | Excellent | ⭐⭐⭐⭐ |
| **5. Signed URLs + Proxy** | Medium | No | Yes | Good | ⭐⭐⭐⭐ |
| **6. Image/Video Preview** | Low | No | Yes | Excellent | ⭐⭐⭐ |

*CDN handles CORS automatically

---

## Recommended Solution

**Option 1: Edge Function Proxy** is the best balance of:
- ✅ No CORS configuration needed
- ✅ Works with existing Supabase setup
- ✅ Maintains security
- ✅ Reasonable complexity
- ✅ Works with both public and private buckets

## Quick Start: Edge Function Proxy

1. Create the Edge Function files as shown above
2. Deploy: `supabase functions deploy proxy-model`
3. Update your Flutter code to use the proxy URL on web
4. Test and verify models load correctly

This approach eliminates the need to configure CORS on Storage buckets while maintaining all functionality.

