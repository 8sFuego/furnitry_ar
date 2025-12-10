import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminShippingService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get all shipping records (now using consolidated delivery_assignments)
  Future<List<Map<String, dynamic>>> getAllShipping({
    String? status,
    String? driverId,
  }) async {
    try {
      // Map old shipping statuses to delivery assignment statuses
      String? mappedStatus = status;
      if (status != null) {
        switch (status) {
          case 'pending':
            mappedStatus = 'assigned';
            break;
          case 'preparing':
            mappedStatus = 'assigned';
            break;
          case 'shipped':
            // For 'shipped', we'll filter client-side for in_transit, out_for_delivery, picked_up
            mappedStatus = null;
            break;
          default:
            // Keep status as is for in_transit, delivered, etc.
            break;
        }
      }

      var query = _supabase
          .from('delivery_assignments')
          .select('id, order_id, driver_id, status, shipping_address, shipping_cost, shipping_method, carrier, tracking_number, delivery_date, delivery_time_slot, delivery_notes, assigned_at, created_at, updated_at');

      if (mappedStatus != null) {
        query = query.eq('status', mappedStatus);
      }

      if (driverId != null) {
        query = query.eq('driver_id', driverId);
      }

      var assignments = await query.order('created_at', ascending: false);
      assignments = List<Map<String, dynamic>>.from(assignments);

      // If status was 'shipped', filter for in_transit, out_for_delivery, picked_up
      if (status == 'shipped') {
        assignments = assignments.where((a) => 
          ['in_transit', 'out_for_delivery', 'picked_up'].contains(a['status'])
        ).toList();
      }

      // Fetch order and customer info for each assignment separately to avoid relationship issues
      final List<Map<String, dynamic>> results = [];
      for (var assignment in assignments) {
        try {
          final orderId = assignment['order_id'] as String?;
          if (orderId != null) {
            final order = await _supabase
                .from('orders')
                .select('order_number, total_amount, customer_id')
                .eq('id', orderId)
                .maybeSingle();

            if (order != null) {
              final customerId = order['customer_id'] as String?;
              Map<String, dynamic>? customer;
              if (customerId != null) {
                customer = await _supabase
                    .from('users')
                    .select('full_name, email, phone_number')
                    .eq('id', customerId)
                    .maybeSingle();
              }

              // Build the result structure matching what the UI expects
              assignment['orders'] = {
                'order_number': order['order_number'],
                'total_amount': order['total_amount'],
                'users': customer,
              };
            }
          }

          // Fetch driver info if driver is assigned
          final driverIdValue = assignment['driver_id'] as String?;
          if (driverIdValue != null) {
            final driver = await _supabase
                .from('users')
                .select('full_name, email, phone_number')
                .eq('id', driverIdValue)
                .maybeSingle();
            
            if (driver != null) {
              assignment['users'] = driver;
            }
          }

          results.add(assignment);
        } catch (e) {
          debugPrint('Error fetching details for assignment ${assignment['id']}: $e');
          // Still add the assignment even if order/customer fetch fails
          results.add(assignment);
        }
      }

      return results;
    } catch (e) {
      throw Exception('Failed to fetch shipping records: $e');
    }
  }

  // Get shipping by ID (now using consolidated delivery_assignments)
  // Note: shippingId is now treated as assignmentId
  Future<Map<String, dynamic>?> getShippingById(String shippingId) async {
    try {
      final assignment = await _supabase
          .from('delivery_assignments')
          .select('''
            *,
            orders!delivery_assignments_order_id_fkey(
              *,
              users!orders_customer_id_fkey(*),
              order_items(*, furniture(*))
            ),
            users!delivery_assignments_driver_id_fkey(*)
          ''')
          .eq('id', shippingId)
          .maybeSingle();

      return assignment;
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

  // Update shipping status (now updates delivery_assignments status)
  Future<void> updateShippingStatus(String assignmentId, String status) async {
    try {
      final updates = {
        'status': status,
        'updated_at': DateTime.now().toIso8601String(),
      };

      if (status == 'in_transit' || status == 'out_for_delivery') {
        if (!updates.containsKey('shipped_at')) {
          updates['shipped_at'] = DateTime.now().toIso8601String();
        }
      } else if (status == 'delivered' || status == 'completed') {
        updates['delivered_at'] = DateTime.now().toIso8601String();
      }

      await _supabase
          .from('delivery_assignments')
          .update(updates)
          .eq('id', assignmentId);

      // Update order status if delivered (handled by trigger, but keeping for safety)
      if (status == 'delivered' || status == 'completed') {
        final assignment = await getShippingById(assignmentId);
        if (assignment != null && assignment['order_id'] != null) {
          await _supabase
              .from('orders')
              .update({
                'status': 'delivered',
                'delivered_at': DateTime.now().toIso8601String(),
                'updated_at': DateTime.now().toIso8601String(),
              })
              .eq('id', assignment['order_id']);
        }
      }
    } catch (e) {
      throw Exception('Failed to update shipping status: $e');
    }
  }

  // Assign driver to delivery
  Future<Map<String, dynamic>> assignDriver({
    required String shippingId, // This may not be used in consolidated table
    required String orderId,
    required String driverId,
    DateTime? deliveryDate,
    String? deliveryTimeSlot,
    String? deliveryNotes,
    String? assignmentId, // Optional: specific assignment ID (for warranty assignments)
  }) async {
    try {
      debugPrint('[AdminShippingService] Assigning driver $driverId to order $orderId');
      
      // Get order information to get shipping address and details
      final order = await _supabase
          .from('orders')
          .select('shipping_address, shipping_cost, order_number')
          .eq('id', orderId)
          .maybeSingle();

      if (order == null) {
        throw Exception('Order not found');
      }

      final shippingAddress = order['shipping_address'] as Map<String, dynamic>? ?? {};
      final shippingCost = (order['shipping_cost'] as num?)?.toDouble() ?? 0.0;

      debugPrint('[AdminShippingService] Order found, checking for existing assignment...');

      Map<String, dynamic> assignment;
      
      // If assignmentId is provided, use it directly (for warranty assignments)
      if (assignmentId != null && assignmentId.isNotEmpty) {
        debugPrint('[AdminShippingService] Using provided assignment ID: $assignmentId');
        // Update the specific assignment
        assignment = await _supabase
            .from('delivery_assignments')
            .update({
              'driver_id': driverId,
              'delivery_date': deliveryDate?.toIso8601String(),
              'delivery_time_slot': deliveryTimeSlot,
              'delivery_notes': deliveryNotes,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', assignmentId)
            .select('id, order_id, driver_id, status, delivery_date, delivery_time_slot, delivery_notes')
            .single();
      } else {
        // Check if assignment already exists by order_id
        // Use explicit field selection to avoid relationship issues
        // For warranty assignments, there may be multiple assignments per order
        // So we'll get the first one that doesn't have a driver assigned, or the most recent one
        final existingAssignments = await _supabase
            .from('delivery_assignments')
            .select('id, order_id, driver_id, status, warranty_claim_id, shipping_method')
            .eq('order_id', orderId)
            .order('created_at', ascending: false);

        final assignmentsList = List<Map<String, dynamic>>.from(existingAssignments);
        
        // If there are multiple assignments, prefer the one without a driver or the warranty pickup
        Map<String, dynamic>? existing;
        if (assignmentsList.isNotEmpty) {
          // First, try to find one without a driver assigned
          try {
            existing = assignmentsList.firstWhere(
              (a) => a['driver_id'] == null,
            );
          } catch (e) {
            // If no assignment without driver, use the first one
            existing = assignmentsList.first;
          }
        }

        if (existing != null) {
          debugPrint('[AdminShippingService] Updating existing assignment ${existing['id']}');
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
              .select('id, order_id, driver_id, status, delivery_date, delivery_time_slot, delivery_notes')
              .single();
        } else {
          debugPrint('[AdminShippingService] Creating new assignment for order $orderId');
          // Create new assignment with all shipping info included
          assignment = await _supabase
              .from('delivery_assignments')
              .insert({
                'order_id': orderId,
                'driver_id': driverId,
                'shipping_address': shippingAddress,
                'shipping_cost': shippingCost,
                'shipping_method': shippingAddress['delivery_method']?.toString() ?? 'standard',
                'delivery_date': deliveryDate?.toIso8601String(),
                'delivery_time_slot': deliveryTimeSlot,
                'delivery_notes': deliveryNotes,
                'status': 'assigned',
              })
              .select('id, order_id, driver_id, status, delivery_date, delivery_time_slot, delivery_notes')
              .single();
        }
      }

      debugPrint('[AdminShippingService] Driver assignment successful: ${assignment['id']}');
      return assignment;
    } catch (e) {
      debugPrint('[AdminShippingService] Error assigning driver: $e');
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

  // Get shipping statistics (now using consolidated delivery_assignments)
  Future<Map<String, dynamic>> getShippingStats() async {
    try {
      final allAssignments = await _supabase.from('delivery_assignments').select('status');
      final assignments = List<Map<String, dynamic>>.from(allAssignments);

      // Map delivery assignment statuses to shipping statuses for backward compatibility
      final pending = assignments.where((a) => a['status'] == 'assigned').length;
      final shipped = assignments.where((a) => 
        ['picked_up', 'in_transit', 'out_for_delivery'].contains(a['status'])
      ).length;
      final delivered = assignments.where((a) => 
        ['delivered', 'completed'].contains(a['status'])
      ).length;

      final stats = {
        'total': assignments.length,
        'pending': pending,
        'shipped': shipped,
        'delivered': delivered,
        // Also include detailed stats
        'assigned': assignments.where((a) => a['status'] == 'assigned').length,
        'picked_up': assignments.where((a) => a['status'] == 'picked_up').length,
        'in_transit': assignments.where((a) => a['status'] == 'in_transit').length,
        'out_for_delivery': assignments.where((a) => a['status'] == 'out_for_delivery').length,
        'completed': assignments.where((a) => a['status'] == 'completed').length,
        'failed': assignments.where((a) => a['status'] == 'failed').length,
      };

      return stats;
    } catch (e) {
      throw Exception('Failed to fetch shipping stats: $e');
    }
  }

  Future<Map<String, dynamic>?> getShippingByOrderId(String orderId) async {
    try {
      // With consolidated table, check if delivery assignment exists
      // Query only direct fields to avoid relationship issues
      // Use explicit field list to prevent Supabase from trying to resolve relationships
      try {
        final assignment = await _supabase
            .from('delivery_assignments')
            .select('id, order_id, driver_id, status, shipping_address, shipping_cost, shipping_method, carrier, tracking_number, delivery_date, delivery_time_slot, delivery_notes, assigned_at, created_at, updated_at')
            .eq('order_id', orderId)
            .maybeSingle();

        // If assignment exists, return it (it has all shipping info)
        if (assignment != null) {
          return assignment;
        }
      } catch (e) {
        // If delivery_assignments table doesn't exist or has issues, continue to get order info
        debugPrint('Could not query delivery_assignments: $e');
      }

      // If no assignment exists, get order info to create assignment later
      final order = await _supabase
          .from('orders')
          .select('id, shipping_address, shipping_cost, order_number')
          .eq('id', orderId)
          .maybeSingle();

      return order;
    } catch (e) {
      throw Exception('Failed to fetch shipping record for order $orderId: $e');
    }
  }

  Future<Map<String, dynamic>?> getDeliveryAssignmentByOrderId(
      String orderId) async {
    try {
      // Query without joins first to avoid relationship issues
      final assignment = await _supabase
          .from('delivery_assignments')
          .select('*')
          .eq('order_id', orderId)
          .maybeSingle();
      
      if (assignment == null) {
        return null;
      }
      
      // If driver is assigned, fetch driver info separately
      if (assignment['driver_id'] != null) {
        try {
          final driver = await _supabase
              .from('users')
              .select('full_name, email, phone_number')
              .eq('id', assignment['driver_id'])
              .maybeSingle();
          
          if (driver != null) {
            assignment['users'] = driver;
          }
        } catch (e) {
          // If driver lookup fails, just continue without driver info
          debugPrint('Warning: Could not fetch driver info: $e');
        }
      }
      
      return assignment;
    } catch (e) {
      throw Exception('Failed to fetch delivery assignment: $e');
    }
  }
}

