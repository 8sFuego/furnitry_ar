import 'package:supabase_flutter/supabase_flutter.dart';

class AdminShippingService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get all shipping records
  Future<List<Map<String, dynamic>>> getAllShipping({
    String? status,
    String? driverId,
  }) async {
    try {
      var query = _supabase
          .from('shipping')
          .select('''
            *,
            orders!shipping_order_id_fkey(
              order_number,
              total_amount,
              users!orders_customer_id_fkey(full_name, email, phone_number)
            ),
            delivery_assignments(
              *,
              users!delivery_assignments_driver_id_fkey(full_name, email, phone_number)
            )
          ''');

      if (status != null) {
        query = query.eq('status', status);
      }

      final shipping = await query.order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(shipping);
    } catch (e) {
      throw Exception('Failed to fetch shipping records: $e');
    }
  }

  // Get shipping by ID
  Future<Map<String, dynamic>?> getShippingById(String shippingId) async {
    try {
      final shipping = await _supabase
          .from('shipping')
          .select('''
            *,
            orders!shipping_order_id_fkey(
              *,
              users!orders_customer_id_fkey(*),
              order_items(*, furniture(*))
            ),
            delivery_assignments(
              *,
              users!delivery_assignments_driver_id_fkey(*)
            )
          ''')
          .eq('id', shippingId)
          .maybeSingle();

      return shipping;
    } catch (e) {
      throw Exception('Failed to fetch shipping record: $e');
    }
  }

  // Create shipping record
  Future<Map<String, dynamic>> createShipping(Map<String, dynamic> data) async {
    try {
      final shipping = await _supabase
          .from('shipping')
          .insert(data)
          .select()
          .single();

      return shipping;
    } catch (e) {
      throw Exception('Failed to create shipping record: $e');
    }
  }

  // Update shipping status
  Future<void> updateShippingStatus(String shippingId, String status) async {
    try {
      final updates = {
        'status': status,
        'updated_at': DateTime.now().toIso8601String(),
      };

      if (status == 'shipped') {
        updates['shipped_at'] = DateTime.now().toIso8601String();
      } else if (status == 'delivered') {
        updates['actual_delivery_date'] = DateTime.now().toIso8601String();
      }

      await _supabase
          .from('shipping')
          .update(updates)
          .eq('id', shippingId);

      // Update order status if delivered
      if (status == 'delivered') {
        final shipping = await getShippingById(shippingId);
        if (shipping != null && shipping['order_id'] != null) {
          await _supabase
              .from('orders')
              .update({
                'status': 'delivered',
                'delivered_at': DateTime.now().toIso8601String(),
                'updated_at': DateTime.now().toIso8601String(),
              })
              .eq('id', shipping['order_id']);
        }
      }
    } catch (e) {
      throw Exception('Failed to update shipping status: $e');
    }
  }

  // Assign driver to delivery
  Future<Map<String, dynamic>> assignDriver({
    required String shippingId,
    required String orderId,
    required String driverId,
    DateTime? deliveryDate,
    String? deliveryTimeSlot,
    String? deliveryNotes,
  }) async {
    try {
      // Check if assignment already exists
      final existing = await _supabase
          .from('delivery_assignments')
          .select()
          .eq('shipping_id', shippingId)
          .maybeSingle();

      Map<String, dynamic> assignment;
      if (existing != null) {
        // Update existing assignment
        assignment = await _supabase
            .from('delivery_assignments')
            .update({
              'driver_id': driverId,
              'delivery_date': deliveryDate?.toIso8601String(),
              'delivery_time_slot': deliveryTimeSlot,
              'delivery_notes': deliveryNotes,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', existing['id'])
            .select()
            .single();
      } else {
        // Create new assignment
        assignment = await _supabase
            .from('delivery_assignments')
            .insert({
              'shipping_id': shippingId,
              'order_id': orderId,
              'driver_id': driverId,
              'delivery_date': deliveryDate?.toIso8601String(),
              'delivery_time_slot': deliveryTimeSlot,
              'delivery_notes': deliveryNotes,
              'status': 'assigned',
            })
            .select()
            .single();
      }

      return assignment;
    } catch (e) {
      throw Exception('Failed to assign driver: $e');
    }
  }

  // Get available drivers
  Future<List<Map<String, dynamic>>> getAvailableDrivers() async {
    try {
      final drivers = await _supabase
          .from('users')
          .select()
          .eq('role', 'delivery_driver')
          .eq('is_active', true)
          .order('full_name');

      return List<Map<String, dynamic>>.from(drivers);
    } catch (e) {
      throw Exception('Failed to fetch drivers: $e');
    }
  }

  // Get shipping statistics
  Future<Map<String, dynamic>> getShippingStats() async {
    try {
      final allShipping = await _supabase.from('shipping').select('status');
      final shipping = List<Map<String, dynamic>>.from(allShipping);

      final stats = {
        'total': shipping.length,
        'pending': shipping.where((s) => s['status'] == 'pending').length,
        'preparing': shipping.where((s) => s['status'] == 'preparing').length,
        'shipped': shipping.where((s) => s['status'] == 'shipped').length,
        'in_transit': shipping.where((s) => s['status'] == 'in_transit').length,
        'out_for_delivery': shipping.where((s) => s['status'] == 'out_for_delivery').length,
        'delivered': shipping.where((s) => s['status'] == 'delivered').length,
        'failed': shipping.where((s) => s['status'] == 'failed').length,
      };

      return stats;
    } catch (e) {
      throw Exception('Failed to fetch shipping stats: $e');
    }
  }

  Future<Map<String, dynamic>?> getShippingByOrderId(String orderId) async {
    try {
      final shipping = await _supabase
          .from('shipping')
          .select('''
            *,
            delivery_assignments (*)
          ''')
          .eq('order_id', orderId)
          .maybeSingle();

      return shipping;
    } catch (e) {
      throw Exception('Failed to fetch shipping record: $e');
    }
  }

  Future<Map<String, dynamic>?> getDeliveryAssignmentByOrderId(
      String orderId) async {
    try {
      final assignment = await _supabase
          .from('delivery_assignments')
          .select('''
            *,
            users!delivery_assignments_driver_id_fkey(full_name, email, phone_number)
          ''')
          .eq('order_id', orderId)
          .maybeSingle();
      return assignment;
    } catch (e) {
      throw Exception('Failed to fetch delivery assignment: $e');
    }
  }
}

