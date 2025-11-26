import 'package:supabase_flutter/supabase_flutter.dart';

/// Handles cross-team workflow orchestration for production and quality control.
class OrderWorkflowService {
  OrderWorkflowService._internal();

  static final OrderWorkflowService _instance =
      OrderWorkflowService._internal();

  factory OrderWorkflowService() => _instance;

  final SupabaseClient _supabase = Supabase.instance.client;

  /// Ensures production_orders and quality_checks records exist for every order item.
  ///
  /// Orders that already have corresponding workflow records will be updated so their
  /// statuses stay in sync with the latest stock availability.
  Future<void> syncOrderPipeline(String orderId) async {
    if (orderId.isEmpty) return;

    final orderRecord = await _supabase
        .from('orders')
        .select('requires_customization')
        .eq('id', orderId)
        .maybeSingle();

    final orderRequiresCustomization =
        orderRecord?['requires_customization'] == true;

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

    final existingProductionOrders = List<Map<String, dynamic>>.from(
      await _supabase
          .from('production_orders')
          .select('id, order_item_id, status')
          .eq('order_id', orderId),
    );

    final productionByItemId = <String, Map<String, dynamic>>{};
    for (final entry in existingProductionOrders) {
      final key = _stringify(entry['order_item_id']);
      if (key != null) {
        productionByItemId[key] = entry;
      }
    }

    for (final item in orderItems) {
      final itemId = _stringify(item['id']);
      if (itemId == null) continue;

      final quantity = (item['quantity'] as num?)?.toInt() ?? 0;
      final furniture = item['furniture'] as Map<String, dynamic>?;
      final currentStock = (furniture?['stock_quantity'] as num?)?.toInt() ?? 0;
      final hasStock = currentStock >= quantity && quantity > 0;
      final shouldSkipProduction = hasStock && !orderRequiresCustomization;
      final nextStatus = shouldSkipProduction ? 'quality_check' : 'pending';
      final priority = shouldSkipProduction ? 'normal' : 'high';
      final productionNotes = shouldSkipProduction
          ? 'Ready stock detected. Routed directly to quality control.'
          : orderRequiresCustomization
              ? 'Customer requested customization. Requires production.'
              : 'Insufficient stock. Requires production.';

      final payload = {
        'order_id': orderId,
        'order_item_id': itemId,
        'status': nextStatus,
        'priority': priority,
        'production_notes': productionNotes,
      };

      final existing = productionByItemId[itemId];
      if (existing == null) {
        await _supabase.from('production_orders').insert(payload);
      } else if ((existing['status'] as String?) != nextStatus) {
        await _supabase
            .from('production_orders')
            .update({
              'status': nextStatus,
              'priority': priority,
              'production_notes': payload['production_notes'],
            })
            .eq('id', existing['id']);
      }

      if (shouldSkipProduction) {
        await _ensureQualityCheckRecord(orderId: orderId, orderItemId: itemId);
      }
    }

    await refreshOrderProductionStatus(orderId);
  }

  /// Ensures every production order that reached QC has a matching quality check record.
  Future<void> ensureQualityChecksForOrder(String orderId) async {
    if (orderId.isEmpty) return;

    final qcCandidates = List<Map<String, dynamic>>.from(
      await _supabase
          .from('production_orders')
          .select('order_item_id')
          .eq('order_id', orderId)
          .eq('status', 'quality_check'),
    );

    for (final candidate in qcCandidates) {
      final itemId = _stringify(candidate['order_item_id']);
      if (itemId != null) {
        await _ensureQualityCheckRecord(orderId: orderId, orderItemId: itemId);
      }
    }

    await refreshOrderProductionStatus(orderId);
  }

  /// Recomputes the aggregated production status that customers and admins see.
  Future<void> refreshOrderProductionStatus(String orderId) async {
    if (orderId.isEmpty) return;

    final currentOrder = await _supabase
        .from('orders')
        .select('production_status')
        .eq('id', orderId)
        .maybeSingle();

    final productionOrders = List<Map<String, dynamic>>.from(
      await _supabase
          .from('production_orders')
          .select('status')
          .eq('order_id', orderId),
    );

    final qualityChecks = List<Map<String, dynamic>>.from(
      await _supabase
          .from('quality_checks')
          .select('status')
          .eq('order_id', orderId),
    );

    final productionStatuses = productionOrders
        .map<String>((row) => (row['status'] as String?) ?? 'pending')
        .toList();
    final qualityStatuses = qualityChecks
        .map<String>((row) => (row['status'] as String?) ?? 'pending')
        .toList();

    final aggregated = _deriveProductionStatus(
      productionStatuses,
      qualityStatuses,
    );

    final existingProductionStatus =
        currentOrder?['production_status'] as String?;
    if (existingProductionStatus == 'shipped' && aggregated != 'shipped') {
      return;
    }

    await _supabase
        .from('orders')
        .update({
          'production_status': aggregated,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', orderId);
  }

  Future<void> _ensureQualityCheckRecord({
    required String orderId,
    required String orderItemId,
  }) async {
    final existing = await _supabase
        .from('quality_checks')
        .select('id, status')
        .eq('order_item_id', orderItemId)
        .maybeSingle();

    if (existing == null) {
      await _supabase.from('quality_checks').insert({
        'order_id': orderId,
        'order_item_id': orderItemId,
        'status': 'pending',
      });
    }
  }

  String _deriveProductionStatus(
    List<String> productionStatuses,
    List<String> qualityStatuses,
  ) {
    if (productionStatuses.isEmpty) {
      return 'not_required';
    }

    if (productionStatuses.every((status) => status == 'completed')) {
      return 'ready_to_ship';
    }

    final allQcOrDone = productionStatuses.every(
      (status) => status == 'quality_check' || status == 'completed',
    );

    if (allQcOrDone) {
      final allApproved =
          qualityStatuses.isNotEmpty &&
          qualityStatuses.every(
            (status) => status == 'approved' || status == 'passed',
          );
      return allApproved ? 'ready_to_ship' : 'quality_check';
    }

    final inProgress = productionStatuses.any(
      (status) => status == 'in_progress' || status == 'assigned',
    );

    if (inProgress) {
      return 'in_production';
    }

    return 'pending';
  }

  String? _stringify(dynamic value) {
    if (value == null) return null;
    return value is String ? value : value.toString();
  }
}
