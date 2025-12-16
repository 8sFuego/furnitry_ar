import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

import '../utils/order_status_constants.dart';
import 'order_workflow_service.dart';

/// Centralized service for managing order status updates
/// 
/// This service provides validated, synchronized status updates across
/// orders, order_item_workflow, and delivery_assignments tables.
class OrderStatusService {
  OrderStatusService._internal();
  
  static final OrderStatusService _instance = OrderStatusService._internal();
  factory OrderStatusService() => _instance;
  
  final SupabaseClient _supabase = Supabase.instance.client;
  final OrderWorkflowService _workflowService = OrderWorkflowService();

  /// Update order status with validation and automatic synchronization
  /// 
  /// [orderId] - The order to update
  /// [newStatus] - The new status (use OrderStatus constants)
  /// [reason] - Optional reason for status change
  /// [validateTransition] - Whether to validate the transition (default: true)
  /// [syncProductionStatus] - Whether to sync production_status (default: true)
  Future<void> updateOrderStatus({
    required String orderId,
    required String newStatus,
    String? reason,
    bool validateTransition = true,
    bool syncProductionStatus = true,
  }) async {
    try {
      debugPrint('OrderStatusService: Updating order $orderId to status: $newStatus');
      
      // 1. Get current status
      final order = await _supabase
          .from('orders')
          .select('status, production_status')
          .eq('id', orderId)
          .maybeSingle();
      
      if (order == null) {
        throw Exception('Order not found: $orderId');
      }
      
      final currentStatus = order['status'] as String? ?? '';
      
      // 2. Validate transition
      if (validateTransition && currentStatus.isNotEmpty) {
        if (!OrderStatus.isValidOrderStatusTransition(currentStatus, newStatus)) {
          throw Exception(
            'Invalid status transition: $currentStatus → $newStatus. '
            'Valid next statuses: ${OrderStatus.getValidNextOrderStatuses(currentStatus)}'
          );
        }
      }
      
      // 3. Update order status
      final updateData = <String, dynamic>{
        'status': newStatus,
        'updated_at': DateTime.now().toIso8601String(),
      };
      
      if (reason != null && reason.isNotEmpty) {
        updateData['notes'] = reason;
      }
      
      // Set delivered_at timestamp if delivered
      if (newStatus == OrderStatus.delivered) {
        updateData['delivered_at'] = DateTime.now().toIso8601String();
      }
      
      await _supabase
          .from('orders')
          .update(updateData)
          .eq('id', orderId);
      
      debugPrint('OrderStatusService: Updated order status to $newStatus');
      
      // 4. Auto-sync production_status if needed
      if (syncProductionStatus) {
        if (newStatus == OrderStatus.waitingForProduction ||
            newStatus == OrderStatus.inProduction ||
            newStatus == OrderStatus.waitingForQc ||
            newStatus == OrderStatus.readyForDelivery) {
          await _workflowService.refreshOrderProductionStatus(orderId);
          debugPrint('OrderStatusService: Synced production_status');
        }
      }
      
      // 5. Create status history (if table exists)
      await _createStatusHistory(orderId, currentStatus, newStatus, reason);
      
    } catch (e) {
      debugPrint('OrderStatusService: Error updating order status: $e');
      rethrow;
    }
  }

