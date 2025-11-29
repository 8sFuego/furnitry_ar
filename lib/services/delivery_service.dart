import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DeliveryService {
  DeliveryService();

  final SupabaseClient _supabase = Supabase.instance.client;
  void _log(String message) => debugPrint('[DeliveryService] $message');

  static const List<String> _defaultStatuses = [
    'ready_for_delivery',
    'out_for_delivery',
    'delivered',
  ];

  static const Map<String, List<String>> _allowedTransitions = {
    'ready_for_delivery': ['out_for_delivery'],
    'out_for_delivery': ['delivered'],
    'delivered': ['completed'],
  };

  Future<List<Map<String, dynamic>>> getAssignmentsPendingProof() async {
    final driverId = _supabase.auth.currentUser?.id;
    if (driverId == null) {
      throw Exception('Delivery driver is not authenticated.');
    }

    try {
      final records = await _supabase.from('delivery_assignments').select('''
            *,
            orders:orders!delivery_assignments_order_id_fkey(
              id,
              order_number,
              status,
              shipping_address,
              total_amount,
              users:users!orders_customer_id_fkey(
                full_name,
                email,
                phone_number
              )
            ),
            shipping:shipping!delivery_assignments_shipping_id_fkey(
              id,
              status,
              shipping_address
            )
          ''')
          .eq('driver_id', driverId)
          .isFilter('proof_of_delivery', null)
          .inFilter('orders.status', ['delivered', 'completed'])
          .order('delivery_date', ascending: false);

      return List<Map<String, dynamic>>.from(records);
    } catch (e) {
      throw Exception('Failed to load assignments requiring proof: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getAssignments({String? status}) async {
    final driverId = _supabase.auth.currentUser?.id;
    if (driverId == null) {
      throw Exception('Delivery driver is not authenticated.');
    }

    try {
      var query = _supabase.from('delivery_assignments').select('''
            *,
            orders:orders!delivery_assignments_order_id_fkey(
              id,
              order_number,
              status,
              shipping_address,
              total_amount,
              users:users!orders_customer_id_fkey(
                full_name,
                email,
                phone_number
              )
            ),
            shipping:shipping!delivery_assignments_shipping_id_fkey(
              id,
              status,
              shipping_address
            )
          ''').eq('driver_id', driverId);

      if (status != null && status.isNotEmpty) {
        query = query.eq('orders.status', status);
      } else {
        query = query.inFilter('orders.status', _defaultStatuses);
      }

      final records = await query.order('delivery_date', ascending: true);
      return List<Map<String, dynamic>>.from(records);
    } catch (e) {
      throw Exception('Failed to load delivery assignments: $e');
    }
  }

  Future<void> updateDeliveryStatus({
    required String orderId,
    required String nextStatus,
    String? notes,
  }) async {
    final driverId = _supabase.auth.currentUser?.id;
    if (driverId == null) {
      throw Exception('Delivery driver is not authenticated.');
    }

    const allowedStatuses = ['out_for_delivery', 'delivered', 'completed'];
    if (!allowedStatuses.contains(nextStatus)) {
      throw Exception('Invalid delivery status: $nextStatus');
    }

    _log(
      'Updating order $orderId -> $nextStatus by driver $driverId, notes: ${notes ?? '-'}',
    );

    try {
      final assignment = await _supabase
          .from('delivery_assignments')
          .select('id, shipping_id, status')
          .eq('order_id', orderId)
          .eq('driver_id', driverId)
          .maybeSingle();

      _log('Assignment lookup: ${assignment ?? 'none'}');

      if (assignment == null) {
        throw Exception('This order is not assigned to you.');
      }

      final orderRecord = await _supabase
          .from('orders')
          .select('status')
          .eq('id', orderId)
          .maybeSingle();

      _log('Current order status: ${orderRecord?['status']}');

      final currentStatus = orderRecord?['status'] as String?;
      final possibleTransitions =
          _allowedTransitions[currentStatus] ?? const <String>[];

      if (!possibleTransitions.contains(nextStatus)) {
        throw Exception(
          'Cannot move order from $currentStatus to $nextStatus.',
        );
      }

      final now = DateTime.now().toIso8601String();

      final orderUpdates = <String, dynamic>{
        'status': nextStatus == 'completed' ? 'completed' : nextStatus,
        'updated_at': now,
      };

      if (nextStatus == 'out_for_delivery') {
        orderUpdates['production_status'] = 'shipped';
      } else if (nextStatus == 'delivered') {
        orderUpdates['production_status'] = 'shipped';
        orderUpdates['delivered_at'] = now;
      } else if (nextStatus == 'completed') {
        orderUpdates['production_status'] = 'completed';
        orderUpdates['delivered_at'] =
            orderUpdates['delivered_at'] ?? now;
        orderUpdates['completed_at'] = now;
      }

      _log('Order update payload: $orderUpdates');

      await _supabase.from('orders').update(orderUpdates).eq('id', orderId);

      final shippingId = assignment['shipping_id'] as String?;
      if (shippingId != null) {
        final shippingUpdates = <String, dynamic>{
          'updated_at': now,
          'status': nextStatus == 'out_for_delivery'
              ? 'out_for_delivery'
              : 'delivered',
        };

        if (nextStatus != 'out_for_delivery') {
          shippingUpdates['actual_delivery_date'] = now;
        }

        _log('Shipping update payload ($shippingId): $shippingUpdates');

        await _supabase
            .from('shipping')
            .update(shippingUpdates)
            .eq('id', shippingId);
      }

      final assignmentUpdates = <String, dynamic>{
        'status': nextStatus == 'completed' ? 'delivered' : nextStatus,
        'updated_at': now,
      };

      if (nextStatus == 'out_for_delivery') {
        assignmentUpdates['picked_up_at'] = now;
      } else if (nextStatus == 'delivered' || nextStatus == 'completed') {
        assignmentUpdates['delivered_at'] = now;
      }

      if (notes != null && notes.isNotEmpty) {
        assignmentUpdates['delivery_notes'] = notes;
      }

      _log('Assignment update payload (${assignment['id']}): $assignmentUpdates');

      await _supabase
          .from('delivery_assignments')
          .update(assignmentUpdates)
          .eq('id', assignment['id']);
    } catch (error, stackTrace) {
      _log('updateDeliveryStatus failed: $error\n$stackTrace');
      rethrow;
    }
  }

  Future<void> submitProofOfDelivery({
    required String assignmentId,
    String? photoUrl,
    String? signature,
    String? notes,
  }) async {
    final driverId = _supabase.auth.currentUser?.id;
    if (driverId == null) {
      throw Exception('Delivery driver is not authenticated.');
    }

    if (photoUrl == null && (signature == null || signature.isEmpty)) {
      throw Exception('Provide a delivery photo or customer signature.');
    }

    try {
      final assignment = await _supabase
          .from('delivery_assignments')
          .select('id, order_id, shipping_id')
          .eq('id', assignmentId)
          .eq('driver_id', driverId)
          .maybeSingle();

      if (assignment == null) {
        throw Exception('Delivery assignment not found.');
      }

      final orderId = assignment['order_id'] as String;
      final shippingId = assignment['shipping_id'] as String?;
      final now = DateTime.now().toIso8601String();

      final proofPayload = {
        'type': photoUrl != null ? 'photo' : 'signature',
        if (photoUrl != null) 'photo_url': photoUrl,
        if (signature != null && signature.isNotEmpty)
          'signature': signature,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
        'submitted_at': now,
      };

      await _supabase.from('delivery_assignments').update({
        'proof_of_delivery': proofPayload,
        'status': 'delivered',
        'delivered_at': now,
        'updated_at': now,
        if (notes != null && notes.isNotEmpty) 'delivery_notes': notes,
      }).eq('id', assignmentId);

      await _supabase.from('orders').update({
        'status': 'completed',
        'production_status': 'completed',
        'delivered_at': now,
        'updated_at': now,
      }).eq('id', orderId);

      if (shippingId != null) {
        await _supabase.from('shipping').update({
          'status': 'delivered',
          'actual_delivery_date': now,
          'updated_at': now,
        }).eq('id', shippingId);
      }
    } catch (e) {
      throw Exception('Failed to submit proof of delivery: $e');
    }
  }

  List<String> allowedNextStatuses(String? currentStatus) {
    final options = _allowedTransitions[currentStatus];
    if (options == null) {
      return const [];
    }
    return List<String>.from(options);
  }

  String? recommendedNextStatus(String? currentStatus) {
    final options = allowedNextStatuses(currentStatus);
    if (options.isEmpty) {
      return null;
    }
    return options.first;
  }
}

