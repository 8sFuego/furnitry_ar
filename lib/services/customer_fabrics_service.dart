import 'package:supabase_flutter/supabase_flutter.dart';

class CustomerFabricsService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get all active fabrics (public read access)
  Future<List<Map<String, dynamic>>> getAllFabrics() async {
    try {
      final fabrics = await _supabase
          .from('fabrics')
          .select()
          .eq('is_active', true)
          .order('type')
          .order('name');

      return List<Map<String, dynamic>>.from(fabrics);
    } catch (e) {
      throw Exception('Failed to fetch fabrics: $e');
    }
  }
}

