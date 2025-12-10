import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DeliveryService {
  DeliveryService();

  final SupabaseClient _supabase = Supabase.instance.client;
  void _log(String message) => debugPrint('[DeliveryService] $message');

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
      // Only show assignments with status 'delivered' for proof submission
      // This ensures drivers can only submit proof for deliveries that are marked as delivered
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
              ),
              order_items(
                id,
                furniture_name,
                quantity,
                furniture_price
              )
            )
          ''')
          .eq('driver_id', driverId)
          .eq('status', 'delivered')  // Only show 'delivered' status
          .order('delivered_at', ascending: false);

      _log('getAssignmentsPendingProof: Found ${records.length} assignments with delivered status');
      return List<Map<String, dynamic>>.from(records);
    } catch (e, stackTrace) {
      _log('getAssignmentsPendingProof failed: $e');
      _log('Stack trace: $stackTrace');
      throw Exception('Failed to load assignments requiring proof: $e');
    }
  }

  /// Get a single assignment by ID (for detail view - includes all statuses)
  /// Uses relationship queries to respect RLS policies
  Future<Map<String, dynamic>?> getAssignmentById(String assignmentId) async {
    final driverId = _supabase.auth.currentUser?.id;
    if (driverId == null) {
      throw Exception('Delivery driver is not authenticated.');
    }

    try {
      // Use relationship query to fetch assignment with order details in one go
      // This respects RLS policies better than separate queries
      // Try with explicit foreign key first, fallback to auto-detection
      Map<String, dynamic>? assignment;
      
      try {
        assignment = await _supabase
            .from('delivery_assignments')
            .select('''
              *,
              orders:orders!delivery_assignments_order_id_fkey(
                id,
                order_number,
                status,
                shipping_address,
                total_amount,
                customer_id,
                users:users!orders_customer_id_fkey(
                  full_name,
                  email,
                  phone_number
                ),
                order_items:order_items(
                  id,
                  furniture_name,
                  quantity,
                  furniture_price
                )
              )
            ''')
            .eq('id', assignmentId)
            .eq('driver_id', driverId)
            .maybeSingle();
      } catch (e) {
        _log('getAssignmentById: Relationship query failed, trying auto-detection: $e');
        // Try without explicit foreign key name
        try {
          assignment = await _supabase
              .from('delivery_assignments')
              .select('''
                *,
                orders(
                  id,
                  order_number,
                  status,
                  shipping_address,
                  total_amount,
                  customer_id,
                  users:users!orders_customer_id_fkey(
                    full_name,
                    email,
                    phone_number
                  ),
                  order_items(
                    id,
                    furniture_name,
                    quantity,
                    furniture_price
                  )
                )
              ''')
              .eq('id', assignmentId)
              .eq('driver_id', driverId)
              .maybeSingle();
        } catch (e2) {
          _log('getAssignmentById: Auto-detection also failed: $e2');
          // Fall back to basic query
          assignment = await _supabase
              .from('delivery_assignments')
              .select('*')
              .eq('id', assignmentId)
              .eq('driver_id', driverId)
              .maybeSingle();
        }
      }

      if (assignment == null) {
        _log('getAssignmentById: Assignment $assignmentId not found or not assigned to driver');
        return null;
      }

      _log('getAssignmentById: Found assignment $assignmentId');
      
      // Check if order data was fetched
      final order = assignment['orders'];
      if (order != null) {
        _log('getAssignmentById: Order data included: ${order['order_number']}');
        _log('getAssignmentById: Customer data: ${order['users'] != null ? "present" : "missing"}');
        _log('getAssignmentById: Order items: ${(order['order_items'] as List?)?.length ?? 0}');
      } else {
        _log('getAssignmentById: WARNING - Order data not included (RLS may be blocking)');
        // Try to fetch order details separately as fallback
        final orderId = assignment['order_id'] as String?;
        if (orderId != null) {
          _log('getAssignmentById: Attempting fallback fetch for order $orderId');
          try {
            final orderData = await _supabase
                .from('orders')
                .select('id, order_number, status, shipping_address, total_amount, customer_id')
                .eq('id', orderId)
                .maybeSingle();
            
            if (orderData != null) {
              _log('getAssignmentById: Fallback order fetch successful');
              
              // Fetch customer
              final customerId = orderData['customer_id'] as String?;
              Map<String, dynamic>? customer;
              if (customerId != null) {
                try {
                  customer = await _supabase
                      .from('users')
                      .select('full_name, email, phone_number')
                      .eq('id', customerId)
                      .maybeSingle();
                } catch (e) {
                  _log('getAssignmentById: Fallback customer fetch failed: $e');
                }
              }
              
              // Fetch order items
              List<Map<String, dynamic>> orderItems = [];
              try {
                final items = await _supabase
                    .from('order_items')
                    .select('id, furniture_name, quantity, furniture_price')
                    .eq('order_id', orderId);
                orderItems = List<Map<String, dynamic>>.from(items);
              } catch (e) {
                _log('getAssignmentById: Fallback order items fetch failed: $e');
              }
              
              assignment['orders'] = {
                'id': orderData['id'],
                'order_number': orderData['order_number'],
                'status': orderData['status'],
                'shipping_address': orderData['shipping_address'],
                'total_amount': orderData['total_amount'],
                'users': customer,
                'order_items': orderItems,
              };
            }
          } catch (e) {
            _log('getAssignmentById: Fallback fetch failed: $e');
          }
        }
      }

      return assignment;
    } catch (e, stackTrace) {
      _log('getAssignmentById failed: $e');
      _log('Stack trace: $stackTrace');
      throw Exception('Failed to load delivery assignment: $e');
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
              ),
              order_items(
                id,
                furniture_name,
                quantity,
                furniture_price
              )
            )
          ''').eq('driver_id', driverId);

      if (status != null && status.isNotEmpty) {
        // If a specific status is selected, filter by it
        // Status values from UI match database values directly
        query = query.eq('status', status);
      }
      // If status is null, show ALL assignments (no filter)
      // This allows viewing all deliveries including delivered/completed

      final records = await query.order('created_at', ascending: false);
      _log('getAssignments: Found ${records.length} assignments for driver $driverId (status filter: ${status ?? "all"})');
      return List<Map<String, dynamic>>.from(records);
    } catch (e, stackTrace) {
      _log('getAssignments failed: $e');
      _log('Stack trace: $stackTrace');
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

    // Validate that the status is a valid delivery status
    final allStatuses = getAllDeliveryStatuses();
    if (!allStatuses.contains(nextStatus)) {
      throw Exception('Invalid delivery status: $nextStatus');
    }

    _log(
      'Updating order $orderId -> $nextStatus by driver $driverId, notes: ${notes ?? '-'}',
    );

    try {
      // First, get the assignment to ensure it exists and belongs to this driver
      final assignment = await _supabase
          .from('delivery_assignments')
          .select('id, status, order_id')
          .eq('order_id', orderId)
          .eq('driver_id', driverId)
          .maybeSingle();

      _log('Assignment lookup: ${assignment ?? 'none'}');

      if (assignment == null) {
        throw Exception('This order is not assigned to you.');
      }

      final assignmentStatus = assignment['status'] as String? ?? 'assigned';
      
      _log('Current assignment status: $assignmentStatus');

      // Allow any status update - removed transition restrictions to allow flexibility

      final now = DateTime.now().toIso8601String();

      // Update delivery_assignments table - all shipping info is now in this table
      // Order status will be updated automatically via database trigger
      
      final assignmentUpdates = <String, dynamic>{
        'status': nextStatus,
        'updated_at': now,
      };

      // Set timestamps based on status
      if (nextStatus == 'picked_up' && assignment['picked_up_at'] == null) {
        assignmentUpdates['picked_up_at'] = now;
      }
      
      if (nextStatus == 'in_transit' || nextStatus == 'out_for_delivery') {
        if (assignment['picked_up_at'] == null) {
          assignmentUpdates['picked_up_at'] = now;
        }
        if (assignment['shipped_at'] == null) {
          assignmentUpdates['shipped_at'] = now;
        }
      }
      
      if (['delivered', 'completed'].contains(nextStatus)) {
        assignmentUpdates['delivered_at'] = now;
        if (assignment['shipped_at'] == null) {
          assignmentUpdates['shipped_at'] = now;
        }
      }

      if (notes != null && notes.isNotEmpty) {
        assignmentUpdates['delivery_notes'] = notes;
      }

      _log('Assignment update payload (${assignment['id']}): $assignmentUpdates');

      await _supabase
          .from('delivery_assignments')
          .update(assignmentUpdates)
          .eq('id', assignment['id']);

      _log('Delivery assignment updated successfully');
      
      // Order status will be updated automatically via database trigger
      _log('Order $orderId status will be updated via database trigger');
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
          .select('id, order_id, proof_of_delivery')
          .eq('id', assignmentId)
          .eq('driver_id', driverId)
          .maybeSingle();

      if (assignment == null) {
        throw Exception('Delivery assignment not found.');
      }

      // Check if proof already exists - prevent duplicate submissions
      if (assignment['proof_of_delivery'] != null) {
        throw Exception('Proof of delivery has already been submitted for this order. Only one proof per order is allowed.');
      }

      final orderId = assignment['order_id'] as String; // Used for logging
      final now = DateTime.now().toIso8601String();

      final proofPayload = {
        'type': photoUrl != null ? 'photo' : 'signature',
        if (photoUrl != null) 'photo_url': photoUrl,
        if (signature != null && signature.isNotEmpty)
          'signature': signature,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
        'submitted_at': now,
      };

      _log('Updating delivery_assignment $assignmentId (order: $orderId) with proof of delivery');
      await _supabase.from('delivery_assignments').update({
        'proof_of_delivery': proofPayload,
        'status': 'delivered',
        'delivered_at': now,
        'updated_at': now,
        if (notes != null && notes.isNotEmpty) 'delivery_notes': notes,
      }).eq('id', assignmentId);
      _log('Delivery assignment updated successfully');

      // Note: Order status will be updated automatically via database trigger
      // when delivery_assignments status changes to 'delivered'
      _log('Order $orderId status will be updated via database trigger');

      _log('Proof of delivery submitted successfully');
    } catch (e, stackTrace) {
      _log('submitProofOfDelivery failed: $e');
      _log('Stack trace: $stackTrace');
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

  /// Get all possible delivery statuses that can be selected
  List<String> getAllDeliveryStatuses() {
    return [
      'assigned',
      'picked_up',
      'in_transit',
      'out_for_delivery',
      'delivered',
      'completed',
      'failed',
      'cancelled',
    ];
  }

  String? recommendedNextStatus(String? currentStatus) {
    final options = allowedNextStatuses(currentStatus);
    if (options.isEmpty) {
      return null;
    }
    return options.first;
  }
}

