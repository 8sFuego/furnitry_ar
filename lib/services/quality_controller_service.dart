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

      final List<String> statusFilters = status != null && status.isNotEmpty
          ? [status]
          : (allowedStatuses ?? ['pending', 'in_progress', 'failed', 'approved']);

      if (statusFilters.isNotEmpty) {
        query = query.inFilter('status', statusFilters);
      }

      query = query.eq('orders.status', 'waiting_for_qc');

      final records = await query.order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(records);
    } catch (e) {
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

      await _supabase
          .from('production_orders')
          .update({
            'status': _mapQualityToProduction(status),
            'updated_at': DateTime.now().toIso8601String(),
            if (status == 'approved')
              'actual_completion_date': DateTime.now().toIso8601String(),
          })
          .eq('order_item_id', orderItemId);

      await _workflowService.refreshOrderProductionStatus(orderId);
      await _ensureShippingRecordAndSync(orderId);

      return record;
    } catch (e) {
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
            .not('status', 'in', '("approved","passed")'),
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
          .not('status', 'in', '("approved","passed")');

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
