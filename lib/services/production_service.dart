import 'package:supabase_flutter/supabase_flutter.dart';

import 'order_workflow_service.dart';

class ProductionService {
  final SupabaseClient _supabase = Supabase.instance.client;
  final OrderWorkflowService _workflowService = OrderWorkflowService();

  // Get orders for production workflow
  Future<List<Map<String, dynamic>>> getProductionOrders({
    String? productionStatus,
  }) async {
    try {
      var query = _supabase.from('orders').select('''
            *,
            users!orders_customer_id_fkey(full_name, email),
            order_items(*)
          ''');

      final statuses = <String>[
        if (productionStatus != null) productionStatus else ...[
          'waiting_for_production',
          'in_production',
        ]
      ];

      if (statuses.isNotEmpty) {
        query = query.inFilter('status', statuses);
      }

      query = query.eq('requires_production', true);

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

        transformedOrders.add({...order, 'items_count': orderItems.length});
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

  Future<void> startProduction(String orderId) async {
    await _updateProductionWorkflow(
      orderId: orderId,
      orderStatus: 'in_production',
      productionStatus: 'in_progress',
    );
  }

  Future<void> markProductionDone(String orderId) async {
    await _updateProductionWorkflow(
      orderId: orderId,
      orderStatus: 'waiting_for_qc',
      productionStatus: 'pending',
    );
    await _workflowService.ensureQualityChecksForOrder(orderId);
  }

  Future<void> _updateProductionWorkflow({
    required String orderId,
    required String orderStatus,
    required String productionStatus,
  }) async {
    final now = DateTime.now().toIso8601String();

    await _supabase.from('orders').update({
      'status': orderStatus,
      'production_status': productionStatus,
      'updated_at': now,
    }).eq('id', orderId);

    await _supabase
        .from('production_orders')
        .update({
          'status': productionStatus == 'in_progress'
              ? 'in_progress'
              : productionStatus == 'pending'
                  ? 'quality_check'
                  : productionStatus,
          'updated_at': now,
          if (productionStatus == 'in_progress') 'start_date': now,
          if (productionStatus == 'pending') 'actual_completion_date': now,
        })
        .eq('order_id', orderId);

    await _workflowService.refreshOrderProductionStatus(orderId);
  }
}
