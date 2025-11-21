import 'package:supabase_flutter/supabase_flutter.dart';

class ReturnService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user ID
  String? get currentUserId => _supabase.auth.currentUser?.id;

  // Request a return/refund
  Future<Map<String, dynamic>> requestReturn({
    required String orderId,
    required String reason,
    String? description,
    List<String>? imageUrls,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Check if order exists and belongs to user
      final order = await _supabase
          .from('orders')
          .select()
          .eq('id', orderId)
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      if (order == null) {
        throw Exception('Order not found');
      }

      // Check if return already exists for this order
      final existingReturn = await _supabase
          .from('returns')
          .select()
          .eq('order_id', orderId)
          .eq('status', 'pending')
          .maybeSingle();

      if (existingReturn != null) {
        throw Exception('A return request already exists for this order');
      }

      // Create return request
      // Note: The schema uses 'return_reason' instead of 'reason'
      // and doesn't have return_type, preferred_resolution, or image_urls fields
      // We'll store additional info in description for now
      final returnRequest = await _supabase
          .from('returns')
          .insert({
            'order_id': orderId,
            'customer_id': currentUserId!,
            'return_reason': reason,
            'description': description ?? (imageUrls != null ? 'Images: ${imageUrls.join(", ")}' : null),
            'status': 'pending',
          })
          .select()
          .single();

      return returnRequest;
    } catch (e) {
      rethrow;
    }
  }

  // Get all return requests for the current user
  Future<List<Map<String, dynamic>>> getUserReturns() async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final returns = await _supabase
          .from('returns')
          .select('*, orders(order_number, total_amount, created_at)')
          .eq('customer_id', currentUserId!)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(returns);
    } catch (e) {
      rethrow;
    }
  }

  // Get a single return request by ID
  Future<Map<String, dynamic>?> getReturnById(String returnId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final returnRequest = await _supabase
          .from('returns')
          .select('*, orders(*, order_items(*))')
          .eq('id', returnId)
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      return returnRequest;
    } catch (e) {
      rethrow;
    }
  }

  // Get return requests for a specific order
  Future<List<Map<String, dynamic>>> getOrderReturns(String orderId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final returns = await _supabase
          .from('returns')
          .select()
          .eq('order_id', orderId)
          .eq('customer_id', currentUserId!)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(returns);
    } catch (e) {
      rethrow;
    }
  }

  // Cancel a return request
  Future<void> cancelReturn(String returnId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      await _supabase
          .from('returns')
          .update({
            'status': 'cancelled',
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', returnId)
          .eq('customer_id', currentUserId!)
          .eq('status', 'pending'); // Only allow cancelling pending returns
    } catch (e) {
      rethrow;
    }
  }
}

