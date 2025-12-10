import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'order_workflow_service.dart';

class QualityControllerService {
  final SupabaseClient _supabase = Supabase.instance.client;
  final OrderWorkflowService _workflowService = OrderWorkflowService();

  Future<List<Map<String, dynamic>>> getQualityItems({
    String? status,
    List<String>? allowedStatuses,
  }) async {
    try {
      debugPrint('QualityControllerService: Getting quality items with status: $status, allowedStatuses: $allowedStatuses');
      
      var query = _supabase.from('quality_checks').select('''
            *,
            order_items (
              *,
              furniture (*)
            ),
            orders (
              id,
              order_number,
              status,
              users!orders_customer_id_fkey (
                full_name,
                email
              )
            )
          ''');

      // Determine which statuses to include
      final List<String> statusFilters = status != null && status.isNotEmpty
          ? [status]
          : (allowedStatuses ?? ['pending', 'in_progress', 'failed']);

      // Check if we should exclude approved/passed items
      final shouldExcludeApproved = allowedStatuses == null || 
          (!allowedStatuses.contains('approved') && !allowedStatuses.contains('passed'));
      
      // Apply status filter - this already excludes approved/passed if they're not in the list
      // The inFilter ensures only the specified statuses are included
      if (statusFilters.isNotEmpty) {
        query = query.inFilter('status', statusFilters);
      }

      // DON'T filter by order status - this causes issues:
      // 1. When orders.status changes to 'ready_for_delivery', approved items won't show
      // 2. Quality checks should be viewable based on their own status, not order status
      // 3. The RLS policies already ensure QC can only see appropriate orders
      // Filtering by quality_check status is sufficient

      final records = await query.order('created_at', ascending: false);
      final recordsList = List<Map<String, dynamic>>.from(records);
      
      debugPrint('QualityControllerService: Found ${recordsList.length} quality check records before deduplication');
      
      // Deduplicate: Keep only one quality check per order_item_id
      // Priority: pending/in_progress/failed > approved/passed (for update screen)
      // This prevents showing duplicates if markProductionDone was called multiple times
      final Map<String, Map<String, dynamic>> uniqueChecks = {};
      
      for (final record in recordsList) {
        final orderItemId = record['order_item_id'] as String?;
        if (orderItemId == null) continue;
        
        final recordStatus = record['status'] as String? ?? '';
        final isApprovedOrPassed = recordStatus == 'approved' || recordStatus == 'passed';
        
        if (!uniqueChecks.containsKey(orderItemId)) {
          uniqueChecks[orderItemId] = record;
        } else {
          final existing = uniqueChecks[orderItemId]!;
          final existingStatus = existing['status'] as String? ?? '';
          final existingIsApprovedOrPassed = existingStatus == 'approved' || existingStatus == 'passed';
          
          // Priority: Keep non-approved items over approved items
          if (isApprovedOrPassed && !existingIsApprovedOrPassed) {
            // Keep existing (non-approved) record
            continue;
          } else if (!isApprovedOrPassed && existingIsApprovedOrPassed) {
            // Replace approved with non-approved
            uniqueChecks[orderItemId] = record;
          } else {
            // Both are same type (both approved or both non-approved)
            // Keep the most recent one
            final existingCreatedAt = existing['created_at'] as String?;
            final currentCreatedAt = record['created_at'] as String?;
            
            if (currentCreatedAt != null && existingCreatedAt != null) {
              try {
                final existingDate = DateTime.parse(existingCreatedAt);
                final currentDate = DateTime.parse(currentCreatedAt);
                if (currentDate.isAfter(existingDate)) {
                  uniqueChecks[orderItemId] = record;
                }
              } catch (_) {
                // If date parsing fails, keep existing
              }
            }
          }
        }
      }
      
      // Final filter: Remove any approved/passed items that slipped through
      // (This is a safety net in case the query filter didn't work)
      // Only apply this filter if we should exclude approved items
      if (shouldExcludeApproved) {
        final filteredChecks = uniqueChecks.values.where((check) {
          final status = check['status'] as String? ?? '';
          return status != 'approved' && status != 'passed';
        }).toList();
        debugPrint('QualityControllerService: Returning ${filteredChecks.length} quality items (approved excluded)');
        return filteredChecks;
      }
      
      debugPrint('QualityControllerService: Returning ${uniqueChecks.length} unique quality items');
      return uniqueChecks.values.toList();
    } catch (e) {
      debugPrint('QualityControllerService: Error fetching quality items: $e');
      throw Exception('Failed to fetch quality items: $e');
    }
  }

