import 'package:supabase_flutter/supabase_flutter.dart';

class FurnitureService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get all categories
  Future<List<Map<String, dynamic>>> getCategories() async {
    try {
      final response = await _supabase
          .from('categories')
          .select()
          .order('name');

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      rethrow;
    }
  }

  // Get all active furniture with optional filters
  Future<List<Map<String, dynamic>>> getFurniture({
    String? categoryId,
    String? searchQuery,
    bool? featured,
    int? limit,
    int? offset,
  }) async {
    try {
      final query = _supabase
          .from('furniture')
          .select('*, categories(*)')
          .eq('is_active', true);

      if (categoryId != null) {
        query.eq('category_id', categoryId);
      }

      if (featured != null && featured) {
        query.eq('is_featured', true);
      }

      if (searchQuery != null && searchQuery.isNotEmpty) {
        // Full-text search on name and description
        query.or(
          'name.ilike.%$searchQuery%,description.ilike.%$searchQuery%',
        );
      }

      query.order('is_featured', ascending: false);
      query.order('created_at', ascending: false);

      if (limit != null) {
        query.limit(limit);
      }

      if (offset != null && limit != null) {
        query.range(offset, offset + limit - 1);
      }

      final response = await query;

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      rethrow;
    }
  }

  // Get single furniture item by ID
  Future<Map<String, dynamic>?> getFurnitureById(String id) async {
    try {
      final response = await _supabase
          .from('furniture')
          .select('*, categories(*)')
          .eq('id', id)
          .eq('is_active', true)
          .maybeSingle();

      return response;
    } catch (e) {
      rethrow;
    }
  }

  // Get featured furniture
  Future<List<Map<String, dynamic>>> getFeaturedFurniture({int limit = 10}) async {
    return getFurniture(featured: true, limit: limit);
  }

  // Get furniture by category
  Future<List<Map<String, dynamic>>> getFurnitureByCategory(String categoryId, {int? limit}) async {
    return getFurniture(categoryId: categoryId, limit: limit);
  }

  // Search furniture
  Future<List<Map<String, dynamic>>> searchFurniture(String query, {int? limit}) async {
    return getFurniture(searchQuery: query, limit: limit);
  }
}

