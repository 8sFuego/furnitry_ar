import 'package:supabase_flutter/supabase_flutter.dart';

import 'order_workflow_service.dart';

class ProductionService {
  final SupabaseClient _supabase = Supabase.instance.client;
  final OrderWorkflowService _workflowService = OrderWorkflowService();

  // Get orders for production based on production_status
  Future<List<Map<String, dynamic>>> getProductionOrders({
    String? productionStatus,
    List<String>? allowedStatuses,
  }) async {
    try {
      final statusFilters = allowedStatuses ?? ['pending', 'in_production'];

      var query = _supabase.from('orders').select('''
            *,
            users!orders_customer_id_fkey(full_name, email),
            order_items(*)
          ''');

      if (statusFilters.isNotEmpty) {
        query = query.inFilter('production_status', statusFilters);
      }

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

  // Update production status and return the updated order row
  Future<Map<String, dynamic>?> updateProductionStatus({
    required String orderId,
    required String productionStatus,
  }) async {
    try {
      final now = DateTime.now().toIso8601String();

      await _supabase
          .from('orders')
          .update({'production_status': productionStatus, 'updated_at': now})
          .eq('id', orderId);

      final productionOrderStatus = _mapOrderStatusToProduction(
        productionStatus,
      );

      final updatePayload = {
        'status': productionOrderStatus,
        'updated_at': now,
        if (productionOrderStatus == 'in_progress') 'start_date': now,
        if (productionOrderStatus == 'completed') 'actual_completion_date': now,
      };

      final statusesToAffect = _statusesToAffect(productionOrderStatus);
      var updateQuery = _supabase
          .from('production_orders')
          .update(updatePayload)
          .eq('order_id', orderId);
      if (statusesToAffect != null && statusesToAffect.isNotEmpty) {
        updateQuery = updateQuery.inFilter('status', statusesToAffect);
      }

      await updateQuery;

      if (productionOrderStatus == 'quality_check') {
        await _workflowService.ensureQualityChecksForOrder(orderId);
      } else {
        await _workflowService.refreshOrderProductionStatus(orderId);
      }

      return getOrderById(orderId);
    } catch (e) {
      throw Exception('Failed to update production status: $e');
    }
  }

  String _mapOrderStatusToProduction(String status) {
    switch (status) {
      case 'in_production':
        return 'in_progress';
      case 'quality_check':
        return 'quality_check';
      case 'ready_to_ship':
        return 'completed';
      default:
        return 'pending';
    }
  }

  List<String>? _statusesToAffect(String productionOrderStatus) {
    switch (productionOrderStatus) {
      case 'in_progress':
        return ['pending', 'assigned', 'on_hold'];
      case 'quality_check':
        return ['pending', 'in_progress', 'assigned'];
      case 'completed':
        return ['quality_check', 'in_progress'];
      case 'pending':
        return [
          'pending',
          'assigned',
          'in_progress',
          'quality_check',
          'on_hold',
        ];
      default:
        return null;
    }
  }
}
