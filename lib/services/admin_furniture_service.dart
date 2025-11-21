import 'package:supabase_flutter/supabase_flutter.dart';

class AdminFurnitureService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get all furniture items
  Future<List<Map<String, dynamic>>> getAllFurniture({
    String? categoryId,
    bool? inStock,
    String? searchQuery,
  }) async {
    try {
      var query = _supabase.from('furniture').select('*, categories(*)');

      if (categoryId != null) {
        query = query.eq('category_id', categoryId);
      }

      if (inStock != null) {
        if (inStock) {
          query = query.gt('stock_quantity', 0);
        } else {
          query = query.eq('stock_quantity', 0);
        }
      }

      if (searchQuery != null && searchQuery.isNotEmpty) {
        query = query.or(
          'name.ilike.%$searchQuery%,description.ilike.%$searchQuery%',
        );
      }

      final furniture = await query.order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(furniture);
    } catch (e) {
      throw Exception('Failed to fetch furniture: $e');
    }
  }

  // Get furniture by ID
  Future<Map<String, dynamic>?> getFurnitureById(String furnitureId) async {
    try {
      final furniture = await _supabase
          .from('furniture')
          .select('*, categories(*)')
          .eq('id', furnitureId)
          .maybeSingle();

      return furniture;
    } catch (e) {
      throw Exception('Failed to fetch furniture: $e');
    }
  }

  // Create furniture item
  Future<Map<String, dynamic>> createFurniture(Map<String, dynamic> data) async {
    try {
      final furniture = await _supabase
          .from('furniture')
          .insert(data)
          .select()
          .single();

      return furniture;
    } catch (e) {
      throw Exception('Failed to create furniture: $e');
    }
  }

  // Update furniture item
  Future<Map<String, dynamic>> updateFurniture(
    String furnitureId,
    Map<String, dynamic> updates,
  ) async {
    try {
      updates['updated_at'] = DateTime.now().toIso8601String();
      final furniture = await _supabase
          .from('furniture')
          .update(updates)
          .eq('id', furnitureId)
          .select()
          .single();

      return furniture;
    } catch (e) {
      throw Exception('Failed to update furniture: $e');
    }
  }

  // Delete furniture item
  Future<void> deleteFurniture(String furnitureId) async {
    try {
      await _supabase
          .from('furniture')
          .delete()
          .eq('id', furnitureId);
    } catch (e) {
      throw Exception('Failed to delete furniture: $e');
    }
  }

  // Get all categories
  Future<List<Map<String, dynamic>>> getCategories() async {
    try {
      final categories = await _supabase
          .from('categories')
          .select()
          .order('name');

      return List<Map<String, dynamic>>.from(categories);
    } catch (e) {
      throw Exception('Failed to fetch categories: $e');
    }
  }

  // Create category
  Future<Map<String, dynamic>> createCategory(Map<String, dynamic> data) async {
    try {
      final category = await _supabase
          .from('categories')
          .insert(data)
          .select()
          .single();

      return category;
    } catch (e) {
      throw Exception('Failed to create category: $e');
    }
  }

  // Update category
  Future<Map<String, dynamic>> updateCategory(
    String categoryId,
    Map<String, dynamic> updates,
  ) async {
    try {
      final category = await _supabase
          .from('categories')
          .update(updates)
          .eq('id', categoryId)
          .select()
          .single();

      return category;
    } catch (e) {
      throw Exception('Failed to update category: $e');
    }
  }

  // Delete category
  Future<void> deleteCategory(String categoryId) async {
    try {
      await _supabase
          .from('categories')
          .delete()
          .eq('id', categoryId);
    } catch (e) {
      throw Exception('Failed to delete category: $e');
    }
  }
}

