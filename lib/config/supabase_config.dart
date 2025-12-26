// Supabase Configuration
// Values are loaded from .env file for security
// Make sure to create .env file from .env.exam

class SupabaseConfig {
  // Get Supabase URL from Dart environment variables
  static String get supabaseUrl {
    const url = String.fromEnvironment('SUPABASE_URL', defaultValue: '');
    if (url.isEmpty || url == 'YOUR_SUPABASE_URL') {
      throw Exception(
        'SUPABASE_URL is not set. '
        'Make sure to provide it via --dart-define when building the app.',
      );
    }
    return url;
  }

  // Get Supabase anon key from Dart environment variables
  static String get supabaseAnonKey {
    const key = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');
    if (key.isEmpty || key == 'YOUR_SUPABASE_ANON_KEY') {
      throw Exception(
        'SUPABASE_ANON_KEY is not set. '
        'Make sure to provide it via --dart-define when building the app.',
      );
    }
    return key;
  }
}
