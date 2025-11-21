import 'package:supabase_flutter/supabase_flutter.dart';

class AdminFabricsService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get all fabrics
  Future<List<Map<String, dynamic>>> getAllFabrics({
    String? type,
    String? color,
    bool? isActive,
    String? searchQuery,
  }) async {
    try {
      var query = _supabase.from('fabrics').select();

      if (type != null && type.isNotEmpty) {
        query = query.eq('type', type);
      }

      if (color != null && color.isNotEmpty) {
        query = query.eq('color', color);
      }

      if (isActive != null) {
        query = query.eq('is_active', isActive);
      }

      if (searchQuery != null && searchQuery.isNotEmpty) {
        query = query.or(
          'name.ilike.%$searchQuery%,description.ilike.%$searchQuery%',
        );
      }

      final fabrics = await query.order('type').order('name');

      return List<Map<String, dynamic>>.from(fabrics);
    } catch (e) {
      throw Exception('Failed to fetch fabrics: $e');
    }
  }

  // Get fabric by ID
  Future<Map<String, dynamic>?> getFabricById(String fabricId) async {
    try {
      final fabric = await _supabase
          .from('fabrics')
          .select()
          .eq('id', fabricId)
          .maybeSingle();

      return fabric;
    } catch (e) {
      throw Exception('Failed to fetch fabric: $e');
    }
  }

  // Create fabric
  Future<Map<String, dynamic>> createFabric(Map<String, dynamic> data) async {
    try {
      final fabric = await _supabase
          .from('fabrics')
          .insert(data)
          .select()
          .single();

      return fabric;
    } catch (e) {
      throw Exception('Failed to create fabric: $e');
    }
  }

  // Update fabric
  Future<Map<String, dynamic>> updateFabric(
    String fabricId,
    Map<String, dynamic> updates,
  ) async {
    try {
      updates['updated_at'] = DateTime.now().toIso8601String();
      final fabric = await _supabase
          .from('fabrics')
          .update(updates)
          .eq('id', fabricId)
          .select()
          .single();

      return fabric;
    } catch (e) {
      throw Exception('Failed to update fabric: $e');
    }
  }

  // Delete fabric
  Future<void> deleteFabric(String fabricId) async {
    try {
      await _supabase
          .from('fabrics')
          .delete()
          .eq('id', fabricId);
    } catch (e) {
      throw Exception('Failed to delete fabric: $e');
    }
  }
}

