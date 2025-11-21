import 'package:supabase_flutter/supabase_flutter.dart';

class AdminFinishesService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get all finishes
  Future<List<Map<String, dynamic>>> getAllFinishes({
    String? materialId,
    String? finishType,
    bool? isActive,
    String? searchQuery,
  }) async {
    try {
      var query = _supabase
          .from('finishes')
          .select('*, materials(*)'); // Join with materials table

      if (materialId != null && materialId.isNotEmpty) {
        query = query.eq('material_id', materialId);
      }

      if (finishType != null && finishType.isNotEmpty) {
        query = query.eq('finish_type', finishType);
      }

      if (isActive != null) {
        query = query.eq('is_active', isActive);
      }

      if (searchQuery != null && searchQuery.isNotEmpty) {
        query = query.or(
          'name.ilike.%$searchQuery%,description.ilike.%$searchQuery%',
        );
      }

      final finishes = await query.order('material_id').order('name');

      return List<Map<String, dynamic>>.from(finishes);
    } catch (e) {
      throw Exception('Failed to fetch finishes: $e');
    }
  }

  // Get finish by ID
  Future<Map<String, dynamic>?> getFinishById(String finishId) async {
    try {
      final finish = await _supabase
          .from('finishes')
          .select('*, materials(*)')
          .eq('id', finishId)
          .maybeSingle();

      return finish;
    } catch (e) {
      throw Exception('Failed to fetch finish: $e');
    }
  }

  // Create finish
  Future<Map<String, dynamic>> createFinish(Map<String, dynamic> data) async {
    try {
      final finish = await _supabase
          .from('finishes')
          .insert(data)
          .select('*, materials(*)')
          .single();

      return finish;
    } catch (e) {
      throw Exception('Failed to create finish: $e');
    }
  }

  // Update finish
  Future<Map<String, dynamic>> updateFinish(
    String finishId,
    Map<String, dynamic> updates,
  ) async {
    try {
      updates['updated_at'] = DateTime.now().toIso8601String();
      final finish = await _supabase
          .from('finishes')
          .update(updates)
          .eq('id', finishId)
          .select('*, materials(*)')
          .single();

      return finish;
    } catch (e) {
      throw Exception('Failed to update finish: $e');
    }
  }

  // Delete finish
  Future<void> deleteFinish(String finishId) async {
    try {
      await _supabase
          .from('finishes')
          .delete()
          .eq('id', finishId);
    } catch (e) {
      throw Exception('Failed to delete finish: $e');
    }
  }
}

