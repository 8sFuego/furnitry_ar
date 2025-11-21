import 'package:supabase_flutter/supabase_flutter.dart';

class AdminMaterialsService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get all materials
  Future<List<Map<String, dynamic>>> getAllMaterials({
    String? type,
    bool? isActive,
    String? searchQuery,
  }) async {
    try {
      var query = _supabase.from('materials').select();

      if (type != null && type.isNotEmpty) {
        query = query.eq('type', type);
      }

      if (isActive != null) {
        query = query.eq('is_active', isActive);
      }

      if (searchQuery != null && searchQuery.isNotEmpty) {
        query = query.or(
          'name.ilike.%$searchQuery%,description.ilike.%$searchQuery%',
        );
      }

      final materials = await query.order('type').order('name');

      return List<Map<String, dynamic>>.from(materials);
    } catch (e) {
      throw Exception('Failed to fetch materials: $e');
    }
  }

  // Get material by ID
  Future<Map<String, dynamic>?> getMaterialById(String materialId) async {
    try {
      final material = await _supabase
          .from('materials')
          .select()
          .eq('id', materialId)
          .maybeSingle();

      return material;
    } catch (e) {
      throw Exception('Failed to fetch material: $e');
    }
  }

  // Create material
  Future<Map<String, dynamic>> createMaterial(Map<String, dynamic> data) async {
    try {
      final material = await _supabase
          .from('materials')
          .insert(data)
          .select()
          .single();

      return material;
    } catch (e) {
      throw Exception('Failed to create material: $e');
    }
  }

  // Update material
  Future<Map<String, dynamic>> updateMaterial(
    String materialId,
    Map<String, dynamic> updates,
  ) async {
    try {
      updates['updated_at'] = DateTime.now().toIso8601String();
      final material = await _supabase
          .from('materials')
          .update(updates)
          .eq('id', materialId)
          .select()
          .single();

      return material;
    } catch (e) {
      throw Exception('Failed to update material: $e');
    }
  }

  // Delete material
  Future<void> deleteMaterial(String materialId) async {
    try {
      await _supabase
          .from('materials')
          .delete()
          .eq('id', materialId);
    } catch (e) {
      throw Exception('Failed to delete material: $e');
    }
  }
}

