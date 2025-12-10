import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../services/admin_order_service.dart';
import '../../services/admin_shipping_service.dart';

class OrdersManagementScreen extends StatefulWidget {
  final String? initialStatusFilter;
  
  const OrdersManagementScreen({super.key, this.initialStatusFilter});

  @override
  State<OrdersManagementScreen> createState() => _OrdersManagementScreenState();
}

class _OrdersManagementScreenState extends State<OrdersManagementScreen> {
  final _adminOrderService = AdminOrderService();
  final _shippingService = AdminShippingService();
  List<Map<String, dynamic>> _orders = [];
  Map<String, dynamic>? _stats;
  bool _isLoading = true;
  String? _selectedStatus;
  String? _selectedPaymentStatus;
  final _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    // Set initial status filter if provided
    if (widget.initialStatusFilter != null) {
      _selectedStatus = widget.initialStatusFilter;
    }
    _loadData();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 500), () {
      _loadData();
    });
    setState(() {}); // Update UI to show/hide clear button
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final orders = await _adminOrderService.getAllOrders(
        status: _selectedStatus,
        paymentStatus: _selectedPaymentStatus,
        searchQuery: _searchController.text.trim().isEmpty ? null : _searchController.text.trim(),
      );
      final stats = await _adminOrderService.getOrderStats();
      setState(() {
        _orders = orders;
        _stats = stats;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Orders Management'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Container(
        color: const Color(0xFFF8FAFC),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                children: [
                  const Text(
                    'Orders Management',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  DropdownButton<String>(
                    value: _selectedStatus,
                    hint: const Text('All Status'),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('All Status')),
                      DropdownMenuItem(value: 'pending_admin_approval', child: Text('Pending Admin Approval')),
                      DropdownMenuItem(value: 'pending', child: Text('Pending')),
                      DropdownMenuItem(value: 'confirmed', child: Text('Confirmed')),
                      DropdownMenuItem(value: 'processing', child: Text('Processing')),
                      DropdownMenuItem(value: 'waiting_for_production', child: Text('Waiting for Production')),
                      DropdownMenuItem(value: 'waiting_for_qc', child: Text('Waiting for QC')),
                      DropdownMenuItem(value: 'ready_for_delivery', child: Text('Ready for Delivery')),
                      DropdownMenuItem(value: 'out_for_delivery', child: Text('Out for Delivery')),
                      DropdownMenuItem(value: 'completed', child: Text('Completed')),
                      DropdownMenuItem(value: 'shipped', child: Text('Shipped')),
                      DropdownMenuItem(value: 'delivered', child: Text('Delivered')),
                      DropdownMenuItem(value: 'rejected', child: Text('Rejected')),
                    ],
                    onChanged: (value) {
                      setState(() => _selectedStatus = value);
                      _loadData();
                    },
                  ),
                  const SizedBox(width: 16),
                  DropdownButton<String>(
                    value: _selectedPaymentStatus,
                    hint: const Text('Payment Status'),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('All')),
                      DropdownMenuItem(value: 'pending', child: Text('Pending')),
                      DropdownMenuItem(value: 'paid', child: Text('Paid')),
                    ],
                    onChanged: (value) {
                      setState(() => _selectedPaymentStatus = value);
                      _loadData();
                    },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'Search by order number, customer name, email...',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear),
                                    onPressed: () {
                                      _searchController.clear();
                                      _loadData();
                                    },
                                  )
                                : null,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            filled: true,
                            fillColor: Colors.white,
                          ),
                          onSubmitted: (_) => _loadData(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: _loadData,
                        icon: const Icon(Icons.search, size: 20),
                        label: const Text('Search'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.brown.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_stats != null)
              Container(
                padding: const EdgeInsets.all(24),
                child: Row(
                  children: [
                    _buildStatCard('Total Orders', '${_stats!['total']}', Colors.blue),
                    const SizedBox(width: 16),
                    _buildStatCard('Pending', '${_stats!['pending']}', Colors.orange),
                    const SizedBox(width: 16),
                    _buildStatCard('Revenue', '₱${_stats!['total_revenue']?.toStringAsFixed(2) ?? '0'}', Colors.green),
                    const SizedBox(width: 16),
                    _buildStatCard('Delivered', '${_stats!['delivered']}', Colors.teal),
                  ],
                ),
              ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _orders.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.shopping_cart_outlined, size: 64, color: Colors.grey.shade400),
                              const SizedBox(height: 16),
                              Text('No orders found', style: TextStyle(color: Colors.grey.shade600)),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(24),
                          itemCount: _orders.length,
                          itemBuilder: (context, index) {
                            final order = _orders[index];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: InkWell(
                                onTap: () {
                                  _showOrderDetails(order);
                                },
                                child: ListTile(
                                  title: Text('Order #${order['order_number']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                                  subtitle: Text('Customer: ${order['users']?['full_name'] ?? 'Unknown'}\nTotal: ₱${order['total_amount']}'),
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(_getStatusLabel(order['status'])),
                                      Text(_getPaymentStatusLabel(order['payment_status']), style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 4),
            Text(title, style: TextStyle(fontSize: 14, color: Colors.grey.shade600)),
          ],
        ),
      ),
    );
  }

  String _getStatusLabel(String? status) {
    switch (status) {
      case 'pending_admin_approval':
        return 'Pending Admin Approval';
      case 'pending':
        return 'Pending';
      case 'confirmed':
        return 'Confirmed';
      case 'processing':
        return 'Processing';
      case 'waiting_for_production':
        return 'Waiting for Production';
      case 'waiting_for_qc':
        return 'Waiting for QC';
      case 'ready_for_delivery':
        return 'Ready for Delivery';
      case 'out_for_delivery':
        return 'Out for Delivery';
      case 'completed':
        return 'Completed';
      case 'shipped':
        return 'Shipped';
      case 'delivered':
        return 'Delivered';
      case 'rejected':
        return 'Rejected';
      // Warranty statuses
      case 'warranty_pickup_scheduled':
        return 'Warranty Pickup Scheduled';
      case 'warranty_in_repair':
        return 'Warranty In Repair';
      case 'warranty_ready_for_return':
        return 'Warranty Ready for Return';
      case 'warranty_return_delivered':
        return 'Warranty Return Delivered';
      default:
        return 'Unknown';
    }
  }

  String _getPaymentStatusLabel(String? status) {
    switch (status) {
      case 'pending':
        return 'Payment Pending';
      case 'paid':
        return 'Paid';
      default:
        return 'Unknown';
    }
  }

  Future<void> _updateOrderStatus(String orderId, String status) async {
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (context) => AlertDialog(
        title: Text(_getStatusUpdateTitle(status)),
        content: Text(_getStatusUpdateMessage(status)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _getStatusColor(status),
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _adminOrderService.updateOrderStatus(orderId, status);
      _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Order status updated to ${_getStatusLabel(status)}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  String _getStatusUpdateTitle(String status) {
    switch (status.toLowerCase()) {
      case 'confirmed':
        return 'Confirm Order';
      case 'processing':
        return 'Start Processing';
      case 'shipped':
        return 'Mark as Shipped';
      case 'delivered':
        return 'Mark as Delivered';
      case 'cancelled':
        return 'Cancel Order';
      default:
        return 'Update Order Status';
    }
  }

  String _getStatusUpdateMessage(String status) {
    switch (status.toLowerCase()) {
      case 'confirmed':
        return 'Are you sure you want to confirm this order? This will notify the customer and move the order to processing.';
      case 'processing':
        return 'Are you sure you want to start processing this order? This will assign it to the production team.';
      case 'shipped':
        return 'Are you sure you want to mark this order as shipped? This will notify the customer.';
      case 'delivered':
        return 'Are you sure you want to mark this order as delivered? This action will complete the order.';
      case 'cancelled':
        return 'Are you sure you want to cancel this order? This action cannot be easily undone.';
      default:
        return 'Are you sure you want to update the order status to ${_getStatusLabel(status)}?';
    }
  }

  Color _getStatusColor(String? status) {
    if (status == null || status.isEmpty) return Colors.orange;
    
    switch (status.toLowerCase()) {
      case 'pending_admin_approval':
        return Colors.deepOrange;
      case 'pending':
        return Colors.orange;
      case 'confirmed':
        return Colors.blue;
      case 'processing':
        return Colors.blue;
      case 'waiting_for_production':
        return Colors.purple;
      case 'waiting_for_qc':
        return Colors.teal;
      case 'ready_for_delivery':
        return Colors.green;
      case 'out_for_delivery':
        return Colors.orange;
      case 'completed':
        return Colors.teal;
      case 'shipped':
        return Colors.purple;
      case 'delivered':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      case 'rejected':
        return Colors.redAccent;
      default:
        return Colors.grey;
    }
  }

  Future<void> _approveOrder(String orderId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (context) => AlertDialog(
        title: const Text('Approve Order'),
        content: const Text(
          'Approve this order? This will move it to the next workflow step based on production requirements.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            child: const Text('Approve'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _adminOrderService.approveOrder(orderId);
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Order approved successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error approving order: $e')),
        );
      }
    }
  }

  Future<void> _rejectOrder(String orderId) async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (context) => AlertDialog(
        title: const Text('Reject Order'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Are you sure you want to reject this order?'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Reason (optional)',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Reject'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _adminOrderService.rejectOrder(
        orderId,
        reason: reasonController.text.trim().isEmpty ? null : reasonController.text.trim(),
      );
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Order rejected')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error rejecting order: $e')),
        );
      }
    }
  }

  void _showOrderDetails(Map<String, dynamic> order) async {
    // Fetch full order details with items
    try {
      final fullOrder = await _adminOrderService.getOrderById(order['id']);
      if (fullOrder != null && mounted) {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (context) => OrderDetailSheet(
            order: fullOrder,
            onStatusUpdate: (newStatus) async {
              await _updateOrderStatus(order['id'], newStatus);
              if (context.mounted) {
                Navigator.pop(context);
              }
            },
            onApprove: () async {
              await _approveOrder(order['id']);
              if (context.mounted) {
                Navigator.pop(context);
              }
            },
            onReject: () async {
              await _rejectOrder(order['id']);
              if (context.mounted) {
                Navigator.pop(context);
              }
            },
            onAssignDriver: () async {
              await _showAssignDriverDialog(fullOrder);
            },
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading order details: $e')),
        );
      }
    }
  }

  Future<void> _showAssignDriverDialog(Map<String, dynamic> order) async {
    try {
      final orderId = order['id'] as String;

      final drivers = await _shippingService.getAvailableDrivers();
      if (drivers.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No delivery drivers are currently available.')),
          );
        }
        return;
      }

      // Get existing assignment if it exists
      Map<String, dynamic>? assignment;
      Map<String, dynamic>? shippingInfo;
      try {
        assignment = await _shippingService.getDeliveryAssignmentByOrderId(orderId);
        // If assignment exists, use it as shipping info
        if (assignment != null) {
          shippingInfo = assignment;
        } else {
          // If no assignment, get order info for shipping details
          shippingInfo = await _shippingService.getShippingByOrderId(orderId);
        }
      } catch (e) {
        // If there's an error getting assignment/shipping, use order info directly
        debugPrint('Could not fetch assignment/shipping info: $e');
        shippingInfo = {
          'id': null,
          'order_id': orderId,
          'shipping_address': order['shipping_address'],
          'shipping_cost': order['shipping_cost'],
        };
      }

      final result = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        builder: (context) => AssignDriverSheet(
          order: order,
          shipping: shippingInfo ?? {}, // Use empty map if no shipping record yet
          drivers: drivers,
          existingAssignment: assignment,
          onSubmit: (driverId, date, slot, notes) async {
            await _shippingService.assignDriver(
              shippingId: shippingInfo?['id']?.toString() ?? '', // May be empty with consolidated table
              orderId: orderId,
              driverId: driverId,
              deliveryDate: date,
              deliveryTimeSlot: slot,
              deliveryNotes: notes,
            );
          },
        ),
      );

      if (result == true) {
        await _loadData();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Driver assigned successfully')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to assign driver: $e')),
        );
      }
    }
}
}

