import 'package:flutter/material.dart';
import '../../services/admin_order_service.dart';

class OrdersManagementScreen extends StatefulWidget {
  const OrdersManagementScreen({super.key});

  @override
  State<OrdersManagementScreen> createState() => _OrdersManagementScreenState();
}

class _OrdersManagementScreenState extends State<OrdersManagementScreen> {
  final _adminOrderService = AdminOrderService();
  List<Map<String, dynamic>> _orders = [];
  Map<String, dynamic>? _stats;
  bool _isLoading = true;
  String? _selectedStatus;
  String? _selectedPaymentStatus;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final orders = await _adminOrderService.getAllOrders(
        status: _selectedStatus,
        paymentStatus: _selectedPaymentStatus,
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
              child: Row(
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
                      DropdownMenuItem(value: 'pending', child: Text('Pending')),
                      DropdownMenuItem(value: 'confirmed', child: Text('Confirmed')),
                      DropdownMenuItem(value: 'processing', child: Text('Processing')),
                      DropdownMenuItem(value: 'shipped', child: Text('Shipped')),
                      DropdownMenuItem(value: 'delivered', child: Text('Delivered')),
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
      case 'pending':
        return 'Pending';
      case 'confirmed':
        return 'Confirmed';
      case 'processing':
        return 'Processing';
      case 'shipped':
        return 'Shipped';
      case 'delivered':
        return 'Delivered';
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
      case 'pending':
        return Colors.orange;
      case 'confirmed':
        return Colors.blue;
      case 'processing':
        return Colors.blue;
      case 'shipped':
        return Colors.purple;
      case 'delivered':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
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
}

// Order Detail Sheet
class OrderDetailSheet extends StatelessWidget {
  final Map<String, dynamic> order;
  final Future<void> Function(String) onStatusUpdate;

  const OrderDetailSheet({
    super.key,
    required this.order,
    required this.onStatusUpdate,
  });

  String _getStatusLabel(String? status) {
    if (status == null || status.isEmpty) return 'Pending';
    
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Pending';
      case 'confirmed':
        return 'Confirmed';
      case 'processing':
        return 'Processing';
      case 'shipped':
        return 'Shipped';
      case 'delivered':
        return 'Delivered';
      case 'cancelled':
        return 'Cancelled';
      default:
        return status.toUpperCase();
    }
  }

  Color _getStatusColor(String? status) {
    if (status == null || status.isEmpty) return Colors.orange;
    
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'confirmed':
        return Colors.blue;
      case 'processing':
        return Colors.blue;
      case 'shipped':
        return Colors.purple;
      case 'delivered':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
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
                  
                  // Status Update Section
                  const SizedBox(height: 24),
                  _buildSectionTitle('Update Order Status'),
                  const SizedBox(height: 12),
                  _buildStatusUpdateButtons(context, currentStatus),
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

