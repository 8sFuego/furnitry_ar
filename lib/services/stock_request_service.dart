import 'package:supabase_flutter/supabase_flutter.dart';

class StockRequestService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user ID
  String? get currentUserId => _supabase.auth.currentUser?.id;

  // Request stock notification for a furniture item
  Future<Map<String, dynamic>> requestStockNotification({
    required String furnitureId,
    required int quantity,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Check if furniture exists
      final furniture = await _supabase
          .from('furniture')
          .select()
          .eq('id', furnitureId)
          .maybeSingle();

      if (furniture == null) {
        throw Exception('Furniture not found');
      }

      // Check if there's already a pending request for this furniture
      final existingRequest = await _supabase
          .from('stock_requests')
          .select()
          .eq('furniture_id', furnitureId)
          .eq('customer_id', currentUserId!)
          .eq('status', 'pending')
          .maybeSingle();

      if (existingRequest != null) {
        throw Exception('You already have a pending stock request for this item');
      }

      // Create stock request
      final request = await _supabase
          .from('stock_requests')
          .insert({
            'customer_id': currentUserId!,
            'furniture_id': furnitureId,
            'quantity': quantity,
            'status': 'pending',
          })
          .select()
          .single();

      return request;
    } catch (e) {
      rethrow;
    }
  }

  // Get all stock requests for the current user
  Future<List<Map<String, dynamic>>> getUserStockRequests() async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final requests = await _supabase
          .from('stock_requests')
          .select('*, furniture(id, name, image_urls, price, stock_quantity)')
          .eq('customer_id', currentUserId!)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(requests);
    } catch (e) {
      rethrow;
    }
  }

  // Get a single stock request by ID
  Future<Map<String, dynamic>?> getStockRequestById(String requestId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final request = await _supabase
          .from('stock_requests')
          .select('*, furniture(*)')
          .eq('id', requestId)
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      return request;
    } catch (e) {
      rethrow;
    }
  }

  // Cancel a stock request
  Future<void> cancelStockRequest(String requestId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Only allow cancelling pending/notified requests
      final currentRequest = await _supabase
          .from('stock_requests')
          .select('status')
          .eq('id', requestId)
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      if (currentRequest == null) {
        throw Exception('Request not found');
      }

      final status = currentRequest['status'] as String?;
      if (status != 'pending' && status != 'notified') {
        throw Exception('Only pending or notified requests can be cancelled');
      }

      await _supabase
          .from('stock_requests')
          .update({
            'status': 'cancelled',
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', requestId)
          .eq('customer_id', currentUserId!);
    } catch (e) {
      rethrow;
    }
  }

  // Check if user has a pending request for a furniture item
  Future<bool> hasPendingRequest(String furnitureId) async {
    if (currentUserId == null) {
      return false;
    }

    try {
      final request = await _supabase
          .from('stock_requests')
          .select()
          .eq('furniture_id', furnitureId)
          .eq('customer_id', currentUserId!)
          .eq('status', 'pending')
          .maybeSingle();

      return request != null;
    } catch (e) {
      return false;
    }
  }
}

