import 'package:flutter/material.dart';
import '../../services/production_service.dart';

class ProductionOrdersListScreen extends StatefulWidget {
  const ProductionOrdersListScreen({super.key});

  @override
  State<ProductionOrdersListScreen> createState() =>
      _ProductionOrdersListScreenState();
}

class _ProductionOrdersListScreenState
    extends State<ProductionOrdersListScreen> {
  final _productionService = ProductionService();
  List<Map<String, dynamic>> _orders = [];
  bool _isLoading = true;
  String? _selectedStatus;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    setState(() => _isLoading = true);
    try {
      final orders = await _productionService.getProductionOrders(
        productionStatus: _selectedStatus,
        allowedStatuses: const ['pending', 'in_production'],
      );
      setState(() {
        _orders = orders;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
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
        title: const Text('Orders for Production'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadOrders,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Container(
        color: const Color(0xFFF8FAFC),
        child: Column(
          children: [
            // Filters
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
                    'Orders for Production',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  DropdownButton<String>(
                    value: _selectedStatus,
                    hint: const Text('All Status'),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('All Status')),
                      DropdownMenuItem(
                        value: 'pending',
                        child: Text('Pending'),
                      ),
                      DropdownMenuItem(
                        value: 'in_production',
                        child: Text('In Production'),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() => _selectedStatus = value);
                      _loadOrders();
                    },
                  ),
                ],
              ),
            ),

            // Orders List
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _orders.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.assignment_outlined,
                            size: 64,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No orders found',
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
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
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: _getStatusColor(
                                order['production_status'],
                              ).withOpacity(0.1),
                              child: Icon(
                                Icons.shopping_cart_outlined,
                                color: _getStatusColor(
                                  order['production_status'],
                                ),
                              ),
                            ),
                            title: Text(
                              'Order ${order['order_number']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Customer: ${order['users']?['full_name'] ?? 'Unknown'}',
                                ),
                                Text('Items: ${order['items_count'] ?? 0}'),
                                if (order['created_at'] != null)
                                  Text(
                                    'Order Date: ${_formatDate(order['created_at'])}',
                                  ),
                                const SizedBox(height: 4),
                                _buildStatusChip(order['production_status']),
                              ],
                            ),
                            onTap: () {
                              _showOrderDetails(order);
                            },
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

  Widget _buildStatusChip(String? status) {
    final color = _getStatusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        _getStatusLabel(status),
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Color _getStatusColor(String? status) {
    switch (status) {
      case 'pending':
        return Colors.blue;
      case 'in_production':
        return Colors.orange;
      case 'quality_check':
        return Colors.purple;
      case 'ready_to_ship':
        return Colors.teal;
      case 'shipped':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String _getStatusLabel(String? status) {
    switch (status) {
      case 'pending':
        return 'Pending';
      case 'in_production':
        return 'In Production';
      case 'quality_check':
        return 'Quality Check';
      case 'ready_to_ship':
        return 'Ready to Ship';
      case 'shipped':
        return 'Shipped';
      default:
        return 'Unknown';
    }
  }

  String _formatDate(dynamic date) {
    if (date == null) return 'N/A';
    try {
      final dateTime = date is String ? DateTime.parse(date) : date as DateTime;
      return '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')}';
    } catch (e) {
      return date.toString();
    }
  }

  void _showOrderDetails(Map<String, dynamic> order) async {
    // Fetch full order details with items
    try {
      final fullOrder = await _productionService.getOrderById(order['id']);
      if (fullOrder != null && mounted) {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (context) => ProductionOrderDetailSheet(
            order: fullOrder,
            onStatusUpdated: _loadOrders,
            onOrderUpdated: _handleOrderUpdated,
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

  void _handleOrderUpdated(Map<String, dynamic> updatedOrder) {
    setState(() {
      _orders = _orders.map((order) {
        return _idsMatch(order['id'], updatedOrder['id'])
            ? {...order, ...updatedOrder}
            : order;
      }).toList();
    });
  }

  bool _idsMatch(dynamic a, dynamic b) {
    final idA = a is String ? a : a?.toString();
    final idB = b is String ? b : b?.toString();
    if (idA == null || idB == null) return false;
    return idA == idB;
  }
}

// Production Order Detail Sheet
class ProductionOrderDetailSheet extends StatefulWidget {
  final Map<String, dynamic> order;
  final VoidCallback? onStatusUpdated;
  final ValueChanged<Map<String, dynamic>>? onOrderUpdated;

  const ProductionOrderDetailSheet({
    super.key,
    required this.order,
    this.onStatusUpdated,
    this.onOrderUpdated,
  });

  @override
  State<ProductionOrderDetailSheet> createState() =>
      _ProductionOrderDetailSheetState();
}

class _ProductionOrderDetailSheetState
    extends State<ProductionOrderDetailSheet> {
  final _productionService = ProductionService();
  late Map<String, dynamic> _order;
  String? _selectedStatus;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();
    _order = Map<String, dynamic>.from(widget.order);
    _selectedStatus = _order['production_status'] as String?;
  }

  String _getStatusLabel(String? status) {
    if (status == null || status.isEmpty) return 'Pending';

    switch (status.toLowerCase()) {
      case 'pending':
        return 'Pending';
      case 'in_production':
        return 'In Production';
      case 'quality_check':
        return 'Quality Check';
      case 'ready_to_ship':
        return 'Ready to Ship';
      case 'shipped':
        return 'Shipped';
      default:
        return status.toUpperCase();
    }
  }

  Color _getStatusColor(String? status) {
    if (status == null || status.isEmpty) return Colors.orange;

    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.blue;
      case 'in_production':
        return Colors.orange;
      case 'quality_check':
        return Colors.purple;
      case 'ready_to_ship':
        return Colors.teal;
      case 'shipped':
        return Colors.green;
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

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _updateStatus(String newStatus) async {
    final orderId = _order['id']?.toString();
    if (orderId == null || orderId.isEmpty) {
      _showSnack('Cannot update status: missing order ID');
      return;
    }

    setState(() => _isUpdating = true);

    try {
      final updatedOrder = await _productionService.updateProductionStatus(
        orderId: orderId,
        productionStatus: newStatus,
      );

      setState(() {
        final nextOrder = Map<String, dynamic>.from(updatedOrder ?? _order);
        nextOrder['production_status'] = newStatus;
        _order = nextOrder;
        _selectedStatus = newStatus;
      });

      widget.onOrderUpdated?.call(_order);
      widget.onStatusUpdated?.call();
      _showSnack('Production status updated to ${_getStatusLabel(newStatus)}');
    } catch (e) {
      _showSnack('Failed to update status: $e');
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  void _handleSaveStatus() {
    final selected = _selectedStatus;
    final currentStatus = _order['production_status'] as String?;

    if (selected == null || selected.isEmpty) {
      _showSnack('Select a production status first');
      return;
    }

    if (selected == currentStatus) {
      _showSnack('Order already set to ${_getStatusLabel(selected)}');
      return;
    }

    _updateStatus(selected);
  }

  void _handlePassToQualityCheck() {
    final currentStatus = _order['production_status'] as String?;
    if (currentStatus == 'quality_check') {
      _showSnack('Order already passed to Quality Check');
      return;
    }
    _updateStatus('quality_check');
  }

  @override
  Widget build(BuildContext context) {
    final orderNumber = _order['order_number'] ?? 'N/A';
    final customerName = _order['users']?['full_name'] ?? 'Unknown';
    final customerEmail = _order['users']?['email'] ?? '';
    final productionStatus = _order['production_status'] as String?;
    final orderStatus = _order['status'] as String?;
    final orderItems = _order['order_items'] as List? ?? [];
    final shippingAddress = _order['shipping_address'] as Map<String, dynamic>?;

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
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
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
                  // Status Card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _getStatusColor(productionStatus).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _getStatusColor(
                          productionStatus,
                        ).withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: _getStatusColor(productionStatus),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Production Status',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _getStatusLabel(
                                  _order['production_status'] as String?,
                                ),
                                style: TextStyle(
                                  color: _getStatusColor(productionStatus),
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildProductionActionsCard(),
                  const SizedBox(height: 24),

                  // Order Information
                  _buildSectionTitle('Order Information'),
                  const SizedBox(height: 12),
                  _buildDetailRow('Order Number', orderNumber),
                  _buildDetailRow('Order Status', orderStatus ?? 'N/A'),
                  _buildDetailRow(
                    'Order Date',
                    _formatDate(_order['created_at']),
                  ),
                  if (_order['updated_at'] != null)
                    _buildDetailRow(
                      'Last Updated',
                      _formatDate(_order['updated_at']),
                    ),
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
                  _buildDetailRow(
                    'Subtotal',
                    '₱${(_order['subtotal'] as num?)?.toStringAsFixed(2) ?? '0.00'}',
                  ),
                  Builder(
                    builder: (context) {
                      final taxValue =
                          (_order['tax'] as num?)?.toDouble() ?? 0.0;
                      if (taxValue > 0) {
                        return _buildDetailRow(
                          'Tax',
                          '₱${taxValue.toStringAsFixed(2)}',
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                  Builder(
                    builder: (context) {
                      final shippingValue =
                          (_order['shipping_cost'] as num?)?.toDouble() ?? 0.0;
                      if (shippingValue > 0) {
                        return _buildDetailRow(
                          'Shipping Cost',
                          '₱${shippingValue.toStringAsFixed(2)}',
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                  const Divider(height: 32),
                  _buildDetailRow(
                    'Total Amount',
                    '₱${(_order['total_amount'] as num?)?.toStringAsFixed(2) ?? '0.00'}',
                    isBold: true,
                  ),
                  const SizedBox(height: 16),

                  // Shipping Address
                  _buildSectionTitle('Shipping Address'),
                  const SizedBox(height: 12),
                  _buildDetailRow('Address', _formatAddress(shippingAddress)),

                  // Notes
                  if (_order['notes'] != null &&
                      _order['notes'].toString().isNotEmpty) ...[
                    const SizedBox(height: 16),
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
                        _order['notes'],
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductionActionsCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Production Actions',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade900,
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _selectedStatus,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Production Status',
              ),
              items: const [
                DropdownMenuItem(value: 'pending', child: Text('Pending')),
                DropdownMenuItem(
                  value: 'in_production',
                  child: Text('In Production'),
                ),
                DropdownMenuItem(
                  value: 'quality_check',
                  child: Text('Quality Check'),
                ),
                DropdownMenuItem(
                  value: 'ready_to_ship',
                  child: Text('Ready to Ship'),
                ),
              ],
              onChanged: _isUpdating
                  ? null
                  : (value) {
                      setState(() => _selectedStatus = value);
                    },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isUpdating ? null : _handleSaveStatus,
                    icon: _isUpdating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(_isUpdating ? 'Updating...' : 'Save Status'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isUpdating ? null : _handlePassToQualityCheck,
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Pass to QC'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      foregroundColor: Colors.purple,
                      side: const BorderSide(color: Colors.purple),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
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
              style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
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
    final firstImage = imageUrls != null && imageUrls.isNotEmpty
        ? imageUrls[0]
        : null;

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
                      child: Icon(Icons.chair, color: Colors.grey.shade400),
                    ),
                  )
                : Container(
                    width: 80,
                    height: 80,
                    color: Colors.grey.shade200,
                    child: Icon(Icons.chair, color: Colors.grey.shade400),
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
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
                Text(
                  'Price: ₱${price.toStringAsFixed(2)}',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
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
