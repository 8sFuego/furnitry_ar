import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Handles warranty workflow orchestration for warranty claims.
/// Manages the flow from claim approval through pickup, repair, and return delivery.
class WarrantyWorkflowService {
  WarrantyWorkflowService._internal();

  static final WarrantyWorkflowService _instance =
      WarrantyWorkflowService._internal();

  factory WarrantyWorkflowService() => _instance;

  final SupabaseClient _supabase = Supabase.instance.client;
  void _log(String message) => debugPrint('[WarrantyWorkflowService] $message');

  /// Handles warranty claim approval by creating a pickup delivery assignment.
  /// 
  /// This is called when an admin approves a warranty claim for repair or replacement.
  /// Creates a delivery assignment with shipping_method = 'warranty_pickup'.
  Future<void> handleClaimApproval({
    required String claimId,
    required String orderId,
    required String orderItemId,
  }) async {
    try {
      _log('handleClaimApproval: Processing claim $claimId for order $orderId');

      // Check if pickup assignment already exists for this claim
      final existingAssignment = await _supabase
          .from('delivery_assignments')
          .select('id, status')
          .eq('warranty_claim_id', claimId)
          .eq('shipping_method', 'warranty_pickup')
          .maybeSingle();

      if (existingAssignment != null) {
        _log('handleClaimApproval: Pickup assignment already exists for claim $claimId');
        return;
      }

      // Get order information for shipping address
      final order = await _supabase
          .from('orders')
          .select('id, shipping_address, customer_id')
          .eq('id', orderId)
          .maybeSingle();

      if (order == null) {
        throw Exception('Order not found: $orderId');
      }

      final shippingAddress = order['shipping_address'] as Map<String, dynamic>?;
      if (shippingAddress == null) {
        throw Exception('Order shipping address not found for order $orderId');
      }

      // Create pickup delivery assignment
      try {
        await _supabase.from('delivery_assignments').insert({
          'order_id': orderId,
          'warranty_claim_id': claimId,
          'status': 'assigned',
          'shipping_method': 'warranty_pickup',
          'shipping_address': shippingAddress,
          'assigned_at': DateTime.now().toIso8601String(),
        });

        _log('handleClaimApproval: Created pickup assignment for claim $claimId');
      } catch (e) {
        final errorMsg = e.toString().toLowerCase();
        // Catch unique constraint violations (duplicate assignment)
        if (errorMsg.contains('duplicate') || errorMsg.contains('unique')) {
          _log('handleClaimApproval: Assignment already exists (caught by database constraint)');
          return;
        }
        rethrow;
      }
    } catch (e, stackTrace) {
      _log('handleClaimApproval failed: $e');
      _log('Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Handles warranty pickup completion by creating production workflow.
  /// 
  /// This is called when a driver marks a warranty pickup as complete.
  /// Creates a production workflow entry for the repair/replacement.
  Future<void> handleWarrantyPickup({
    required String assignmentId,
    String? claimId,
  }) async {
    try {
      _log('handleWarrantyPickup: Processing assignment $assignmentId');

      // Get assignment details
      final assignment = await _supabase
          .from('delivery_assignments')
          .select('order_id, warranty_claim_id, order_item_id')
          .eq('id', assignmentId)
          .maybeSingle();

      if (assignment == null) {
        throw Exception('Assignment not found: $assignmentId');
      }

      final orderId = assignment['order_id'] as String;
      final warrantyClaimId = claimId ?? assignment['warranty_claim_id'] as String?;
      final orderItemId = assignment['order_item_id'] as String?;

      if (warrantyClaimId == null) {
        _log('handleWarrantyPickup: Not a warranty assignment, skipping');
        return;
      }

      if (orderItemId == null) {
        throw Exception('Order item ID not found in assignment');
      }

      // Update warranty claim status to in_progress
      await _supabase
          .from('warranty_claims')
          .update({
            'status': 'in_progress',
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', warrantyClaimId);

      // Create or update order_item_workflow for repair/replacement
      // Check if workflow already exists
      final existingWorkflow = await _supabase
          .from('order_item_workflow')
          .select('id, status')
          .eq('order_id', orderId)
          .eq('order_item_id', orderItemId)
          .maybeSingle();

      if (existingWorkflow != null) {
        // Update existing workflow to approved status
        await _supabase
            .from('order_item_workflow')
            .update({
              'status': 'approved',
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', existingWorkflow['id']);
        _log('handleWarrantyPickup: Updated existing workflow for order item $orderItemId');
      } else {
        // Create new workflow entry
        await _supabase.from('order_item_workflow').insert({
          'order_id': orderId,
          'order_item_id': orderItemId,
          'status': 'approved',
          'warranty_claim_id': warrantyClaimId,
        });
        _log('handleWarrantyPickup: Created new workflow for order item $orderItemId');
      }

      _log('handleWarrantyPickup: Completed for assignment $assignmentId');
    } catch (e, stackTrace) {
      _log('handleWarrantyPickup failed: $e');
      _log('Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Handles warranty return delivery completion.
  /// 
  /// This is called when a driver marks a warranty return delivery as complete.
  /// Sets the warranty claim status to 'awaiting_customer_confirmation'.
  Future<void> handleReturnDelivery({
    required String assignmentId,
    String? claimId,
  }) async {
    try {
      _log('handleReturnDelivery: Processing assignment $assignmentId');

      // Get assignment details
      final assignment = await _supabase
          .from('delivery_assignments')
          .select('warranty_claim_id')
          .eq('id', assignmentId)
          .maybeSingle();

      if (assignment == null) {
        throw Exception('Assignment not found: $assignmentId');
      }

      final warrantyClaimId = claimId ?? assignment['warranty_claim_id'] as String?;

      if (warrantyClaimId == null) {
        _log('handleReturnDelivery: Not a warranty assignment, skipping');
        return;
      }

      // Update warranty claim status to awaiting customer confirmation
      await _supabase
          .from('warranty_claims')
          .update({
            'status': 'awaiting_customer_confirmation',
            'return_delivery_assignment_id': assignmentId,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', warrantyClaimId);

      _log('handleReturnDelivery: Updated claim $warrantyClaimId to awaiting_customer_confirmation');
    } catch (e, stackTrace) {
      _log('handleReturnDelivery failed: $e');
      _log('Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Handles customer confirmation of warranty return delivery.
  /// 
  /// This is called when a customer confirms they received the repaired/replaced item.
  /// Sets the warranty claim status to 'resolved'.
  Future<void> confirmWarrantyReturn({
    required String claimId,
  }) async {
    try {
      _log('confirmWarrantyReturn: Processing claim $claimId');

      // Update warranty claim status to resolved
      await _supabase
          .from('warranty_claims')
          .update({
            'status': 'resolved',
            'customer_confirmed_at': DateTime.now().toIso8601String(),
            'resolved_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', claimId);

      _log('confirmWarrantyReturn: Claim $claimId marked as resolved');
    } catch (e, stackTrace) {
      _log('confirmWarrantyReturn failed: $e');
      _log('Stack trace: $stackTrace');
      rethrow;
    }
  }
}
