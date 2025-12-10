import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Handles cross-team workflow orchestration for production and quality control.
/// Uses the unified order_item_workflow table for simplified tracking.
class OrderWorkflowService {
  OrderWorkflowService._internal();

  static final OrderWorkflowService _instance =
      OrderWorkflowService._internal();

  factory OrderWorkflowService() => _instance;

  final SupabaseClient _supabase = Supabase.instance.client;

  /// Ensures workflow records exist for every order item.
  ///
  /// Orders that already have corresponding workflow records will be updated so their
  /// statuses stay in sync with the latest stock availability.
  Future<void> syncOrderPipeline(String orderId) async {
    if (orderId.isEmpty) {
      debugPrint('OrderWorkflowService: syncOrderPipeline called with empty orderId');
      return;
    }

    debugPrint('OrderWorkflowService: Syncing order pipeline for order $orderId');

    final orderRecord = await _supabase
        .from('orders')
        .select('requires_customization, requires_production')
        .eq('id', orderId)
        .maybeSingle();

    final orderRequiresCustomization =
        orderRecord?['requires_customization'] == true;
    final orderRequiresProduction =
        orderRecord?['requires_production'] == true;

    final orderItems = List<Map<String, dynamic>>.from(
      await _supabase
          .from('order_items')
          .select('''
          id,
          order_id,
          quantity,
          furniture_id,
          furniture (id, name, stock_quantity)
        ''')
          .eq('order_id', orderId),
    );

    if (orderItems.isEmpty) return;

    final existingWorkflows = List<Map<String, dynamic>>.from(
      await _supabase
          .from('order_item_workflow')
          .select('id, order_item_id, status')
          .eq('order_id', orderId),
    );

    final workflowByItemId = <String, Map<String, dynamic>>{};
    for (final entry in existingWorkflows) {
      final key = _stringify(entry['order_item_id']);
      if (key != null) {
        workflowByItemId[key] = entry;
      }
    }

    for (final item in orderItems) {
      final itemId = _stringify(item['id']);
      if (itemId == null) continue;

      final quantity = (item['quantity'] as num?)?.toInt() ?? 0;
      final furniture = item['furniture'] as Map<String, dynamic>?;
      final furnitureId = item['furniture_id'];
      
      // ✅ Explicit handling for custom designs (NULL furniture_id)
      final isCustomDesign = furnitureId == null;
      
      // Determine initial status based on stock and requirements
      final String nextStatus;
      final String priority;
      final String? productionNotes;
      
      if (isCustomDesign) {
        // Custom design - always requires production
        nextStatus = 'approved';
        priority = 'high';
        productionNotes = 'Custom design order. Requires production.';
      } else {
        // Regular order - check stock availability
        // furniture may be null if join failed, so use null-safe operator
        final currentStock = (furniture?['stock_quantity'] as num?)?.toInt() ?? 0;
        final hasStock = currentStock >= quantity && quantity > 0;
        final shouldSkipProduction = hasStock && !orderRequiresCustomization && !orderRequiresProduction;
        
        if (shouldSkipProduction) {
          // Has stock and no customization/production needed - go straight to QC
          nextStatus = 'quality_check';
          priority = 'normal';
          productionNotes = 'Ready stock detected. Routed directly to quality control.';
        } else if (orderRequiresCustomization || orderRequiresProduction) {
          // Needs production
          nextStatus = 'approved';
          priority = 'high';
          productionNotes = orderRequiresCustomization
              ? 'Customer requested customization. Requires production.'
              : 'Insufficient stock. Requires production.';
        } else {
          // Default: approved (ready for production)
          nextStatus = 'approved';
          priority = 'normal';
          productionNotes = null;
        }
      }

      final payload = {
        'order_id': orderId,
        'order_item_id': itemId,
        'status': nextStatus,
        'priority': priority,
        if (productionNotes != null) 'production_notes': productionNotes,
      };

      final existing = workflowByItemId[itemId];
      if (existing == null) {
        await _supabase.from('order_item_workflow').insert(payload);
        debugPrint('OrderWorkflowService: Created workflow for item $itemId with status $nextStatus');
      } else {
        final existingStatus = existing['status'] as String?;
        // Only update if status should change
        if (existingStatus != nextStatus) {
          await _supabase
              .from('order_item_workflow')
              .update({
                'status': nextStatus,
                'priority': priority,
                if (productionNotes != null) 'production_notes': productionNotes,
                'updated_at': DateTime.now().toIso8601String(),
              })
              .eq('id', existing['id']);
          debugPrint('OrderWorkflowService: Updated workflow for item $itemId to status $nextStatus');
        }
      }
    }

    await refreshOrderProductionStatus(orderId);
    debugPrint('OrderWorkflowService: Completed sync for order $orderId');
  }

