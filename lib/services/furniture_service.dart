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
    double? minPrice,
    double? maxPrice,
    String? material,
    String? finish,
    String? fabric,
    String? color,
    String? brand,
    bool? inStock,
    int? limit,
    int? offset,
  }) async {
    try {
      // Build the base query with filters
      var query = _supabase
          .from('furniture')
          .select('*, categories(*)')
          .eq('is_active', true);

      // Apply category filter if provided
      if (categoryId != null && categoryId.trim().isNotEmpty) {
        final trimmedCategoryId = categoryId.trim();
        query = query.eq('category_id', trimmedCategoryId);
      }

      // Apply featured filter if provided
      if (featured != null && featured) {
        query = query.eq('is_featured', true);
      }

      // Apply price range filters
      if (minPrice != null && minPrice > 0) {
        query = query.gte('price', minPrice);
      }
      if (maxPrice != null && maxPrice > 0) {
        query = query.lte('price', maxPrice);
      }

      // Apply material filter
      if (material != null && material.trim().isNotEmpty) {
        query = query.ilike('material', '%${material.trim()}%');
      }

      // Apply finish filter (from product_details JSONB)
      // Note: Supabase PostgREST doesn't directly support JSONB field filtering
      // We'll filter on client side after fetching
      // Store finish filter for client-side filtering
      
      // Apply fabric filter (from product_details JSONB)
      // Note: Supabase PostgREST doesn't directly support JSONB field filtering
      // We'll filter on client side after fetching
      // Store fabric filter for client-side filtering

      // Apply color filter
      if (color != null && color.trim().isNotEmpty) {
        query = query.ilike('color', '%${color.trim()}%');
      }

      // Apply brand filter
      if (brand != null && brand.trim().isNotEmpty) {
        query = query.ilike('brand', '%${brand.trim()}%');
      }

      // Apply stock filter
      if (inStock != null) {
        if (inStock) {
          query = query.gt('stock_quantity', 0);
        } else {
          query = query.eq('stock_quantity', 0);
        }
      }

      // Apply search filter if provided
      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final trimmedQuery = searchQuery.trim();
        // Full-text search on name and description
        query = query.or(
          'name.ilike.%$trimmedQuery%,description.ilike.%$trimmedQuery%',
        );
      }

      // Apply ordering and pagination
      var orderedQuery = query.order('is_featured', ascending: false);
      orderedQuery = orderedQuery.order('created_at', ascending: false);

      if (limit != null) {
        orderedQuery = orderedQuery.limit(limit);
      }

      if (offset != null && limit != null) {
        orderedQuery = orderedQuery.range(offset, offset + limit - 1);
      }

      final response = await orderedQuery;
      var results = List<Map<String, dynamic>>.from(response);

      // Client-side filtering for JSONB fields (finish and fabric)
      // Supabase PostgREST doesn't easily support JSONB field filtering with ilike
      if (finish != null && finish.trim().isNotEmpty) {
        final finishValue = finish.trim().toLowerCase();
        results = results.where((item) {
          final productDetails = item['product_details'] as Map<String, dynamic>?;
          if (productDetails == null) return false;
          final itemFinish = productDetails['finish']?.toString().toLowerCase() ?? '';
          return itemFinish.contains(finishValue);
        }).toList();
      }

      if (fabric != null && fabric.trim().isNotEmpty) {
        final fabricValue = fabric.trim().toLowerCase();
        results = results.where((item) {
          final productDetails = item['product_details'] as Map<String, dynamic>?;
          if (productDetails == null) return false;
          final itemFabric = productDetails['fabric']?.toString().toLowerCase() ?? '';
          return itemFabric.contains(fabricValue);
        }).toList();
      }

      return results;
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

  // Get material by ID
  Future<Map<String, dynamic>?> getMaterialById(String materialId) async {
    try {
      final response = await _supabase
          .from('materials')
          .select()
          .eq('id', materialId)
          .eq('is_active', true)
          .maybeSingle();
      return response;
    } catch (e) {
      return null;
    }
  }

  // Get multiple materials by IDs
  Future<List<Map<String, dynamic>>> getMaterialsByIds(List<String> materialIds) async {
    if (materialIds.isEmpty) return [];
    try {
      final response = await _supabase
          .from('materials')
          .select()
          .inFilter('id', materialIds)
          .eq('is_active', true);
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      return [];
    }
  }

  Future<Map<String, dynamic>?> findFurnitureVariant({
    String? materialId,
    String? finishId,
    String? fabricId,
  }) async {
    if (materialId == null && finishId == null && fabricId == null) {
      return null;
    }

    try {
      var query = _supabase
          .from('furniture')
          .select('id, name, ar_model_url, product_details')
          .eq('is_active', true);

      if (materialId != null) {
        query = query.eq('product_details->>material_id', materialId);
      }
      if (finishId != null) {
        query = query.eq('product_details->>finish_id', finishId);
      }
      if (fabricId != null) {
        query = query.eq('product_details->>fabric_id', fabricId);
      }

      final result = await query.limit(1).maybeSingle();
      return result;
    } catch (e) {
      return null;
    }
  }
}

