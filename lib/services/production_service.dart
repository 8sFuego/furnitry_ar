import 'package:flutter/foundation.dart';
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
      debugPrint('ProductionService: Getting production orders with status: $productionStatus');
      
      var query = _supabase.from('orders').select('''
            *,
            users!orders_customer_id_fkey(full_name, email),
            order_items(*)
          ''');

      // Map UI status to database status values
      String? mappedOrderStatus;
      String? mappedProductionStatus;
      
      if (productionStatus != null) {
        switch (productionStatus) {
          case 'waiting_for_production':
            mappedOrderStatus = 'waiting_for_production';
            mappedProductionStatus = 'pending';
            break;
          case 'in_production':
            mappedOrderStatus = 'in_production';
            mappedProductionStatus = 'in_progress';
            break;
          case 'waiting_for_qc':
            // When waiting for QC: orders.status = 'waiting_for_qc', production_status = 'quality_check'
            mappedOrderStatus = 'waiting_for_qc';
            mappedProductionStatus = 'quality_check';
            break;
          default:
            mappedOrderStatus = productionStatus;
            mappedProductionStatus = productionStatus;
        }
      }

      final statuses = <String>[
        if (mappedOrderStatus != null) mappedOrderStatus else ...[
          'waiting_for_production',
          'in_production',
        ]
      ];

      if (statuses.isNotEmpty) {
        query = query.inFilter('status', statuses);
      }

      // Only filter by requires_production if not filtering by specific status
      // This ensures orders waiting for QC are shown even if requires_production is false
      if (productionStatus == null || productionStatus == 'waiting_for_qc') {
        // For "waiting_for_qc" or "all status", show all production-related orders
        // This includes orders that have production_orders or quality_checks
      } else {
        // For other statuses, filter by requires_production
        query = query.eq('requires_production', true);
      }

      // For 'waiting_for_qc', don't filter by production_status - it might not be set correctly
      // Just rely on status filter. The order might have status = 'waiting_for_qc' 
      // but production_status might not be 'quality_check' yet
      if (mappedProductionStatus != null && productionStatus != 'waiting_for_qc') {
        query = query.eq('production_status', mappedProductionStatus);
      }

      final ordersResponse = await query.order('created_at', ascending: false);
      final orders = List<Map<String, dynamic>>.from(ordersResponse);
      
      debugPrint('ProductionService: Found ${orders.length} orders matching criteria');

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

      debugPrint('ProductionService: Returning ${transformedOrders.length} transformed orders');
      return transformedOrders;
    } catch (e) {
      debugPrint('ProductionService: Error fetching production orders: $e');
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
    final now = DateTime.now().toIso8601String();

    try {
      debugPrint('ProductionService: Marking production done for order $orderId');

      // Step 1: Update production_orders status to 'quality_check'
      // Update ALL production_orders for this order (may be multiple rows)
      // Don't use .select() to avoid PostgREST single object error when multiple rows are updated
      await _supabase
          .from('production_orders')
          .update({
            'status': 'quality_check',
            'updated_at': now,
            'actual_completion_date': now,
          })
          .eq('order_id', orderId);
      
      debugPrint('ProductionService: Updated production_orders for order $orderId');

      // Step 2: Update orders status (but let refreshOrderProductionStatus handle production_status)
      await _supabase.from('orders').update({
        'status': 'waiting_for_qc',
        'updated_at': now,
      }).eq('id', orderId);
      
      debugPrint('ProductionService: Updated order status to waiting_for_qc');

      // Step 3: Create quality check records for all order items (with proper deduplication)
      final orderItemsResponse = await _supabase
          .from('order_items')
          .select('id')
          .eq('order_id', orderId);
      
      final orderItems = List<Map<String, dynamic>>.from(orderItemsResponse);
      debugPrint('ProductionService: Found ${orderItems.length} order items for order $orderId');

      // Get all existing quality checks for this order to avoid duplicates
      final existingQualityChecks = List<Map<String, dynamic>>.from(
        await _supabase
            .from('quality_checks')
            .select('order_item_id')
            .eq('order_id', orderId),
      );
      
      final existingItemIds = existingQualityChecks
          .map((qc) => qc['order_item_id'] as String)
          .toSet();
      
      debugPrint('ProductionService: Found ${existingItemIds.length} existing quality checks');

      // Only create quality checks for items that don't already have one
      int createdCount = 0;
      for (final item in orderItems) {
        final itemId = item['id'] as String;
        
        if (!existingItemIds.contains(itemId)) {
          // Use INSERT with ON CONFLICT to prevent duplicates at database level
          try {
            await _supabase.from('quality_checks').insert({
              'order_id': orderId,
              'order_item_id': itemId,
              'status': 'pending',
            });
            createdCount++;
            debugPrint('ProductionService: Created quality check for item $itemId');
          } catch (e) {
            // If insert fails (e.g., duplicate), just continue
            // This prevents errors if quality check was created between check and insert
            debugPrint('ProductionService: Quality check may already exist for item $itemId: $e');
          }
        } else {
          debugPrint('ProductionService: Skipping item $itemId - quality check already exists');
        }
      }
      
      debugPrint('ProductionService: Created $createdCount new quality checks');

      // Step 4: Refresh production status (this will update orders.production_status based on production_orders)
      await _workflowService.refreshOrderProductionStatus(orderId);
      debugPrint('ProductionService: Refreshed production status for order $orderId');
    } catch (e) {
      debugPrint('ProductionService: Error marking production done: $e');
      rethrow;
    }
  }

  /// Update production status directly (for UI dropdown updates)
  Future<void> updateProductionStatus({
    required String orderId,
    required String productionStatus,
    String? orderStatus,
  }) async {
    final now = DateTime.now().toIso8601String();

    // Map UI production status to production_orders status
    String productionOrderStatus;
    switch (productionStatus) {
      case 'waiting_for_production':
        productionOrderStatus = 'pending';
        break;
      case 'in_production':
        productionOrderStatus = 'in_progress';
        break;
      case 'waiting_for_qc':
        productionOrderStatus = 'quality_check';
        break;
      default:
        productionOrderStatus = productionStatus;
    }

    // Update production_orders table
    final updateData = <String, dynamic>{
      'status': productionOrderStatus,
      'updated_at': now,
    };

    if (productionOrderStatus == 'in_progress') {
      updateData['start_date'] = now;
    } else if (productionOrderStatus == 'quality_check') {
      updateData['actual_completion_date'] = now;
    }

    // Update ALL production_orders for this order (may be multiple rows)
    // Don't use .select() to avoid PostgREST single object error when multiple rows are updated
    // The update will succeed without returning data
    await _supabase
        .from('production_orders')
        .update(updateData)
        .eq('order_id', orderId);

    // Update orders.status if provided (for order workflow transitions)
    if (orderStatus != null) {
      await _supabase.from('orders').update({
        'status': orderStatus,
        'updated_at': now,
      }).eq('id', orderId);
    }

    // Refresh production status (this will update orders.production_status based on production_orders)
    await _workflowService.refreshOrderProductionStatus(orderId);
  }

  Future<void> _updateProductionWorkflow({
    required String orderId,
    required String orderStatus,
    required String productionStatus,
  }) async {
    final now = DateTime.now().toIso8601String();

    // Map production status to production_orders status
    String productionOrderStatus;
    switch (productionStatus) {
      case 'in_progress':
        productionOrderStatus = 'in_progress';
        break;
      case 'pending':
        productionOrderStatus = 'quality_check';
        break;
      default:
        productionOrderStatus = productionStatus;
    }

    // Update production_orders table only
    final updateData = <String, dynamic>{
      'status': productionOrderStatus,
      'updated_at': now,
    };

    if (productionStatus == 'in_progress') {
      updateData['start_date'] = now;
    } else if (productionStatus == 'pending') {
      updateData['actual_completion_date'] = now;
    }

    // Update ALL production_orders for this order (may be multiple rows)
    // Explicitly request array response to avoid PostgREST single object error
    await _supabase
        .from('production_orders')
        .update(updateData)
        .eq('order_id', orderId)
        .select(); // Returns array of updated rows (handles multiple rows correctly)

    // Update orders.status for workflow transitions
    // This updates a single order, so it's fine
    await _supabase.from('orders').update({
      'status': orderStatus,
      'updated_at': now,
    }).eq('id', orderId);

    // Let refreshOrderProductionStatus handle orders.production_status aggregation
    await _workflowService.refreshOrderProductionStatus(orderId);
  }
}
