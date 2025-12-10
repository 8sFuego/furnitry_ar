import 'package:supabase_flutter/supabase_flutter.dart';

class CustomerAddOnsService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get add-ons by furniture type (public read access)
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

  // Get all active add-ons (public read access)
  Future<List<Map<String, dynamic>>> getAllAddOns() async {
    try {
      final addOns = await _supabase
          .from('add_ons')
          .select()
          .eq('is_active', true)
          .order('name');

      return List<Map<String, dynamic>>.from(addOns);
    } catch (e) {
      throw Exception('Failed to fetch add-ons: $e');
    }
  }

  // Get add-on by ID (public read access)
  Future<Map<String, dynamic>?> getAddOnById(String addOnId) async {
    try {
      final addOn = await _supabase
          .from('add_ons')
          .select()
          .eq('id', addOnId)
          .eq('is_active', true)
          .maybeSingle();

      return addOn;
    } catch (e) {
      return null;
    }
  }

  // Get multiple add-ons by IDs (public read access)
  Future<List<Map<String, dynamic>>> getAddOnsByIds(List<String> addOnIds) async {
    if (addOnIds.isEmpty) return [];
    try {
      final addOns = await _supabase
          .from('add_ons')
          .select()
          .inFilter('id', addOnIds)
          .eq('is_active', true)
          .order('name');

      return List<Map<String, dynamic>>.from(addOns);
    } catch (e) {
      return [];
    }
  }
}

