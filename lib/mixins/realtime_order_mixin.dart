import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import '../services/realtime_order_service.dart';

/// Mixin to add real-time order updates to StatefulWidget screens
/// 
/// Usage:
/// ```dart
/// class MyOrderScreen extends StatefulWidget {
///   ...
/// }
/// 
/// class _MyOrderScreenState extends State<MyOrderScreen> with RealtimeOrderMixin {
///   @override
///   void initState() {
///     super.initState();
///     initializeRealtime();
///   }
///   
///   @override
///   void onOrderUpdated(Map<String, dynamic> order) {
///     // Handle order update
///     setState(() {
///       // Update your local state
///     });
///   }
/// }
/// ```
mixin RealtimeOrderMixin<T extends StatefulWidget> on State<T> {
  final RealtimeOrderService _realtimeService = RealtimeOrderService();
  bool _isRealtimeInitialized = false;
  
  /// Initialize real-time subscriptions
  /// Call this in initState()
  void initializeRealtime({
    String? specificOrderId,
  }) {
    if (_isRealtimeInitialized) {
      debugPrint('RealtimeOrderMixin: Already initialized');
      return;
    }
    
    _realtimeService.subscribe(
      onOrderUpdate: onOrderUpdated,
      onWorkflowUpdate: onWorkflowUpdated,
      onDeliveryUpdate: onDeliveryUpdated,
    );
    
    if (specificOrderId != null) {
      _realtimeService.listenToOrder(specificOrderId, onSpecificOrderUpdated);
      _realtimeService.listenToWorkflow(specificOrderId, onSpecificWorkflowUpdated);
      _realtimeService.listenToDelivery(specificOrderId, onSpecificDeliveryUpdated);
    }
    
    _isRealtimeInitialized = true;
    debugPrint('RealtimeOrderMixin: Real-time initialized');
  }
  
  /// Cleanup real-time subscriptions
  /// Call this in dispose()
  void disposeRealtime() {
    if (!_isRealtimeInitialized) return;
    
    _realtimeService.unsubscribe();
    _isRealtimeInitialized = false;
    debugPrint('RealtimeOrderMixin: Real-time disposed');
  }
  
  /// Called when any order is updated
  /// Override this to handle order updates
  void onOrderUpdated(Map<String, dynamic> order) {
    debugPrint('RealtimeOrderMixin: Order updated: ${order['id']}');
    // Override in your widget to handle updates
  }
  
  /// Called when workflow status is updated
  /// Override this to handle workflow updates
  void onWorkflowUpdated(Map<String, dynamic> workflow) {
    debugPrint('RealtimeOrderMixin: Workflow updated: ${workflow['id']}');
    // Override in your widget to handle updates
  }
  
  /// Called when delivery status is updated
  /// Override this to handle delivery updates
  void onDeliveryUpdated(Map<String, dynamic> delivery) {
    debugPrint('RealtimeOrderMixin: Delivery updated: ${delivery['id']}');
    // Override in your widget to handle updates
  }
  
  /// Called when a specific order is updated
  /// Override this to handle specific order updates
  void onSpecificOrderUpdated(Map<String, dynamic> order) {
    debugPrint('RealtimeOrderMixin: Specific order updated: ${order['id']}');
    onOrderUpdated(order);
  }
  
  /// Called when workflow for a specific order is updated
  void onSpecificWorkflowUpdated(Map<String, dynamic> workflow) {
    debugPrint('RealtimeOrderMixin: Specific workflow updated: ${workflow['id']}');
    onWorkflowUpdated(workflow);
  }
  
  /// Called when delivery for a specific order is updated
  void onSpecificDeliveryUpdated(Map<String, dynamic> delivery) {
    debugPrint('RealtimeOrderMixin: Specific delivery updated: ${delivery['id']}');
    onDeliveryUpdated(delivery);
  }
}