// Order Detail Sheet
class OrderDetailSheet extends StatelessWidget {
  final Map<String, dynamic> order;
  final Future<void> Function(String) onStatusUpdate;
  final Future<void> Function()? onApprove;
  final Future<void> Function()? onReject;
  final Future<void> Function()? onAssignDriver;

  const OrderDetailSheet({
    super.key,
    required this.order,
    required this.onStatusUpdate,
    this.onApprove,
    this.onReject,
    this.onAssignDriver,
  });

  String _getStatusLabel(String? status) {
    if (status == null || status.isEmpty) return 'Pending';
    
    switch (status.toLowerCase()) {
      case 'pending_admin_approval':
        return 'Pending Admin Approval';
      case 'pending':
        return 'Pending';
      case 'confirmed':
        return 'Confirmed';
      case 'processing':
        return 'Processing';
      case 'waiting_for_production':
        return 'Waiting for Production';
      case 'waiting_for_qc':
        return 'Waiting for QC';
      case 'ready_for_delivery':
        return 'Ready for Delivery';
      case 'out_for_delivery':
        return 'Out for Delivery';
      case 'completed':
        return 'Completed';
      case 'shipped':
        return 'Shipped';
      case 'delivered':
        return 'Delivered';
      case 'rejected':
        return 'Rejected';
      case 'cancelled':
        return 'Cancelled';
      // Warranty statuses
      case 'warranty_pickup_scheduled':
        return 'Warranty Pickup Scheduled';
      case 'warranty_in_repair':
        return 'Warranty In Repair';
      case 'warranty_ready_for_return':
        return 'Warranty Ready for Return';
      case 'warranty_return_delivered':
        return 'Warranty Return Delivered';
      default:
        return status.toUpperCase();
    }
  }

