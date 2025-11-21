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
}

