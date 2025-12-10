import 'package:supabase_flutter/supabase_flutter.dart';

class CustomerFinishesService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get all active finishes with their materials (public read access)
  Future<List<Map<String, dynamic>>> getAllFinishes({String? materialId}) async {
    try {
      var query = _supabase
          .from('finishes')
          .select('*, materials(*)')
          .eq('is_active', true);

      if (materialId != null && materialId.isNotEmpty) {
        query = query.eq('material_id', materialId);
      }

      final finishes = await query.order('material_id').order('name');

      return List<Map<String, dynamic>>.from(finishes);
    } catch (e) {
      throw Exception('Failed to fetch finishes: $e');
    }
  }

  // Get finish by ID (public read access)
  Future<Map<String, dynamic>?> getFinishById(String finishId) async {
    try {
      final finish = await _supabase
          .from('finishes')
          .select('*, materials(*)')
          .eq('id', finishId)
          .eq('is_active', true)
          .maybeSingle();

      return finish;
    } catch (e) {
      return null;
    }
  }
}

