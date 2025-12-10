import 'package:supabase_flutter/supabase_flutter.dart';

import 'order_workflow_service.dart';
import 'custom_design_status_sync_service.dart';

class AdminOrderService {
  final SupabaseClient _supabase = Supabase.instance.client;
  final OrderWorkflowService _workflowService = OrderWorkflowService();
  final CustomDesignStatusSyncService _customDesignSync = CustomDesignStatusSyncService();

  // Get all orders with optional filters
  Future<List<Map<String, dynamic>>> getAllOrders({
    String? status,
    String? paymentStatus,
    DateTime? startDate,
    DateTime? endDate,
    String? searchQuery,
  }) async {
    try {
      var query = _supabase
          .from('orders')
          .select('*, users!orders_customer_id_fkey(full_name, email)');

      if (status != null) {
        query = query.eq('status', status);
      }

      if (paymentStatus != null) {
        query = query.eq('payment_status', paymentStatus);
      }

      if (startDate != null) {
        query = query.gte('created_at', startDate.toIso8601String());
      }

      if (endDate != null) {
        query = query.lte('created_at', endDate.toIso8601String());
      }

      final orders = await query.order('created_at', ascending: false);
      
      // Filter by search query on client side since we're using joins
      List<Map<String, dynamic>> filteredOrders = List<Map<String, dynamic>>.from(orders);
      if (searchQuery != null && searchQuery.isNotEmpty) {
        final queryLower = searchQuery.toLowerCase();
        filteredOrders = filteredOrders.where((order) {
          final orderNumber = order['order_number']?.toString().toLowerCase() ?? '';
          final user = order['users'] as Map<String, dynamic>?;
          final customerName = user?['full_name']?.toString().toLowerCase() ?? '';
          final customerEmail = user?['email']?.toString().toLowerCase() ?? '';

          return orderNumber.contains(queryLower) ||
                 customerName.contains(queryLower) ||
                 customerEmail.contains(queryLower);
        }).toList();
      }

      return filteredOrders;
    } catch (e) {
      throw Exception('Failed to fetch orders: $e');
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

  // Update order status
  Future<void> updateOrderStatus(String orderId, String status) async {
    try {
      final updateData = <String, dynamic>{
        'status': status,
        'updated_at': DateTime.now().toIso8601String(),
      };

      // Update production_status based on order status to pass down to other roles
      String productionStatus;
      switch (status.toLowerCase()) {
        case 'confirmed':
          productionStatus = 'pending'; // Ready for production assignment
          break;
        case 'processing':
          productionStatus = 'in_production'; // In production
          break;
        case 'shipped':
          productionStatus = 'shipped'; // Already shipped
          break;
        case 'delivered':
          productionStatus = 'shipped'; // Already shipped (delivered is final)
          // Set delivered_at timestamp
          updateData['delivered_at'] = DateTime.now().toIso8601String();
          break;
        case 'cancelled':
          productionStatus =
              'not_required'; // Cancelled orders don't need production
          break;
        default:
          // For 'pending', keep production_status as is or set to 'not_required'
          productionStatus = 'not_required';
      }

      updateData['production_status'] = productionStatus;

      await _supabase.from('orders').update(updateData).eq('id', orderId);

      if (status == 'confirmed' || status == 'processing') {
        await _workflowService.syncOrderPipeline(orderId);
      } else if (status == 'cancelled') {
        await _workflowService.refreshOrderProductionStatus(orderId);
      }
      
      // Sync custom design status when order status changes
      await _customDesignSync.syncCustomDesignStatusFromOrder(orderId);
    } catch (e) {
      throw Exception('Failed to update order status: $e');
    }
  }

  Future<void> approveOrder(String orderId) async {
    try {
      final order = await _supabase
          .from('orders')
          .select('requires_production, requires_customization, order_type, custom_design_id, payment_status')
          .eq('id', orderId)
          .maybeSingle();

      if (order == null) {
        throw Exception('Order not found');
      }

      final requiresProduction = order['requires_production'] == true;
      final requiresCustomization = order['requires_customization'] == true;
      final orderType = order['order_type'] as String?;
      final isCustomDesign = orderType == 'custom_design';
      
      // Check if payment is already paid/verified for custom design orders
      bool shouldGoToProduction = false;
      if (isCustomDesign && requiresProduction) {
        // Check if first installment is paid
        final payment = await _supabase
            .from('payments')
            .select('payment_status, payment_type, payment_installments(status)')
            .eq('order_id', orderId)
            .maybeSingle();
        
        if (payment != null) {
          final payStatus = payment['payment_status'] as String?;
          final payType = payment['payment_type'] as String?;
          
          // If full payment is paid, go directly to production
          if (payStatus == 'paid' || payStatus == 'verified') {
            shouldGoToProduction = true;
          }
          // If installment payment, check if first installment is paid
          else if (payType == 'installment') {
            final installments = payment['payment_installments'] as List?;
            if (installments != null && installments.isNotEmpty) {
              final firstInstallment = installments.firstWhere(
                (inst) => (inst['installment_number'] as int?) == 1,
                orElse: () => installments.first,
              );
              final instStatus = firstInstallment['status'] as String?;
              if (instStatus == 'paid' || instStatus == 'verified') {
                shouldGoToProduction = true;
              }
            }
          }
        }
      }
      
      // Determine order status based on requirements and payment status
      String status;
      String productionStatus;
      
      if (shouldGoToProduction) {
        // Payment is paid, go directly to in_production
        status = 'in_production';
        productionStatus = 'in_progress';
      } else if (requiresProduction || requiresCustomization) {
        // Payment not yet paid, wait for production
        status = 'waiting_for_production';
        productionStatus = 'pending';
      } else {
        // No production needed
        status = 'waiting_for_qc';
        productionStatus = 'quality_check';
      }

      await _supabase.from('orders').update({
        'status': status,
        'production_status': productionStatus,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', orderId);

      // Sync workflow pipeline - this will create workflow records for all order items
      await _workflowService.syncOrderPipeline(orderId);
      
      // If going directly to production, update workflow status to in_production
      if (shouldGoToProduction) {
        await _supabase
            .from('order_item_workflow')
            .update({
              'status': 'in_production',
              'production_started_at': DateTime.now().toIso8601String(),
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('order_id', orderId)
            .eq('status', 'approved');
      }
      
      // Sync custom design status (if custom design order)
      await _customDesignSync.syncCustomDesignStatusFromOrder(orderId);
    } catch (e) {
      throw Exception('Failed to approve order: $e');
    }
  }

  Future<void> rejectOrder(String orderId, {String? reason}) async {
    try {
      await _supabase.from('orders').update({
        'status': 'rejected',
        'production_status': 'not_required',
        if (reason != null && reason.isNotEmpty) 'admin_notes': reason,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', orderId);
      
      // Sync custom design status when order is rejected
      await _customDesignSync.syncCustomDesignStatusFromOrder(orderId);
    } catch (e) {
      throw Exception('Failed to reject order: $e');
    }
  }

  // Update order
  Future<void> updateOrder(String orderId, Map<String, dynamic> updates) async {
    try {
      updates['updated_at'] = DateTime.now().toIso8601String();
      await _supabase.from('orders').update(updates).eq('id', orderId);
    } catch (e) {
      throw Exception('Failed to update order: $e');
    }
  }

  // Get order statistics
  Future<Map<String, dynamic>> getOrderStats() async {
    try {
      final allOrders = await _supabase
          .from('orders')
          .select('status, payment_status, total_amount');
      final orders = List<Map<String, dynamic>>.from(allOrders);

      double totalRevenue = 0;
      for (var order in orders) {
        if (order['payment_status'] == 'paid') {
          totalRevenue += (order['total_amount'] as num?)?.toDouble() ?? 0;
        }
      }

      final stats = {
        'total': orders.length,
        'pending_admin_approval':
            orders.where((o) => o['status'] == 'pending_admin_approval').length,
        'pending': orders.where((o) => o['status'] == 'pending').length,
        'confirmed': orders.where((o) => o['status'] == 'confirmed').length,
        'processing': orders.where((o) => o['status'] == 'processing').length,
        'waiting_for_production':
            orders.where((o) => o['status'] == 'waiting_for_production').length,
        'waiting_for_qc':
            orders.where((o) => o['status'] == 'waiting_for_qc').length,
        'shipped': orders.where((o) => o['status'] == 'shipped').length,
        'delivered': orders.where((o) => o['status'] == 'delivered').length,
        'cancelled': orders.where((o) => o['status'] == 'cancelled').length,
        'rejected': orders.where((o) => o['status'] == 'rejected').length,
        'total_revenue': totalRevenue,
        'paid': orders.where((o) => o['payment_status'] == 'paid').length,
        'pending_payment': orders
            .where((o) => o['payment_status'] == 'pending')
            .length,
      };

      return stats;
    } catch (e) {
      throw Exception('Failed to fetch order stats: $e');
    }
  }
}