  Future<Map<String, dynamic>> updateQualityStatus({
    required String qualityCheckId,
    required String status,
    String? notes,
    Map<String, dynamic>? defects,
    List<String>? images,
  }) async {
    try {
      debugPrint('QualityControllerService: Updating quality check $qualityCheckId to status: $status');
      
      final controllerId = _supabase.auth.currentUser?.id;

      final payload = {
        'status': status,
        'notes': notes,
        'defects': defects,
        'images': images,
        'check_date': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
        if (controllerId != null) 'quality_controller_id': controllerId,
      };

      final record = await _supabase
          .from('quality_checks')
          .update(payload)
          .eq('id', qualityCheckId)
          .select()
          .single();

      final orderId = record['order_id'] as String;
      final orderItemId = record['order_item_id'] as String;

      // Update production_orders status
      await _supabase
          .from('production_orders')
          .update({
            'status': _mapQualityToProduction(status),
            'updated_at': DateTime.now().toIso8601String(),
            if (status == 'approved')
              'actual_completion_date': DateTime.now().toIso8601String(),
          })
          .eq('order_item_id', orderItemId);

      // Refresh production status (updates orders.production_status)
      await _workflowService.refreshOrderProductionStatus(orderId);
      debugPrint('QualityControllerService: Refreshed production status for order $orderId');

      // Check if all quality checks for this order are approved/passed
      final allQualityChecks = List<Map<String, dynamic>>.from(
        await _supabase
            .from('quality_checks')
            .select('status')
            .eq('order_id', orderId),
      );

      final allApproved = allQualityChecks.isNotEmpty &&
          allQualityChecks.every((qc) {
            final qcStatus = qc['status'] as String?;
            return qcStatus == 'approved' || qcStatus == 'passed';
          });

      // If all quality checks are approved, update order status to ready_for_delivery
      if (allApproved) {
        debugPrint('QualityControllerService: All quality checks approved for order $orderId, updating to ready_for_delivery');
        final now = DateTime.now().toIso8601String();
        await _supabase.from('orders').update({
          'status': 'ready_for_delivery',
          'updated_at': now,
        }).eq('id', orderId);
      } else {
        debugPrint('QualityControllerService: Not all quality checks approved yet for order $orderId');
      }

      await _ensureShippingRecordAndSync(orderId);
      debugPrint('QualityControllerService: Successfully updated quality status');

      return record;
    } catch (e) {
      debugPrint('QualityControllerService: Error updating quality status: $e');
      throw Exception('Failed to update quality status: $e');
    }
  }

  Future<void> approveForPackaging(String qualityCheckId) async {
    await updateQualityStatus(
      qualityCheckId: qualityCheckId,
      status: 'approved',
    );
  }

  String _mapQualityToProduction(String status) {
    switch (status) {
      case 'approved':
        return 'completed';
      case 'failed':
        return 'on_hold';
      case 'in_progress':
      case 'passed':
      case 'pending':
        return 'quality_check';
      default:
        return 'quality_check';
    }
  }

  Future<void> _ensureShippingRecordAndSync(String orderId) async {
    try {
      Map<String, dynamic>? shipping = await _supabase
          .from('shipping')
          .select('id, status')
          .eq('order_id', orderId)
          .maybeSingle();

      if (shipping == null) {
        final order = await _supabase
            .from('orders')
            .select('shipping_address, shipping_cost')
            .eq('id', orderId)
            .maybeSingle();

        if (order == null) return;

        final shippingAddress =
            (order['shipping_address'] as Map<String, dynamic>?) ?? {};
        final shippingMethod =
            shippingAddress['delivery_method']?.toString() ?? 'standard';
        final shippingCost = (order['shipping_cost'] as num?)?.toDouble() ?? 0.0;

        shipping = await _supabase
            .from('shipping')
            .insert({
              'order_id': orderId,
              'shipping_method': shippingMethod,
              'shipping_address': shippingAddress,
              'shipping_cost': shippingCost,
              'status': 'pending',
            })
            .select('id, status')
            .single();
      }

      final remaining = List<Map<String, dynamic>>.from(
        await _supabase
            .from('quality_checks')
            .select('id')
            .eq('order_id', orderId)
            .inFilter('status', ['pending', 'in_progress', 'failed']),
      );

      if (remaining.isEmpty) {
        final currentStatus = shipping['status'] as String? ?? 'pending';
        if (currentStatus == 'pending') {
          await _supabase
              .from('shipping')
              .update({
                'status': 'preparing',
                'updated_at': DateTime.now().toIso8601String(),
              })
              .eq('order_id', orderId);
        }
      }
    } catch (_) {
      // Swallow errors to avoid blocking QC workflow
    }
  }

  Future<void> markOrderReadyForDelivery(String orderId) async {
    try {
      final incomplete = await _supabase
          .from('quality_checks')
          .select('id')
          .eq('order_id', orderId)
          .inFilter('status', ['pending', 'in_progress', 'failed']);

      if (incomplete.isNotEmpty) {
        throw Exception(
          'All quality checks must be approved before packaging the order.',
        );
      }

      final now = DateTime.now().toIso8601String();

      await _supabase.from('orders').update({
        'status': 'ready_for_delivery',
        'production_status': 'ready_for_delivery',
        'updated_at': now,
      }).eq('id', orderId);

      final shipping = await _supabase
          .from('shipping')
          .select('id')
          .eq('order_id', orderId)
          .maybeSingle();

      if (shipping == null) {
        final order = await _supabase
            .from('orders')
            .select('shipping_address, shipping_cost')
            .eq('id', orderId)
            .maybeSingle();

        if (order != null) {
          final shippingAddress =
              (order['shipping_address'] as Map<String, dynamic>?) ?? {};
          final shippingMethod =
              shippingAddress['delivery_method']?.toString() ?? 'standard';
          final shippingCost =
              (order['shipping_cost'] as num?)?.toDouble() ?? 0.0;

          await _supabase.from('shipping').insert({
            'order_id': orderId,
            'shipping_method': shippingMethod,
            'shipping_address': shippingAddress,
            'shipping_cost': shippingCost,
            'status': 'ready_for_delivery',
            'updated_at': now,
          });
        }
      } else {
        await _supabase.from('shipping').update({
          'status': 'ready_for_delivery',
          'updated_at': now,
        }).eq('order_id', orderId);
      }
    } catch (e) {
      throw Exception('Failed to mark order ready for delivery: $e');
    }
  }
}
