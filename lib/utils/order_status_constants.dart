/// Centralized constants and utilities for order status management
/// 
/// This class provides:
/// - Status constants for orders, workflows, and deliveries
/// - Status transition validation
/// - Helper methods for status conversions
class OrderStatus {
  // Order statuses (orders.status)
  static const String pendingAdminApproval = 'pending_admin_approval';
  static const String waitingForProduction = 'waiting_for_production';
  static const String inProduction = 'in_production';
  static const String waitingForQc = 'waiting_for_qc';
  static const String readyForDelivery = 'ready_for_delivery';
  static const String outForDelivery = 'out_for_delivery';
  static const String delivered = 'delivered';
  static const String completed = 'completed';
  static const String rejected = 'rejected';
  static const String cancelled = 'cancelled';
  
  // Production statuses (orders.production_status)
  static const String notRequired = 'not_required';
  static const String pending = 'pending';
  static const String inProgress = 'in_progress';
  static const String qualityCheck = 'quality_check';
  static const String readyForDeliveryProd = 'ready_for_delivery';
  static const String shipped = 'shipped';
  
  // Workflow statuses (order_item_workflow.status)
  static const String pendingApproval = 'pending_approval';
  static const String approved = 'approved';
  static const String inProductionWorkflow = 'in_production';
  static const String qualityCheckWorkflow = 'quality_check';
  static const String qcApproved = 'qc_approved';
  static const String qcFailed = 'qc_failed';
  static const String readyToShip = 'ready_to_ship';
  static const String onHold = 'on_hold';
  static const String cancelledWorkflow = 'cancelled';
  
  // Delivery statuses (delivery_assignments.status)
  static const String assigned = 'assigned';
  static const String pickedUp = 'picked_up';
  static const String inTransit = 'in_transit';
  static const String outForDeliveryDel = 'out_for_delivery';
  static const String deliveredDel = 'delivered';
  static const String completedDel = 'completed';
  static const String failed = 'failed';
  static const String cancelledDel = 'cancelled';
  
  // Valid order status transitions
  static final Map<String, List<String>> _orderStatusTransitions = {
    pendingAdminApproval: [waitingForProduction, waitingForQc, rejected, cancelled],
    waitingForProduction: [inProduction, cancelled],
    inProduction: [waitingForQc, cancelled],
    waitingForQc: [readyForDelivery, cancelled],
    readyForDelivery: [outForDelivery, cancelled],
    outForDelivery: [delivered, cancelled],
    delivered: [completed],
    completed: [], // Final state
    rejected: [], // Final state
    cancelled: [], // Final state
  };
  
  // Valid workflow status transitions
  static final Map<String, List<String>> _workflowStatusTransitions = {
    pendingApproval: [approved, qualityCheck, cancelledWorkflow],
    approved: [inProductionWorkflow, qualityCheck, cancelledWorkflow],
    inProductionWorkflow: [qualityCheck, onHold, cancelledWorkflow],
    qualityCheck: [qcApproved, qcFailed, cancelledWorkflow],
    qcFailed: [inProductionWorkflow, cancelledWorkflow], // Rework
    qcApproved: [readyToShip, cancelledWorkflow],
    readyToShip: [], // Final state
    onHold: [inProductionWorkflow, approved, cancelledWorkflow],
    cancelledWorkflow: [], // Final state
  };
  
  // Valid delivery status transitions
  static final Map<String, List<String>> _deliveryStatusTransitions = {
    assigned: [pickedUp, cancelledDel],
    pickedUp: [inTransit, outForDeliveryDel, cancelledDel],
    inTransit: [outForDeliveryDel, deliveredDel, failed, cancelledDel],
    outForDeliveryDel: [deliveredDel, failed, cancelledDel],
    deliveredDel: [completedDel],
    completedDel: [], // Final state
    failed: [assigned, cancelledDel], // Retry
    cancelledDel: [], // Final state
  };
  
  /// Validate order status transition
  static bool isValidOrderStatusTransition(String from, String to) {
    if (from.isEmpty) return true; // Allow initial status
    return _orderStatusTransitions[from]?.contains(to) ?? false;
  }
  
  /// Get valid next order statuses
  static List<String> getValidNextOrderStatuses(String currentStatus) {
    if (currentStatus.isEmpty) {
      return _orderStatusTransitions.keys.toList();
    }
    return _orderStatusTransitions[currentStatus] ?? [];
  }
  
  /// Validate workflow status transition
  static bool isValidWorkflowStatusTransition(String from, String to) {
    if (from.isEmpty) return true; // Allow initial status
    return _workflowStatusTransitions[from]?.contains(to) ?? false;
  }
  
  /// Get valid next workflow statuses
  static List<String> getValidNextWorkflowStatuses(String currentStatus) {
    if (currentStatus.isEmpty) {
      return _workflowStatusTransitions.keys.toList();
    }
    return _workflowStatusTransitions[currentStatus] ?? [];
  }
  
  /// Validate delivery status transition
  static bool isValidDeliveryStatusTransition(String from, String to) {
    if (from.isEmpty) return true; // Allow initial status
    return _deliveryStatusTransitions[from]?.contains(to) ?? false;
  }
  
  /// Get valid next delivery statuses
  static List<String> getValidNextDeliveryStatuses(String currentStatus) {
    if (currentStatus.isEmpty) {
      return _deliveryStatusTransitions.keys.toList();
    }
    return _deliveryStatusTransitions[currentStatus] ?? [];
  }
  
  /// Convert delivery status to corresponding order status
  /// Returns null if no mapping exists
  static String? deliveryToOrderStatus(String deliveryStatus) {
    switch (deliveryStatus) {
      case outForDeliveryDel:
        return outForDelivery;
      case deliveredDel:
      case completedDel:
        return delivered;
      case failed:
      case cancelledDel:
        return cancelled;
      default:
        return null; // No mapping for other delivery statuses
    }
  }
}
