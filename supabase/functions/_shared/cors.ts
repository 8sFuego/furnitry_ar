// Shared CORS headers for Edge Functions
// This file is used by all Edge Functions that need to be called from the browser

export const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