  Color _getStatusColor(String? status) {
    if (status == null || status.isEmpty) return Colors.orange;
    
    switch (status.toLowerCase()) {
      case 'pending_admin_approval':
        return Colors.deepOrange;
      case 'pending':
        return Colors.orange;
      case 'confirmed':
        return Colors.blue;
      case 'processing':
        return Colors.blue;
      case 'waiting_for_production':
        return Colors.purple;
      case 'waiting_for_qc':
        return Colors.teal;
      case 'ready_for_delivery':
        return Colors.green;
      case 'out_for_delivery':
        return Colors.orange;
      case 'completed':
        return Colors.teal;
      case 'shipped':
        return Colors.purple;
      case 'delivered':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      case 'rejected':
        return Colors.redAccent;
      // Warranty statuses
      case 'warranty_pickup_scheduled':
        return Colors.amber; // Yellow/amber for scheduled
      case 'warranty_in_repair':
        return Colors.deepPurple; // Purple for in repair
      case 'warranty_ready_for_return':
        return Colors.blue; // Blue for ready
      case 'warranty_return_delivered':
        return Colors.orange; // Orange for delivered (awaiting confirmation)
      default:
        return Colors.grey;
    }
  }

  String _getPaymentStatusLabel(String? status) {
    if (status == null || status.isEmpty) return 'Pending';
    
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Payment Pending';
      case 'paid':
        return 'Paid';
      case 'failed':
        return 'Failed';
      case 'refunded':
        return 'Refunded';
      default:
        return status.toUpperCase();
    }
  }

  Color _getPaymentStatusColor(String? status) {
    if (status == null || status.isEmpty) return Colors.orange;
    
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'paid':
        return Colors.green;
      case 'failed':
        return Colors.red;
      case 'refunded':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  String _formatDate(dynamic date) {
    if (date == null) return 'N/A';
    try {
      final dateTime = date is String ? DateTime.parse(date) : date as DateTime;
      return '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')} '
          '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return date.toString();
    }
  }

  String _formatAddress(Map<String, dynamic>? address) {
    if (address == null) return 'N/A';
    
    final parts = <String>[];
    if (address['street'] != null) parts.add(address['street']);
    if (address['barangay'] != null) parts.add(address['barangay']);
    if (address['city'] != null) parts.add(address['city']);
    if (address['province'] != null) parts.add(address['province']);
    if (address['postal_code'] != null) parts.add(address['postal_code']);
    
    return parts.isEmpty ? 'N/A' : parts.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final orderNumber = order['order_number'] ?? 'N/A';
    final customerName = order['users']?['full_name'] ?? 'Unknown';
    final customerEmail = order['users']?['email'] ?? '';
    final currentStatus = order['status'] as String?;
    final paymentStatus = order['payment_status'] as String?;
    final orderItems = order['order_items'] as List? ?? [];
    final shippingAddress = order['shipping_address'] as Map<String, dynamic>?;
    final billingAddress = order['billing_address'] as Map<String, dynamic>?;
    final requiresProduction = order['requires_production'] == true;
    final requiresCustomization = order['requires_customization'] == true;

    return Container(
      height: MediaQuery.of(context).size.height * 0.9,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                const Text(
                  'Order Details',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(),
          // Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status Cards
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: _getStatusColor(currentStatus).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _getStatusColor(currentStatus).withOpacity(0.3),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Order Status',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _getStatusLabel(currentStatus),
                                style: TextStyle(
                                  color: _getStatusColor(currentStatus),
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: _getPaymentStatusColor(paymentStatus).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _getPaymentStatusColor(paymentStatus).withOpacity(0.3),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Payment Status',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _getPaymentStatusLabel(paymentStatus),
                                style: TextStyle(
                                  color: _getPaymentStatusColor(paymentStatus),
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  
                  // Order Information
                  _buildSectionTitle('Order Information'),
                  const SizedBox(height: 12),
                  _buildDetailRow('Order Number', orderNumber),
                  _buildDetailRow('Order Date', _formatDate(order['created_at'])),
                  if (order['updated_at'] != null)
                    _buildDetailRow('Last Updated', _formatDate(order['updated_at'])),
                  if (order['tracking_number'] != null)
                    _buildDetailRow('Tracking Number', order['tracking_number']),
                  if (order['estimated_delivery_date'] != null)
                    _buildDetailRow('Estimated Delivery', _formatDate(order['estimated_delivery_date'])),
                  if (order['delivered_at'] != null)
                    _buildDetailRow('Delivered At', _formatDate(order['delivered_at'])),
                  _buildDetailRow('Requires Production', requiresProduction ? 'Yes' : 'No'),
                  _buildDetailRow('Customization', requiresCustomization ? 'Requested' : 'None'),
                  const SizedBox(height: 16),
                  
                  // Customer Information
                  _buildSectionTitle('Customer Information'),
                  const SizedBox(height: 12),
                  _buildDetailRow('Name', customerName),
                  if (customerEmail.isNotEmpty)
                    _buildDetailRow('Email', customerEmail),
                  const SizedBox(height: 16),
                  
                  // Order Items
                  _buildSectionTitle('Order Items (${orderItems.length})'),
                  const SizedBox(height: 12),
                  ...orderItems.map((item) => _buildOrderItemCard(item)),
                  const SizedBox(height: 16),
                  
                  // Order Summary
                  _buildSectionTitle('Order Summary'),
                  const SizedBox(height: 12),
                  _buildDetailRow('Subtotal', '₱${(order['subtotal'] as num?)?.toStringAsFixed(2) ?? '0.00'}'),
                  Builder(
                    builder: (context) {
                      final taxValue = (order['tax'] as num?)?.toDouble() ?? 0.0;
                      if (taxValue > 0) {
                        return _buildDetailRow('Tax', '₱${taxValue.toStringAsFixed(2)}');
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                  Builder(
                    builder: (context) {
                      final shippingValue = (order['shipping_cost'] as num?)?.toDouble() ?? 0.0;
                      if (shippingValue > 0) {
                        return _buildDetailRow('Shipping Cost', '₱${shippingValue.toStringAsFixed(2)}');
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                  const Divider(height: 32),
                  _buildDetailRow(
                    'Total Amount',
                    '₱${(order['total_amount'] as num?)?.toStringAsFixed(2) ?? '0.00'}',
                    isBold: true,
                  ),
                  const SizedBox(height: 16),
                  
                  // Shipping Address
                  _buildSectionTitle('Shipping Address'),
                  const SizedBox(height: 12),
                  _buildDetailRow('Address', _formatAddress(shippingAddress)),
                  const SizedBox(height: 16),
                  
                  // Billing Address (if different)
                  if (billingAddress != null)
                    ...[
                      _buildSectionTitle('Billing Address'),
                      const SizedBox(height: 12),
                      _buildDetailRow('Address', _formatAddress(billingAddress)),
                      const SizedBox(height: 16),
                    ],
                  
                  // Notes
                  if (order['customization_notes'] != null &&
                      order['customization_notes'].toString().isNotEmpty)
                    ...[
                      _buildSectionTitle('Customization Notes'),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade100),
                        ),
                        child: Text(
                          order['customization_notes'],
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.blue.shade900,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  if (order['notes'] != null && order['notes'].toString().isNotEmpty)
                    ...[
                      _buildSectionTitle('Notes'),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Text(
                          order['notes'],
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                    ],
                  
                  if (currentStatus == 'pending_admin_approval' && (onApprove != null || onReject != null)) ...[
                    const SizedBox(height: 24),
                    _buildSectionTitle('Admin Approval'),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        if (onApprove != null)
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: onApprove,
                              icon: const Icon(Icons.check_circle),
                              label: const Text('Approve Order'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                              ),
                            ),
                          ),
                        if (onApprove != null && onReject != null)
                          const SizedBox(width: 12),
                        if (onReject != null)
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: onReject,
                              icon: const Icon(Icons.cancel),
                              label: const Text('Reject Order'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 24),
                  _buildSectionTitle('Update Order Status'),
                  const SizedBox(height: 12),
                  _buildStatusUpdateButtons(context, currentStatus),
                  const SizedBox(height: 16),
                  if (onAssignDriver != null &&
                      currentStatus == 'ready_for_delivery')
                    ElevatedButton.icon(
                      onPressed: onAssignDriver,
                      icon: const Icon(Icons.local_shipping),
                      label: const Text('Assign Delivery Driver'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusUpdateButtons(BuildContext context, String? currentStatus) {
    final status = currentStatus?.toLowerCase() ?? 'pending';
    
    if (status == 'pending_admin_approval') {
      return Text(
        'Approve or reject this order before updating its workflow status.',
        style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
      );
    }
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Pending -> Confirmed
        if (status == 'pending')
          ElevatedButton.icon(
            onPressed: () async => await onStatusUpdate('confirmed'),
            icon: const Icon(Icons.check_circle),
            label: const Text('Confirm Order'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        
        // Confirmed -> Processing
        if (status == 'confirmed')
          ElevatedButton.icon(
            onPressed: () async => await onStatusUpdate('processing'),
            icon: const Icon(Icons.build),
            label: const Text('Start Processing'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        
        // Processing -> Shipped
        if (status == 'processing')
          ElevatedButton.icon(
            onPressed: () async => await onStatusUpdate('shipped'),
            icon: const Icon(Icons.local_shipping),
            label: const Text('Mark as Shipped'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.purple,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        
        // Shipped -> Delivered
        if (status == 'shipped')
          ElevatedButton.icon(
            onPressed: () async => await onStatusUpdate('delivered'),
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Mark as Delivered'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        
        // Cancel button (available for pending, confirmed, processing)
        if (status == 'pending' || status == 'confirmed' || status == 'processing') ...[
          if (status != 'pending') const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async => await onStatusUpdate('cancelled'),
            icon: const Icon(Icons.cancel),
            label: const Text('Cancel Order'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red,
              padding: const EdgeInsets.symmetric(vertical: 16),
              side: const BorderSide(color: Colors.red),
            ),
          ),
        ],
        
        // If order is already delivered or cancelled, show info message
        if (status == 'delivered' || status == 'cancelled')
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: status == 'delivered' ? Colors.green.shade50 : Colors.red.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: status == 'delivered' ? Colors.green.shade200 : Colors.red.shade200,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  status == 'delivered' ? Icons.check_circle : Icons.info,
                  color: status == 'delivered' ? Colors.green : Colors.red,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    status == 'delivered'
                        ? 'This order has been delivered and completed.'
                        : 'This order has been cancelled.',
                    style: TextStyle(
                      color: status == 'delivered' ? Colors.green.shade700 : Colors.red.shade700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: Colors.black87,
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderItemCard(Map<String, dynamic> item) {
    final furniture = item['furniture'] as Map<String, dynamic>?;
    final furnitureName = item['furniture_name'] ?? 'Unknown';
    final quantity = item['quantity'] as int? ?? 1;
    final price = (item['furniture_price'] as num?)?.toDouble() ?? 0.0;
    final subtotal = (item['subtotal'] as num?)?.toDouble() ?? 0.0;
    final imageUrls = furniture?['image_urls'] as List?;
    final firstImage = imageUrls != null && imageUrls.isNotEmpty ? imageUrls[0] : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Image
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: firstImage != null
                ? Image.network(
                    firstImage,
                    width: 80,
                    height: 80,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      width: 80,
                      height: 80,
                      color: Colors.grey.shade200,
                      child: Icon(
                        Icons.chair,
                        color: Colors.grey.shade400,
                      ),
                    ),
                  )
                : Container(
                    width: 80,
                    height: 80,
                    color: Colors.grey.shade200,
                    child: Icon(
                      Icons.chair,
                      color: Colors.grey.shade400,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          // Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  furnitureName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Quantity: $quantity',
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 12,
                  ),
                ),
                Text(
                  'Price: ₱${price.toStringAsFixed(2)}',
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Subtotal: ₱${subtotal.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AssignDriverSheet extends StatefulWidget {
  final Map<String, dynamic> order;
  final Map<String, dynamic> shipping;
  final List<Map<String, dynamic>> drivers;
  final Map<String, dynamic>? existingAssignment;
  final Future<void> Function(
    String driverId,
    DateTime? deliveryDate,
    String? timeSlot,
    String? notes,
  ) onSubmit;

  const AssignDriverSheet({
    super.key,
    required this.order,
    required this.shipping,
    required this.drivers,
    this.existingAssignment,
    required this.onSubmit,
  });

  @override
  State<AssignDriverSheet> createState() => _AssignDriverSheetState();
}

class _AssignDriverSheetState extends State<AssignDriverSheet> {
  String? _selectedDriverId;
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  final TextEditingController _notesController = TextEditingController();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final assignment = widget.existingAssignment;
    if (assignment != null) {
      _selectedDriverId = assignment['driver_id'] as String?;
      final dateValue = assignment['delivery_date'] as String?;
      if (dateValue != null) {
        _selectedDate = DateTime.tryParse(dateValue);
      }
      // Parse delivery_time if it exists, otherwise try to parse delivery_time_slot
      final timeValue = assignment['delivery_time'] as String?;
      if (timeValue != null) {
        try {
          final timeParts = timeValue.split(':');
          if (timeParts.length >= 2) {
            _selectedTime = TimeOfDay(
              hour: int.parse(timeParts[0]),
              minute: int.parse(timeParts[1]),
            );
          }
        } catch (e) {
          // If parsing fails, ignore
        }
      }
      _notesController.text = assignment['delivery_notes']?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final orderNumber = widget.order['order_number'] ?? 'N/A';

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text(
                    'Assign Driver • $orderNumber',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Select Driver',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _selectedDriverId,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'Choose driver',
                ),
                items: widget.drivers
                    .map(
                      (driver) => DropdownMenuItem<String>(
                        value: driver['id'] as String,
                        child: Text(driver['full_name'] ?? 'Driver'),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  setState(() => _selectedDriverId = value);
                },
              ),
              const SizedBox(height: 16),
              const Text(
                'Delivery Date',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate ?? now,
                    firstDate: now.subtract(const Duration(days: 1)),
                    lastDate: now.add(const Duration(days: 365)),
                  );
                  if (picked != null) {
                    setState(() => _selectedDate = picked);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today, size: 20),
                      const SizedBox(width: 12),
                      Text(
                        _selectedDate == null
                            ? 'Pick a date'
                            : '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}',
                      ),
                      const Spacer(),
                      const Icon(Icons.edit_calendar_outlined),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Delivery Time',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: () async {
                  final initialTime = _selectedTime ?? TimeOfDay.now();
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: initialTime,
                    helpText: 'Select delivery time',
                  );
                  if (picked != null) {
                    setState(() => _selectedTime = picked);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.access_time, size: 20),
                      const SizedBox(width: 12),
                      Text(
                        _selectedTime == null
                            ? 'Pick a time'
                            : _selectedTime!.format(context),
                      ),
                      const Spacer(),
                      const Icon(Icons.edit_calendar_outlined),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _notesController,
                decoration: const InputDecoration(
                  labelText: 'Notes for Driver (optional)',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isSaving
                    ? null
                    : () async {
                        if (_selectedDriverId == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Please select a driver.')),
                          );
                          return;
                        }
                        setState(() => _isSaving = true);
                        try {
                          // Format time as HH:mm if selected
                          String? timeString;
                          if (_selectedTime != null) {
                            timeString = '${_selectedTime!.hour.toString().padLeft(2, '0')}:${_selectedTime!.minute.toString().padLeft(2, '0')}';
                          }
                          await widget.onSubmit(
                            _selectedDriverId!,
                            _selectedDate,
                            timeString,
                            _notesController.text.trim().isEmpty
                                ? null
                                : _notesController.text.trim(),
                          );
                          if (mounted) {
                            Navigator.pop(context, true);
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Failed to assign driver: $e')),
                            );
                          }
                        } finally {
                          if (mounted) setState(() => _isSaving = false);
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: Text(_isSaving ? 'Assigning...' : 'Assign Driver'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

