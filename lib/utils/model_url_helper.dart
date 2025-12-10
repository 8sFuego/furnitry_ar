import 'package:flutter/foundation.dart' show kIsWeb;
import '../config/supabase_config.dart';

/// Helper utility for handling 3D model URLs with CORS proxy support
class ModelUrlHelper {
  /// Get the appropriate model URL based on platform
  /// 
  /// On web, uses Edge Function proxy to avoid CORS issues
  /// On mobile, uses direct URL
  /// 
  /// [originalUrl] - The original Supabase Storage URL
  /// [useProxy] - Whether to use proxy (defaults to true on web)
  static String getModelUrl(String originalUrl, {bool? useProxy}) {
    // On mobile, always use direct URL
    if (!kIsWeb) {
      return originalUrl;
    }

    // On web, use proxy by default unless explicitly disabled
    final shouldUseProxy = useProxy ?? true;
    if (!shouldUseProxy) {
      return originalUrl;
    }

    // Use Edge Function proxy with anon key as query parameter
    // (model-viewer can't send custom headers, so we use query param)
    final supabaseUrl = SupabaseConfig.supabaseUrl;
    final anonKey = SupabaseConfig.supabaseAnonKey;
    final encodedUrl = Uri.encodeComponent(originalUrl);
    final encodedKey = Uri.encodeComponent(anonKey);
    return '$supabaseUrl/functions/v1/proxy-model?url=$encodedUrl&apikey=$encodedKey';
  }

  /// Check if URL is a 3D model file
  static bool is3DModelUrl(String? url) {
    if (url == null) return false;
    final lower = url.toLowerCase();
    return lower.endsWith('.glb') || lower.endsWith('.gltf');
  }

  /// Extract model URL from various file formats
  static String? extractModelUrl(dynamic file) {
    if (file == null) return null;
    if (file is String) return file;
    if (file is Map<String, dynamic>) {
      return file['url']?.toString() ??
          file['path']?.toString() ??
          file['file_url']?.toString() ??
          file['ar_model_url']?.toString();
    }
    return null;
  }
}

