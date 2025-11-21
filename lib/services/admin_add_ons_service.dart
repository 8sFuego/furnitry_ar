import 'package:supabase_flutter/supabase_flutter.dart';

class AdminAddOnsService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get all add-ons
  Future<List<Map<String, dynamic>>> getAllAddOns({
    List<String>? furnitureTypes,
    bool? isActive,
    String? searchQuery,
    double? minPrice,
    double? maxPrice,
  }) async {
    try {
      var query = _supabase.from('add_ons').select();

      if (furnitureTypes != null && furnitureTypes.isNotEmpty) {
        // Filter by furniture types (check if array contains any of the specified types)
        query = query.contains('furniture_types', furnitureTypes);
      }

      if (isActive != null) {
        query = query.eq('is_active', isActive);
      }

      if (minPrice != null) {
        query = query.gte('price', minPrice);
      }

      if (maxPrice != null) {
        query = query.lte('price', maxPrice);
      }

      if (searchQuery != null && searchQuery.isNotEmpty) {
        query = query.or(
          'name.ilike.%$searchQuery%,description.ilike.%$searchQuery%',
        );
      }

      final addOns = await query.order('name');

      return List<Map<String, dynamic>>.from(addOns);
    } catch (e) {
      throw Exception('Failed to fetch add-ons: $e');
    }
  }

  // Get add-on by ID
  Future<Map<String, dynamic>?> getAddOnById(String addOnId) async {
    try {
      final addOn = await _supabase
          .from('add_ons')
          .select()
          .eq('id', addOnId)
          .maybeSingle();

      return addOn;
    } catch (e) {
      throw Exception('Failed to fetch add-on: $e');
    }
  }

  // Get add-ons by furniture type
  Future<List<Map<String, dynamic>>> getAddOnsByFurnitureType(String furnitureType) async {
    try {
      final addOns = await _supabase
          .from('add_ons')
          .select()
          .contains('furniture_types', [furnitureType])
          .eq('is_active', true)
          .order('name');

      return List<Map<String, dynamic>>.from(addOns);
    } catch (e) {
      throw Exception('Failed to fetch add-ons: $e');
    }
  }

  // Create add-on
  Future<Map<String, dynamic>> createAddOn(Map<String, dynamic> data) async {
    try {
      // Convert furniture_types list to array if needed
      if (data['furniture_types'] is List) {
        data['furniture_types'] = (data['furniture_types'] as List).map((e) => e.toString()).toList();
      }

      final addOn = await _supabase
          .from('add_ons')
          .insert(data)
          .select()
          .single();

      return addOn;
    } catch (e) {
      throw Exception('Failed to create add-on: $e');
    }
  }

  // Update add-on
  Future<Map<String, dynamic>> updateAddOn(
    String addOnId,
    Map<String, dynamic> updates,
  ) async {
    try {
      // Convert furniture_types list to array if needed
      if (updates['furniture_types'] is List) {
        updates['furniture_types'] = (updates['furniture_types'] as List).map((e) => e.toString()).toList();
      }

      updates['updated_at'] = DateTime.now().toIso8601String();
      final addOn = await _supabase
          .from('add_ons')
          .update(updates)
          .eq('id', addOnId)
          .select()
          .single();

      return addOn;
    } catch (e) {
      throw Exception('Failed to update add-on: $e');
    }
  }

  // Delete add-on
  Future<void> deleteAddOn(String addOnId) async {
    try {
      await _supabase
          .from('add_ons')
          .delete()
          .eq('id', addOnId);
    } catch (e) {
      throw Exception('Failed to delete add-on: $e');
    }
  }
}