  /// Update workflow status and automatically sync order status
  /// 
  /// [workflowId] - The workflow record to update
  /// [newStatus] - The new workflow status (use OrderStatus constants)
  /// [notes] - Optional notes
  /// [defects] - Optional defects (for QC)
  /// [images] - Optional images (for QC)
  Future<void> updateWorkflowStatus({
    required String workflowId,
    required String newStatus,
    String? notes,
    Map<String, dynamic>? defects,
    List<String>? images,
  }) async {
    try {
      debugPrint('OrderStatusService: Updating workflow $workflowId to status: $newStatus');
      
      // 1. Get current workflow status
      final workflow = await _supabase
          .from('order_item_workflow')
          .select('status, order_id, order_item_id')
          .eq('id', workflowId)
          .maybeSingle();
      
      if (workflow == null) {
        throw Exception('Workflow record not found: $workflowId');
      }
      
      final currentStatus = workflow['status'] as String? ?? '';
      final orderId = workflow['order_id'] as String;
      
      // 2. Validate transition
      if (!OrderStatus.isValidWorkflowStatusTransition(currentStatus, newStatus)) {
        throw Exception(
          'Invalid workflow status transition: $currentStatus → $newStatus. '
          'Valid next statuses: ${OrderStatus.getValidNextWorkflowStatuses(currentStatus)}'
        );
      }
      
      // 3. Prepare update data
      final updateData = <String, dynamic>{
        'status': newStatus,
        'updated_at': DateTime.now().toIso8601String(),
      };
      
      // Set timestamps based on status
      if (newStatus == OrderStatus.inProductionWorkflow) {
        updateData['production_started_at'] = DateTime.now().toIso8601String();
      } else if (newStatus == OrderStatus.qualityCheckWorkflow) {
        updateData['production_completed_at'] = DateTime.now().toIso8601String();
      } else if (newStatus == OrderStatus.qcApproved) {
        updateData['qc_completed_at'] = DateTime.now().toIso8601String();
        if (workflow['qc_started_at'] == null) {
          updateData['qc_started_at'] = DateTime.now().toIso8601String();
        }
      }
      
      // Add notes and QC data
      if (notes != null) {
        if (newStatus == OrderStatus.qcApproved || newStatus == OrderStatus.qcFailed) {
          updateData['qc_notes'] = notes;
        } else {
          updateData['production_notes'] = notes;
        }
      }
      
      if (defects != null) {
        updateData['qc_defects'] = defects;
      }
      
      if (images != null) {
        updateData['qc_images'] = images;
      }
      
      // 4. Update workflow
      await _supabase
          .from('order_item_workflow')
          .update(updateData)
          .eq('id', workflowId);
      
      debugPrint('OrderStatusService: Updated workflow status to $newStatus');
      
      // 5. Refresh production status
      await _workflowService.refreshOrderProductionStatus(orderId);
      
      // 6. Auto-sync order status based on all workflow items
      await _syncOrderStatusFromWorkflow(orderId);
      
    } catch (e) {
      debugPrint('OrderStatusService: Error updating workflow status: $e');
      rethrow;
    }
  }

  /// Update delivery status and automatically sync order status
  /// 
  /// [assignmentId] - The delivery assignment to update
  /// [newStatus] - The new delivery status (use OrderStatus constants)
  /// [notes] - Optional delivery notes
  Future<void> updateDeliveryStatus({
    required String assignmentId,
    required String newStatus,
    String? notes,
  }) async {
    try {
      debugPrint('OrderStatusService: Updating delivery $assignmentId to status: $newStatus');
      
      // 1. Get assignment
      final assignment = await _supabase
          .from('delivery_assignments')
          .select('id, status, order_id')
          .eq('id', assignmentId)
          .maybeSingle();
      
      if (assignment == null) {
        throw Exception('Delivery assignment not found: $assignmentId');
      }
      
      final currentStatus = assignment['status'] as String? ?? '';
      final orderId = assignment['order_id'] as String;
      
      // 2. Validate transition
      if (!OrderStatus.isValidDeliveryStatusTransition(currentStatus, newStatus)) {
        throw Exception(
          'Invalid delivery status transition: $currentStatus → $newStatus. '
          'Valid next statuses: ${OrderStatus.getValidNextDeliveryStatuses(currentStatus)}'
        );
      }
      
      // 3. Prepare update data
      final now = DateTime.now().toIso8601String();
      final updateData = <String, dynamic>{
        'status': newStatus,
        'updated_at': now,
      };
      
      // Set timestamps based on status
      if (newStatus == OrderStatus.pickedUp && assignment['picked_up_at'] == null) {
        updateData['picked_up_at'] = now;
      }
      
      if ([OrderStatus.inTransit, OrderStatus.outForDeliveryDel].contains(newStatus)) {
        if (assignment['picked_up_at'] == null) {
          updateData['picked_up_at'] = now;
        }
        if (assignment['shipped_at'] == null) {
          updateData['shipped_at'] = now;
        }
      }
      
      if (newStatus == OrderStatus.deliveredDel) {
        updateData['delivered_at'] = now;
        if (assignment['shipped_at'] == null) {
          updateData['shipped_at'] = now;
        }
      }
      
      if (notes != null && notes.isNotEmpty) {
        updateData['delivery_notes'] = notes;
      }
      
      // 4. Update delivery assignment
      await _supabase
          .from('delivery_assignments')
          .update(updateData)
          .eq('id', assignmentId);
      
      debugPrint('OrderStatusService: Updated delivery status to $newStatus');
      
      // 5. Sync order status based on delivery status
      final orderStatus = OrderStatus.deliveryToOrderStatus(newStatus);
      if (orderStatus != null) {
        await updateOrderStatus(
          orderId: orderId,
          newStatus: orderStatus,
          validateTransition: false, // Already validated delivery transition
          syncProductionStatus: false, // Delivery doesn't affect production
        );
      }
      
    } catch (e) {
      debugPrint('OrderStatusService: Error updating delivery status: $e');
      rethrow;
    }
  }

