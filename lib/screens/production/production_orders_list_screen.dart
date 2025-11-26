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
                        value: 'waiting_for_production',
                        child: Text('Waiting for Production'),
                      ),
                      DropdownMenuItem(
                        value: 'in_production',
                        child: Text('In Production'),
                      ),
                      DropdownMenuItem(
                        value: 'waiting_for_qc',
                        child: Text('Waiting for QC'),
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
                              backgroundColor:
                                  _getStatusColor(order['status']).withOpacity(0.1),
                              child: Icon(
                                Icons.precision_manufacturing,
                                color: _getStatusColor(order['status']),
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
                                const SizedBox(height: 8),
                                _buildStatusChip(order['status']),
                                const SizedBox(height: 8),
                                _buildActionButtons(order),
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
      case 'waiting_for_production':
        return Colors.blue;
      case 'in_production':
        return Colors.orange;
      case 'waiting_for_qc':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }

  String _getStatusLabel(String? status) {
    switch (status) {
      case 'waiting_for_production':
        return 'Waiting for Production';
      case 'in_production':
        return 'In Production';
      case 'waiting_for_qc':
        return 'Waiting for QC';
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

  Widget _buildActionButtons(Map<String, dynamic> order) {
    final status = order['status'] as String? ?? '';

    if (status == 'waiting_for_production') {
      return Align(
        alignment: Alignment.centerLeft,
        child: ElevatedButton.icon(
          onPressed: () => _handleStartProduction(order['id']?.toString() ?? ''),
          icon: const Icon(Icons.play_arrow),
          label: const Text('Start Production'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
          ),
        ),
      );
    }

    if (status == 'in_production') {
      return Align(
        alignment: Alignment.centerLeft,
        child: ElevatedButton.icon(
          onPressed: () => _handleMarkDone(order['id']?.toString() ?? ''),
          icon: const Icon(Icons.check_circle),
          label: const Text('Mark Production Done'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green.shade600,
            foregroundColor: Colors.white,
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Future<void> _handleStartProduction(String orderId) async {
    if (orderId.isEmpty) return;
    try {
      await _productionService.startProduction(orderId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Production started')),
        );
      }
      _loadOrders();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _handleMarkDone(String orderId) async {
    if (orderId.isEmpty) return;
    try {
      await _productionService.markProductionDone(orderId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Order sent to QC')),
        );
      }
      _loadOrders();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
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
            onWorkflowChanged: _loadOrders,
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

// Production Order Detail Sheet
class ProductionOrderDetailSheet extends StatefulWidget {
  final Map<String, dynamic> order;
  final VoidCallback? onWorkflowChanged;

  const ProductionOrderDetailSheet({
    super.key,
    required this.order,
    this.onWorkflowChanged,
  });

  @override
  State<ProductionOrderDetailSheet> createState() =>
      _ProductionOrderDetailSheetState();
}

class _ProductionOrderDetailSheetState
    extends State<ProductionOrderDetailSheet> {
  final _productionService = ProductionService();
  late Map<String, dynamic> _order;
  bool _isActionInProgress = false;

  @override
  void initState() {
    super.initState();
    _order = Map<String, dynamic>.from(widget.order);
  }

  String _getStatusLabel(String? status) {
    if (status == null || status.isEmpty) return 'Pending';

    switch (status.toLowerCase()) {
      case 'waiting_for_production':
        return 'Waiting for Production';
      case 'in_production':
        return 'In Production';
      case 'waiting_for_qc':
        return 'Waiting for QC';
      default:
        return status.toUpperCase();
    }
  }

  Color _getStatusColor(String? status) {
    if (status == null || status.isEmpty) return Colors.orange;

    switch (status.toLowerCase()) {
      case 'waiting_for_production':
        return Colors.blue;
      case 'in_production':
        return Colors.orange;
      case 'waiting_for_qc':
        return Colors.purple;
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

  Future<void> _startProduction() async {
    if (_isActionInProgress) return;
    final orderId = _order['id']?.toString();
    if (orderId == null) return;

    setState(() => _isActionInProgress = true);
    try {
      await _productionService.startProduction(orderId);
      setState(() {
        _order['status'] = 'in_production';
        _order['production_status'] = 'in_progress';
      });
      widget.onWorkflowChanged?.call();
      _showSnack('Production started');
    } catch (e) {
      _showSnack('Failed to start production: $e');
    } finally {
      if (mounted) {
        setState(() => _isActionInProgress = false);
      }
    }
  }

  Future<void> _markProductionDone() async {
    if (_isActionInProgress) return;
    final orderId = _order['id']?.toString();
    if (orderId == null) return;

    setState(() => _isActionInProgress = true);
    try {
      await _productionService.markProductionDone(orderId);
      setState(() {
        _order['status'] = 'waiting_for_qc';
        _order['production_status'] = 'pending';
      });
      widget.onWorkflowChanged?.call();
      _showSnack('Order sent to QC');
    } catch (e) {
      _showSnack('Failed to mark production done: $e');
    } finally {
      if (mounted) {
        setState(() => _isActionInProgress = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final orderNumber = _order['order_number'] ?? 'N/A';
    final customerName = _order['users']?['full_name'] ?? 'Unknown';
    final customerEmail = _order['users']?['email'] ?? '';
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
                      color: _getStatusColor(orderStatus).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _getStatusColor(
                          orderStatus,
                        ).withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: _getStatusColor(orderStatus),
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
                                _getStatusLabel(orderStatus),
                                style: TextStyle(
                                  color: _getStatusColor(orderStatus),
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
    final status = (_order['status'] as String?) ?? '';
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
            if (status == 'waiting_for_production')
              ElevatedButton.icon(
                onPressed: _isActionInProgress ? null : _startProduction,
                icon: _isActionInProgress
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.play_arrow),
                label: Text(
                  _isActionInProgress ? 'Starting...' : 'Start Production',
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                ),
              )
            else if (status == 'in_production')
              ElevatedButton.icon(
                onPressed: _isActionInProgress ? null : _markProductionDone,
                icon: _isActionInProgress
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle_outline),
                label: Text(
                  _isActionInProgress ? 'Updating...' : 'Mark Production Done',
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: Colors.green.shade600,
                  foregroundColor: Colors.white,
                ),
              )
            else
              Text(
                'No production actions available for this status.',
                style: TextStyle(color: Colors.grey.shade600),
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


