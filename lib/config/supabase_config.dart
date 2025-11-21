// Supabase Configuration
// Values are loaded from .env file for security
// Make sure to create .env file from .env.example

import 'package:flutter_dotenv/flutter_dotenv.dart';

class SupabaseConfig {
  // Get Supabase URL from environment variables
  static String get supabaseUrl {
    final url = dotenv.env['SUPABASE_URL'];
    if (url == null || url.isEmpty || url == 'YOUR_SUPABASE_URL') {
      throw Exception(
        'SUPABASE_URL is not set in .env file. '
        'Please copy .env.example to .env and fill in your Supabase credentials.',
      );
    }
    return url;
  }

  // Get Supabase anon key from environment variables
  static String get supabaseAnonKey {
    final key = dotenv.env['SUPABASE_ANON_KEY'];
    if (key == null || key.isEmpty || key == 'YOUR_SUPABASE_ANON_KEY') {
      throw Exception(
        'SUPABASE_ANON_KEY is not set in .env file. '
        'Please copy .env.example to .env and fill in your Supabase credentials.',
      );
    }
    return key;
  }
}