  /// Ensures workflow records exist for order items that need QC.
  Future<void> ensureQualityChecksForOrder(String orderId) async {
    if (orderId.isEmpty) return;

    final qcCandidates = List<Map<String, dynamic>>.from(
      await _supabase
          .from('order_item_workflow')
          .select('id, order_item_id')
          .eq('order_id', orderId)
          .inFilter('status', ['quality_check', 'in_production']),
    );

    for (final candidate in qcCandidates) {
      final workflowId = _stringify(candidate['id']);
      if (workflowId != null) {
        // Update status to quality_check if it's in_production
        final currentStatus = candidate['status'] as String?;
        if (currentStatus == 'in_production') {
          await _supabase
              .from('order_item_workflow')
              .update({
                'status': 'quality_check',
                'production_completed_at': DateTime.now().toIso8601String(),
                'updated_at': DateTime.now().toIso8601String(),
              })
              .eq('id', workflowId);
        }
      }
    }

    await refreshOrderProductionStatus(orderId);
  }

  /// Recomputes the aggregated production status that customers and admins see.
  Future<void> refreshOrderProductionStatus(String orderId) async {
    if (orderId.isEmpty) {
      debugPrint('OrderWorkflowService: refreshOrderProductionStatus called with empty orderId');
      return;
    }

    debugPrint('OrderWorkflowService: Refreshing production status for order $orderId');

    final currentOrder = await _supabase
        .from('orders')
        .select('production_status')
        .eq('id', orderId)
        .maybeSingle();

    final workflows = List<Map<String, dynamic>>.from(
      await _supabase
          .from('order_item_workflow')
          .select('status')
          .eq('order_id', orderId),
    );

    if (workflows.isEmpty) {
      debugPrint('OrderWorkflowService: No workflow records found, setting to not_required');
      await _supabase
          .from('orders')
          .update({
            'production_status': 'not_required',
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', orderId);
      return;
    }

    final workflowStatuses = workflows
        .map<String>((row) => (row['status'] as String?) ?? 'pending_approval')
        .toList();

    final aggregated = _deriveProductionStatus(workflowStatuses);

    final existingProductionStatus =
        currentOrder?['production_status'] as String?;
    
    // Don't update if status hasn't changed (prevents loops)
    if (existingProductionStatus == aggregated) {
      debugPrint('OrderWorkflowService: Production status unchanged ($aggregated), skipping update');
      return;
    }
    
    // Don't downgrade from 'shipped' status
    if (existingProductionStatus == 'shipped' && aggregated != 'shipped') {
      debugPrint('OrderWorkflowService: Preventing downgrade from shipped status');
      return;
    }

    // Only update if the status actually changed
    debugPrint('OrderWorkflowService: Updating production_status from $existingProductionStatus to $aggregated');
    await _supabase
        .from('orders')
        .update({
          'production_status': aggregated,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', orderId);
    
    debugPrint('OrderWorkflowService: Successfully updated production_status to $aggregated');
  }

  /// Derives aggregated production status from workflow statuses.
  String _deriveProductionStatus(List<String> workflowStatuses) {
    if (workflowStatuses.isEmpty) {
      return 'not_required';
    }

    // If all items are ready to ship, order is ready for delivery
    if (workflowStatuses.every((status) => status == 'ready_to_ship')) {
      return 'ready_for_delivery';
    }

    // If all items are QC approved, order is ready for delivery
    if (workflowStatuses.every((status) => status == 'qc_approved')) {
      return 'ready_for_delivery';
    }

    // If any item is in production, order is in progress
    if (workflowStatuses.any((status) => status == 'in_production')) {
      return 'in_progress';
    }

    // If any item is in quality check or QC failed, order is in quality check
    if (workflowStatuses.any((status) => 
        status == 'quality_check' || status == 'qc_failed')) {
      return 'quality_check';
    }

    // If all items are approved (ready for production), order is pending
    if (workflowStatuses.every((status) => status == 'approved')) {
      return 'pending';
    }

    // If any item is pending approval, order is pending
    if (workflowStatuses.any((status) => status == 'pending_approval')) {
      return 'pending';
    }

    // Default: pending
    return 'pending';
  }

  String? _stringify(dynamic value) {
    if (value == null) return null;
    return value is String ? value : value.toString();
  }
}
