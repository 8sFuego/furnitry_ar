import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Real-time service for order status updates
/// 
/// This service provides real-time subscriptions to order status changes
/// so that all users see updates immediately when another user changes order status.
class RealtimeOrderService {
  RealtimeOrderService._internal();
  
  static final RealtimeOrderService _instance = RealtimeOrderService._internal();
  factory RealtimeOrderService() => _instance;
  
  final SupabaseClient _supabase = Supabase.instance.client;
  
  RealtimeChannel? _ordersChannel;
  RealtimeChannel? _workflowChannel;
  RealtimeChannel? _deliveryChannel;
  
  final Map<String, List<Function(Map<String, dynamic>)>> _orderListeners = {};
  final Map<String, List<Function(Map<String, dynamic>)>> _workflowListeners = {};
  final Map<String, List<Function(Map<String, dynamic>)>> _deliveryListeners = {};
  
  bool _isSubscribed = false;
  
  /// Subscribe to real-time updates for orders
  /// 
  /// [onOrderUpdate] - Callback when any order is updated
  /// [onWorkflowUpdate] - Callback when workflow status changes
  /// [onDeliveryUpdate] - Callback when delivery status changes
  Future<void> subscribe({
    Function(Map<String, dynamic>)? onOrderUpdate,
    Function(Map<String, dynamic>)? onWorkflowUpdate,
    Function(Map<String, dynamic>)? onDeliveryUpdate,
  }) async {
    if (_isSubscribed) {
      debugPrint('RealtimeOrderService: Already subscribed, skipping');
      return;
    }
    
    try {
      debugPrint('RealtimeOrderService: Subscribing to real-time updates');
      
      // Subscribe to orders table changes
      _ordersChannel = _supabase
          .channel('orders_changes')
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'orders',
            callback: (payload) {
              debugPrint('RealtimeOrderService: Order updated: ${payload.newRecord}');
              final orderData = payload.newRecord;
              
              // Notify all listeners
              if (onOrderUpdate != null) {
                onOrderUpdate(orderData);
              }
              
              // Notify specific order listeners
              final orderId = orderData['id'] as String?;
              if (orderId != null && _orderListeners.containsKey(orderId)) {
                for (final listener in _orderListeners[orderId]!) {
                  listener(orderData);
                }
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'orders',
            callback: (payload) {
              debugPrint('RealtimeOrderService: New order created: ${payload.newRecord}');
              final orderData = payload.newRecord;
              
              if (onOrderUpdate != null) {
                onOrderUpdate(orderData);
              }
            },
          )
          .subscribe();
      
      // Subscribe to workflow table changes
      _workflowChannel = _supabase
          .channel('workflow_changes')
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'order_item_workflow',
            callback: (payload) {
              debugPrint('RealtimeOrderService: Workflow updated: ${payload.newRecord}');
              final workflowData = payload.newRecord;
              
              if (onWorkflowUpdate != null) {
                onWorkflowUpdate(workflowData);
              }
              
              // Notify specific order listeners
              final orderId = workflowData['order_id'] as String?;
              if (orderId != null && _workflowListeners.containsKey(orderId)) {
                for (final listener in _workflowListeners[orderId]!) {
                  listener(workflowData);
                }
              }
            },
          )
          .subscribe();
      
      // Subscribe to delivery assignments table changes
      _deliveryChannel = _supabase
          .channel('delivery_changes')
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'delivery_assignments',
            callback: (payload) {
              debugPrint('RealtimeOrderService: Delivery updated: ${payload.newRecord}');
              final deliveryData = payload.newRecord;
              
              if (onDeliveryUpdate != null) {
                onDeliveryUpdate(deliveryData);
              }
              
              // Notify specific order listeners
              final orderId = deliveryData['order_id'] as String?;
              if (orderId != null && _deliveryListeners.containsKey(orderId)) {
                for (final listener in _deliveryListeners[orderId]!) {
                  listener(deliveryData);
                }
              }
            },
          )
          .subscribe();
      
      _isSubscribed = true;
      debugPrint('RealtimeOrderService: Successfully subscribed to real-time updates');
    } catch (e) {
      debugPrint('RealtimeOrderService: Error subscribing: $e');
      _isSubscribed = false;
    }
  }
  
  /// Subscribe to updates for a specific order
  /// 
  /// [orderId] - The order ID to listen to
  /// [onUpdate] - Callback when the order is updated
  void listenToOrder(String orderId, Function(Map<String, dynamic>) onUpdate) {
    if (!_orderListeners.containsKey(orderId)) {
      _orderListeners[orderId] = [];
    }
    _orderListeners[orderId]!.add(onUpdate);
  }
  
  /// Subscribe to workflow updates for a specific order
  void listenToWorkflow(String orderId, Function(Map<String, dynamic>) onUpdate) {
    if (!_workflowListeners.containsKey(orderId)) {
      _workflowListeners[orderId] = [];
    }
    _workflowListeners[orderId]!.add(onUpdate);
  }
  
  /// Subscribe to delivery updates for a specific order
  void listenToDelivery(String orderId, Function(Map<String, dynamic>) onUpdate) {
    if (!_deliveryListeners.containsKey(orderId)) {
      _deliveryListeners[orderId] = [];
    }
    _deliveryListeners[orderId]!.add(onUpdate);
  }
  
  /// Remove listener for a specific order
  void removeOrderListener(String orderId, Function(Map<String, dynamic>) onUpdate) {
    _orderListeners[orderId]?.remove(onUpdate);
    if (_orderListeners[orderId]?.isEmpty ?? false) {
      _orderListeners.remove(orderId);
    }
  }
  
  /// Unsubscribe from all real-time updates
  Future<void> unsubscribe() async {
    try {
      debugPrint('RealtimeOrderService: Unsubscribing from real-time updates');
      
      await _ordersChannel?.unsubscribe();
      await _workflowChannel?.unsubscribe();
      await _deliveryChannel?.unsubscribe();
      
      _ordersChannel = null;
      _workflowChannel = null;
      _deliveryChannel = null;
      
      _orderListeners.clear();
      _workflowListeners.clear();
      _deliveryListeners.clear();
      
      _isSubscribed = false;
      debugPrint('RealtimeOrderService: Successfully unsubscribed');
    } catch (e) {
      debugPrint('RealtimeOrderService: Error unsubscribing: $e');
    }
  }
  
  /// Check if currently subscribed
  bool get isSubscribed => _isSubscribed;
}

