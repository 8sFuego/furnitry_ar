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
              production_status,
              users!orders_customer_id_fkey (
                full_name,
                email
              )
            )
          ''');

      if (status != null && status.isNotEmpty) {
        query = query.eq('status', status);
      } else if (allowedStatuses != null && allowedStatuses.isNotEmpty) {
        query = query.inFilter('status', allowedStatuses);
      }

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
}