  /// Sync order status based on all workflow items
  /// 
  /// This determines the order status by checking all workflow items
  /// and updates orders.status accordingly.
  Future<void> _syncOrderStatusFromWorkflow(String orderId) async {
    try {
      // Get all workflow statuses for the order
      final workflows = await _supabase
          .from('order_item_workflow')
          .select('status')
          .eq('order_id', orderId);
      
      if (workflows.isEmpty) {
        debugPrint('OrderStatusService: No workflow records found for order $orderId');
        return;
      }
      
      final statuses = workflows
          .map<String>((w) => w['status'] as String? ?? '')
          .toList();
      
      // Determine order status from workflow statuses
      String? newOrderStatus;
      
      // If all items are QC approved or ready to ship → ready for delivery
      if (statuses.every((s) => 
          s == OrderStatus.qcApproved || s == OrderStatus.readyToShip)) {
        newOrderStatus = OrderStatus.readyForDelivery;
      }
      // If any item is in production → in production
      else if (statuses.any((s) => s == OrderStatus.inProductionWorkflow)) {
        newOrderStatus = OrderStatus.inProduction;
      }
      // If any item is in QC → waiting for QC
      else if (statuses.any((s) => 
          s == OrderStatus.qualityCheckWorkflow || s == OrderStatus.qcFailed)) {
        newOrderStatus = OrderStatus.waitingForQc;
      }
      // If all items are approved → waiting for production
      else if (statuses.every((s) => s == OrderStatus.approved)) {
        newOrderStatus = OrderStatus.waitingForProduction;
      }
      
      // Update order status if different
      if (newOrderStatus != null) {
        final currentOrder = await _supabase
            .from('orders')
            .select('status')
            .eq('id', orderId)
            .maybeSingle();
        
        final currentStatus = currentOrder?['status'] as String? ?? '';
        
        if (currentStatus != newOrderStatus) {
          // Only update if transition is valid
          if (currentStatus.isEmpty || 
              OrderStatus.isValidOrderStatusTransition(currentStatus, newOrderStatus)) {
            await _supabase.from('orders').update({
              'status': newOrderStatus,
              'updated_at': DateTime.now().toIso8601String(),
            }).eq('id', orderId);
            
            debugPrint('OrderStatusService: Auto-synced order status to $newOrderStatus');
          } else {
            debugPrint(
              'OrderStatusService: Cannot auto-sync order status: '
              'Invalid transition $currentStatus → $newOrderStatus'
            );
          }
        }
      }
    } catch (e) {
      debugPrint('OrderStatusService: Error syncing order status from workflow: $e');
      // Don't throw - this is a background sync operation
    }
  }

  /// Create status history record (if table exists)
  Future<void> _createStatusHistory(
    String orderId,
    String fromStatus,
    String toStatus,
    String? reason,
  ) async {
    try {
      // Check if order_status_history table exists
      final tableExists = await _supabase
          .rpc('check_table_exists', params: {'table_name': 'order_status_history'})
          .catchError((_) => false);
      
      if (tableExists == true) {
        final userId = _supabase.auth.currentUser?.id;
        
        await _supabase.from('order_status_history').insert({
          'order_id': orderId,
          'from_status': fromStatus.isEmpty ? null : fromStatus,
          'to_status': toStatus,
          'changed_by': userId,
          'reason': reason,
          'created_at': DateTime.now().toIso8601String(),
        });
      }
    } catch (e) {
      // Don't throw - status history is optional
      debugPrint('OrderStatusService: Could not create status history: $e');
    }
  }

  /// Get status history for an order
  Future<List<Map<String, dynamic>>> getStatusHistory(String orderId) async {
    try {
      final history = await _supabase
          .from('order_status_history')
          .select('*')
          .eq('order_id', orderId)
          .order('created_at', ascending: false);
      
      return List<Map<String, dynamic>>.from(history);
    } catch (e) {
      debugPrint('OrderStatusService: Error getting status history: $e');
      return [];
    }
  }
}


































