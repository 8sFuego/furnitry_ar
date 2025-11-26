import 'package:supabase_flutter/supabase_flutter.dart';

class WarrantyService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user ID
  String? get currentUserId => _supabase.auth.currentUser?.id;

  // Get all warranties for current customer
  Future<List<Map<String, dynamic>>> getCustomerWarranties() async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final response = await _supabase
          .from('warranties')
          .select('''
            *,
            orders(order_number, status, total_amount),
            order_items(furniture_name, furniture_price, quantity),
            furniture(name, image_urls),
            users!warranties_customer_id_fkey(full_name, email, phone_number)
          ''')
          .eq('customer_id', currentUserId!)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      rethrow;
    }
  }

  // Get warranty by ID
  Future<Map<String, dynamic>?> getWarrantyById(String warrantyId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final response = await _supabase
          .from('warranties')
          .select('''
            *,
            orders(*),
            order_items(*),
            furniture(*)
          ''')
          .eq('id', warrantyId)
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      return response;
    } catch (e) {
      rethrow;
    }
  }

  // Get warranty claims for current customer
  Future<List<Map<String, dynamic>>> getCustomerWarrantyClaims() async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final response = await _supabase
          .from('warranty_claims')
          .select('''
            *,
            warranties(*),
            orders(order_number),
            order_items(furniture_name)
          ''')
          .eq('customer_id', currentUserId!)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      rethrow;
    }
  }

  // Get warranty claim by ID
  Future<Map<String, dynamic>?> getWarrantyClaimById(String claimId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final response = await _supabase
          .from('warranty_claims')
          .select('''
            *,
            warranties(*),
            orders(*),
            order_items(*)
          ''')
          .eq('id', claimId)
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      return response;
    } catch (e) {
      rethrow;
    }
  }

  // Create warranty claim
  Future<Map<String, dynamic>> createWarrantyClaim({
    required String warrantyId,
    required String orderId,
    required String orderItemId,
    required String claimType,
    required String description,
    Map<String, dynamic>? issueDetails,
    List<String>? imageUrls,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final response = await _supabase
          .from('warranty_claims')
          .insert({
            'warranty_id': warrantyId,
            'order_id': orderId,
            'order_item_id': orderItemId,
            'customer_id': currentUserId!,
            'claim_type': claimType,
            'description': description,
            'issue_details': issueDetails,
            'images': imageUrls ?? [],
            'status': 'submitted',
          })
          .select()
          .single();

      return response;
    } catch (e) {
      rethrow;
    }
  }

  // Update warranty claim (only if status is 'submitted')
  Future<void> updateWarrantyClaim({
    required String claimId,
    String? description,
    Map<String, dynamic>? issueDetails,
    List<String>? imageUrls,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final updateData = <String, dynamic>{};
      if (description != null) updateData['description'] = description;
      if (issueDetails != null) updateData['issue_details'] = issueDetails;
      if (imageUrls != null) updateData['images'] = imageUrls;

      await _supabase
          .from('warranty_claims')
          .update(updateData)
          .eq('id', claimId)
          .eq('customer_id', currentUserId!)
          .eq('status', 'submitted'); // Only allow update if still submitted
    } catch (e) {
      rethrow;
    }
  }
}

