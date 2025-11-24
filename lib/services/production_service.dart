import 'package:supabase_flutter/supabase_flutter.dart';

class ProductionService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get orders for production based on production_status
  Future<List<Map<String, dynamic>>> getProductionOrders({
    String? productionStatus,
  }) async {
    try {
      var query = _supabase
          .from('orders')
          .select('''
            *,
            users!orders_customer_id_fkey(full_name, email),
            order_items(*)
          ''')
          .inFilter('production_status', ['pending', 'in_production']);

      if (productionStatus != null) {
        query = query.eq('production_status', productionStatus);
      }

      final ordersResponse = await query.order('created_at', ascending: false);
      final orders = List<Map<String, dynamic>>.from(ordersResponse);

      // Transform the data to include items count and ensure customer info
      final List<Map<String, dynamic>> transformedOrders = [];
      for (var order in orders) {
        final orderItems = order['order_items'] as List? ?? [];
        
        // If users join failed or returned null, try to fetch customer info directly
        if (order['users'] == null && order['customer_id'] != null) {
          try {
            final user = await _supabase
                .from('users')
                .select('full_name, email')
                .eq('id', order['customer_id'])
                .eq('role', 'customer')
                .maybeSingle();
            
            if (user != null) {
              order['users'] = user;
            } else {
              // If still null, set a default structure
              order['users'] = {'full_name': 'Unknown', 'email': ''};
            }
          } catch (e) {
            // If error, set default structure
            order['users'] = {'full_name': 'Unknown', 'email': ''};
          }
        } else if (order['users'] == null) {
          // If customer_id is also null, set default
          order['users'] = {'full_name': 'Unknown', 'email': ''};
        }
        
        transformedOrders.add({
          ...order,
          'items_count': orderItems.length,
        });
      }

      return transformedOrders;
    } catch (e) {
      throw Exception('Failed to fetch production orders: $e');
    }
  }

  // Get order by ID with items
  Future<Map<String, dynamic>?> getOrderById(String orderId) async {
    try {
      final order = await _supabase
          .from('orders')
          .select('''
            *,
            users!orders_customer_id_fkey(*),
            order_items(*, furniture(*))
          ''')
          .eq('id', orderId)
          .maybeSingle();

      return order;
    } catch (e) {
      throw Exception('Failed to fetch order: $e');
    }
  }
}

