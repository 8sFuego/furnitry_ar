import 'package:supabase_flutter/supabase_flutter.dart';

class CustomerMaterialsService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get all active materials (public read access)
  Future<List<Map<String, dynamic>>> getAllMaterials() async {
    try {
      final materials = await _supabase
          .from('materials')
          .select()
          .eq('is_active', true)
          .order('type')
          .order('name');

      return List<Map<String, dynamic>>.from(materials);
    } catch (e) {
      throw Exception('Failed to fetch materials: $e');
    }
  }
}

