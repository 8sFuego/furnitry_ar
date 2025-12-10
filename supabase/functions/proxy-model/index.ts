/// <reference types="https://esm.sh/@supabase/functions-js/src/edge-runtime.d.ts" />

import { corsHeaders } from '../_shared/cors.ts'

console.log('Function "proxy-model" up and running!')

Deno.serve(async (req: Request) => {
  // Handle CORS preflight requests
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    // Get the model URL and API key from query parameters
    const url = new URL(req.url)
    const modelUrl = url.searchParams.get('url')
    const apiKeyFromQuery = url.searchParams.get('apikey')
    
    // Also check headers (for direct API calls)
    const authHeader = req.headers.get('Authorization')
    const apiKeyFromHeader = req.headers.get('apikey')
    
    // Use API key from query param, header, or Authorization header
    const apiKey = apiKeyFromQuery || apiKeyFromHeader || (authHeader?.replace('Bearer ', ''))
    
    // Validate API key (should match your project's anon key)
    // For security, you can validate against environment variable
    // For now, we'll allow any valid-looking key (you can add stricter validation)
    if (!apiKey || apiKey.length < 10) {
      return new Response(
        JSON.stringify({ error: 'Missing or invalid API key' }),
        { 
          headers: { ...corsHeaders, 'Content-Type': 'application/json' }, 
          status: 401 
        }
      )
    }
    
    if (!modelUrl) {
      return new Response(
        JSON.stringify({ error: 'Missing url parameter' }),
        { 
          headers: { ...corsHeaders, 'Content-Type': 'application/json' }, 
          status: 400 
        }
      )
    }

    // Validate that the URL is from Supabase Storage (security check)
    const decodedUrl = decodeURIComponent(modelUrl)
    if (!decodedUrl.includes('supabase.co/storage/v1/object')) {
      return new Response(
        JSON.stringify({ error: 'Invalid URL. Only Supabase Storage URLs are allowed.' }),
        { 
          headers: { ...corsHeaders, 'Content-Type': 'application/json' }, 
          status: 400 
        }
      )
    }

    // Fetch the model from Supabase Storage
    const response = await fetch(decodedUrl)
    
    if (!response.ok) {
      return new Response(
        JSON.stringify({ error: `Failed to fetch model: ${response.statusText}` }),
        { 
          headers: { ...corsHeaders, 'Content-Type': 'application/json' }, 
          status: response.status 
        }
      )
    }

    // Get the model data
    const modelData = await response.arrayBuffer()
    
    // Get content type from original response or determine from URL
    let contentType = response.headers.get('Content-Type')
    if (!contentType) {
      // Determine content type from file extension
      if (decodedUrl.toLowerCase().endsWith('.glb')) {
        contentType = 'model/gltf-binary'
      } else if (decodedUrl.toLowerCase().endsWith('.gltf')) {
        contentType = 'model/gltf+json'
      } else {
        contentType = 'application/octet-stream'
      }
    }

    // Return the model with CORS headers
    return new Response(modelData, {
      headers: {
        ...corsHeaders,
        'Content-Type': contentType,
        'Cache-Control': 'public, max-age=3600', // Cache for 1 hour
      },
      status: 200,
    })
  } catch (error) {
    console.error('Error in proxy-model:', error)
    return new Response(
      JSON.stringify({ error: error.message || 'Internal server error' }),
      { 
        headers: { ...corsHeaders, 'Content-Type': 'application/json' }, 
        status: 500 
      }
    )
  }
})

