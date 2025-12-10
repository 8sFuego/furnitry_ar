import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Service to sync custom_designs.status with order status changes
/// Ensures custom design status reflects the actual order progress
class CustomDesignStatusSyncService {
  final SupabaseClient _supabase = Supabase.instance.client;

  /// Sync custom design status based on order status
  /// This should be called whenever order status changes for custom design orders
  Future<void> syncCustomDesignStatusFromOrder(String orderId) async {
    try {
      debugPrint('CustomDesignStatusSyncService: Syncing custom design status for order $orderId');

      // Get order with custom_design_id
      final order = await _supabase
          .from('orders')
          .select('id, status, custom_design_id, order_type')
          .eq('id', orderId)
          .maybeSingle();

      if (order == null) {
        debugPrint('CustomDesignStatusSyncService: Order not found');
        return;
      }

      final orderType = order['order_type'] as String?;
      final customDesignId = order['custom_design_id'] as String?;
      final orderStatus = order['status'] as String?;

      // Only sync for custom design orders
      if (orderType != 'custom_design' || customDesignId == null) {
        debugPrint('CustomDesignStatusSyncService: Not a custom design order, skipping');
        return;
      }

      // Map order status to custom design status
      String? newDesignStatus;
      switch (orderStatus) {
        case 'in_production':
          // Order is in production → custom design is in production
          newDesignStatus = 'in_production';
          break;
        case 'completed':
          // Order is completed → custom design is completed
          newDesignStatus = 'completed';
          break;
        case 'cancelled':
          // Order is cancelled → custom design is cancelled
          newDesignStatus = 'cancelled';
          break;
        case 'rejected':
          // Order is rejected → custom design is rejected
          newDesignStatus = 'rejected';
          break;
        default:
          // For other statuses, don't change custom design status
          // It should remain at 'approved' until production starts
          debugPrint('CustomDesignStatusSyncService: No status sync needed for order status: $orderStatus');
          return;
      }

      // Get current custom design status
      final design = await _supabase
          .from('custom_designs')
          .select('id, status')
          .eq('id', customDesignId)
          .maybeSingle();

      if (design == null) {
        debugPrint('CustomDesignStatusSyncService: Custom design not found');
        return;
      }

      final currentDesignStatus = design['status'] as String?;

      // Only update if status is different and transition is valid
      if (currentDesignStatus != newDesignStatus) {
        // Validate transition (don't downgrade from completed)
        if (currentDesignStatus == 'completed' && newDesignStatus != 'completed') {
          debugPrint('CustomDesignStatusSyncService: Cannot downgrade from completed status');
          return;
        }

        // Don't change if already rejected or cancelled (unless order is also cancelled/rejected)
        if ((currentDesignStatus == 'rejected' || currentDesignStatus == 'cancelled') &&
            newDesignStatus != 'rejected' && newDesignStatus != 'cancelled') {
          debugPrint('CustomDesignStatusSyncService: Design already rejected/cancelled, not updating');
          return;
        }

        debugPrint('CustomDesignStatusSyncService: Updating custom design $customDesignId from $currentDesignStatus to $newDesignStatus');

        await _supabase
            .from('custom_designs')
            .update({
              'status': newDesignStatus,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', customDesignId);

        debugPrint('CustomDesignStatusSyncService: Successfully synced custom design status');
      } else {
        debugPrint('CustomDesignStatusSyncService: Custom design status already at $newDesignStatus');
      }
    } catch (e) {
      debugPrint('CustomDesignStatusSyncService: Error syncing custom design status: $e');
      // Don't throw - this is a background sync, shouldn't break main flow
    }
  }

  /// Sync custom design status when order goes into production
  /// Called when production starts
  Future<void> syncWhenProductionStarts(String orderId) async {
    await syncCustomDesignStatusFromOrder(orderId);
  }

  /// Sync custom design status when order is completed
  /// Called when order is marked as completed
  Future<void> syncWhenOrderCompleted(String orderId) async {
    await syncCustomDesignStatusFromOrder(orderId);
  }
}

