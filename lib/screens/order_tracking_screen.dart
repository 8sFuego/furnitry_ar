import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/order_service.dart';
import 'return_request_screen.dart';

class OrderTrackingScreen extends StatefulWidget {
  final String orderId;

  const OrderTrackingScreen({
    super.key,
    required this.orderId,
  });

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  final _orderService = OrderService();
  Map<String, dynamic>? _order;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadOrder();
  }

  Future<void> _loadOrder() async {
    try {
      final order = await _orderService.getOrderById(widget.orderId);
      setState(() {
        _order = order;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading order: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _refreshOrder() async {
    await _loadOrder();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Order Details')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_order == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Order Details')),
        body: const Center(child: Text('Order not found')),
      );
    }

    final orderNumber = _order!['order_number'] as String? ?? 'N/A';
    final status = _order!['status'] as String? ?? 'pending';
    final paymentStatus = _order!['payment_status'] as String? ?? 'pending';
    final totalAmount = (_order!['total_amount'] as num?)?.toDouble() ?? 0.0;
    final orderItems = _order!['order_items'] as List? ?? [];

    final paymentsRaw = (_order!['payments'] as List? ?? []);
    final payments = paymentsRaw
        .map<Map<String, dynamic>>((p) => Map<String, dynamic>.from(p as Map))
        .toList();
    payments.sort((a, b) {
      final aDate = DateTime.tryParse(a['created_at'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = DateTime.tryParse(b['created_at'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bDate.compareTo(aDate);
    });

    final payment = payments.isNotEmpty ? payments.first : null;

    Map<String, dynamic>? installmentPayment;
    for (final p in payments) {
      if ((p['payment_type'] as String?) == 'installment') {
        installmentPayment = p;
        break;
      }
    }
    final List installments = installmentPayment?['payment_installments'] as List? ?? [];
    final isInstallment = installmentPayment != null;

    double totalPaid = 0;
    for (final pay in payments) {
      final status = (pay['payment_status'] as String?)?.toLowerCase() ?? '';
      if (status == 'submitted' || status == 'paid' || status == 'completed') {
        totalPaid += (pay['amount'] as num?)?.toDouble() ?? 0.0;
      }
    }
    double remainingBalance = totalAmount - totalPaid;
    if (remainingBalance < 0) remainingBalance = 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Order Details'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshOrder,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshOrder,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Order Number Header
              Card(
                color: Colors.brown.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(
                        'Order #$orderNumber',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.brown.shade700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _formatDate(_order!['created_at'] as String? ?? ''),
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Order Status
              _buildSectionHeader('Order Status', Icons.info),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _buildStatusRow('Order Status', status),
                      const Divider(),
                      _buildStatusRow('Payment Status', paymentStatus),
                      if (_order!['tracking_number'] != null) ...[
                        const Divider(),
                        _buildInfoRow('Tracking Number', _order!['tracking_number']),
                      ],
                      if (_order!['estimated_delivery_date'] != null) ...[
                        const Divider(),
                        _buildInfoRow('Estimated Delivery', _formatDate(_order!['estimated_delivery_date'])),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Order Items
              _buildSectionHeader('Order Items', Icons.shopping_bag),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    ...orderItems.map((item) {
                      final name = item['furniture_name'] as String? ?? 'Unknown';
                      final quantity = item['quantity'] as int? ?? 1;
                      final subtotal = (item['subtotal'] as num?)?.toDouble() ?? 0.0;

                      return ListTile(
                        title: Text(name),
                        subtitle: Text('Quantity: $quantity'),
                        trailing: Text(
                          '₱${subtotal.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Order Summary
              _buildSectionHeader('Order Summary', Icons.receipt),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      // Order Items
                      ...orderItems.map((item) {
                        final name = item['furniture_name'] as String? ?? 'Unknown';
                        final quantity = item['quantity'] as int? ?? 1;
                        final itemSubtotal = (item['subtotal'] as num?)?.toDouble() ?? 0.0;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '$name x$quantity',
                                  style: const TextStyle(fontSize: 14),
                                ),
                              ),
                              Text(
                                '₱${itemSubtotal.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const Divider(),
                      _buildSummaryRow('Subtotal', (_order!['subtotal'] as num?)?.toDouble() ?? 0.0),
                      _buildSummaryRow('Shipping', (_order!['shipping_cost'] as num?)?.toDouble() ?? 0.0),
                      const Divider(),
                      _buildSummaryRow('Total', totalAmount, isTotal: true),
                      // Payment plan info if installment
                      if (installmentPayment != null) ...[
                        const Divider(),
                        _buildSummaryRowText(
                          'Payment Plan',
                          '${installmentPayment['installment_months'] ?? installmentPayment['total_installments'] ?? 1} months',
                        ),
                        _buildSummaryRow(
                          'First Payment (Now)',
                          (installmentPayment['amount'] as num?)?.toDouble() ?? 0.0,
                          isTotal: false,
                        ),
                        _buildSummaryRow('Remaining Balance', remainingBalance, isTotal: false),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Delivery Method
              Builder(
                builder: (context) {
                  final shippingAddress = _order!['shipping_address'] as Map<String, dynamic>?;
                  final deliveryMethod = shippingAddress?['delivery_method'] as String?;
                  if (deliveryMethod == null) return const SizedBox.shrink();
                  
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildSectionHeader('Delivery Method', Icons.local_shipping),
                      const SizedBox(height: 12),
                      Card(
                        child: ListTile(
                          leading: Icon(Icons.local_shipping, color: Colors.brown.shade700),
                          title: Text(deliveryMethod == 'standard' ? 'Standard Delivery' : 'Pickup'),
                          subtitle: const Text('Free - Shop will arrange delivery/pickup when product is ready'),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  );
                },
              ),

              const SizedBox(height: 24),

              // Payment Information
              if (payment != null) ...[
                _buildSectionHeader('Payment Information', Icons.payment),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildInfoRow('Payment Method', (payment['payment_method'] as String? ?? '').toUpperCase()),
                        _buildInfoRow('Payment Type', payment['payment_type'] == 'installment' ? 'Installment' : 'Full Payment'),
                        if (payment['reference_number'] != null)
                          _buildInfoRow('Reference Number', payment['reference_number']),
                        if (payment['proof_image_url'] != null) ...[
                          const SizedBox(height: 12),
                          const Text(
                            'Proof of Payment',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 8),
                          GestureDetector(
                            onTap: () => _showFullScreenImage(payment['proof_image_url']),
                            child: Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.network(
                                    payment['proof_image_url'],
                                    height: 200,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) => Container(
                                      height: 200,
                                      color: Colors.grey.shade200,
                                      child: const Icon(Icons.image_not_supported),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Icon(
                                      Icons.fullscreen,
                                      color: Colors.white,
                                      size: 16,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tap to enlarge',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],

              // Payment Schedule (only show if installment)
              if (isInstallment && installments.isNotEmpty) ...[
                Card(
                  color: Colors.blue.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.calendar_today, color: Colors.blue.shade700, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'Payment Schedule',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue.shade700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ...installments.map((installment) {
                          final installmentNum = installment['installment_number'] as int? ?? 0;
                          final amount = (installment['amount'] as num?)?.toDouble() ?? 0.0;
                          final dueDate = installment['due_date'] as String?;
                          final installmentStatus = installment['status'] as String? ?? 'pending';
                          final isFirst = installmentNum == 1;
                          
                          // Check if payment was submitted (customer sent payment proof, waiting for admin verification)
                          final isSubmitted = installmentStatus == 'submitted';
                          
                          // Only mark as overdue if status is pending (not submitted) and due date has passed
                          final isOverdue = installmentStatus == 'pending' &&
                              dueDate != null &&
                              DateTime.parse(dueDate).isBefore(DateTime.now());

                          String formattedDate = 'N/A';
                          if (dueDate != null) {
                            try {
                              final date = DateTime.parse(dueDate);
                              final dateFormat = DateFormat('MMMM dd, yyyy');
                              formattedDate = dateFormat.format(date);
                            } catch (e) {
                              formattedDate = _formatDate(dueDate);
                            }
                          }

                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isFirst ? Colors.green.shade300 : Colors.grey.shade300,
                                width: isFirst ? 2 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: isFirst ? Colors.green.shade100 : Colors.blue.shade100,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Text(
                                      installmentNum.toString(),
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: isFirst ? Colors.green.shade700 : Colors.blue.shade700,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Month $installmentNum',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        formattedDate,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                      if (isSubmitted) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          'SUBMITTED',
                                          style: TextStyle(
                                            color: Colors.blue,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ] else if (isOverdue) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          'OVERDUE',
                                          style: TextStyle(
                                            color: Colors.red,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '₱${amount.toStringAsFixed(2)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: isFirst ? Colors.green.shade700 : Colors.blue.shade700,
                                      ),
                                    ),
                                    if (isFirst) ...[
                                      const SizedBox(height: 4),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.green.shade100,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          'First Payment',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.green.shade700,
                                          ),
                                        ),
                                      ),
                                    ] else ...[
                                      const SizedBox(height: 4),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: isSubmitted 
                                              ? Colors.blue.shade100 
                                              : _getInstallmentStatusColor(installmentStatus).withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          isSubmitted 
                                              ? 'SUBMITTED' 
                                              : installmentStatus.toUpperCase(),
                                          style: TextStyle(
                                            color: isSubmitted 
                                                ? Colors.blue.shade700 
                                                : _getInstallmentStatusColor(installmentStatus),
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],

              // Shipping Address
              _buildSectionHeader('Shipping Address', Icons.local_shipping),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: _buildAddressDisplay(_order!['shipping_address'] as Map?),
                ),
              ),

              const SizedBox(height: 24),

              // Actions
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ReturnRequestScreen(
                              orderId: widget.orderId,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.assignment_return),
                      label: const Text('Request Return/Refund'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).popUntil((route) => route.isFirst);
                      },
                      icon: const Icon(Icons.home),
                      label: const Text('Back to Home'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.brown.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: Colors.brown.shade700),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.brown.shade700,
          ),
        ),
      ],
    );
  }

  Widget _buildStatusRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 14),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _getStatusColor(value).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              value.toUpperCase(),
              style: TextStyle(
                color: _getStatusColor(value),
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, double amount, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isTotal ? 18 : 14,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            '₱${amount.toStringAsFixed(2)}',
            style: TextStyle(
              fontSize: isTotal ? 18 : 14,
              fontWeight: FontWeight.bold,
              color: isTotal ? Colors.brown.shade700 : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRowText(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddressDisplay(Map? address) {
    if (address == null) return const Text('No address provided');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          address['full_name'] ?? '',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          address['address_line1'] ?? address['address'] ?? '',
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey.shade700,
          ),
        ),
        if (address['address_line2'] != null && 
            address['address_line2'].toString().isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            address['address_line2'],
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade700,
            ),
          ),
        ],
        const SizedBox(height: 2),
        Text(
          '${address['city'] ?? ''}, ${address['state'] ?? ''} ${address['postal_code'] ?? ''}',
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey.shade700,
          ),
        ),
        Text(
          address['country'] ?? 'PH',
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey.shade700,
          ),
        ),
        if (address['phone'] != null || address['phone_number'] != null) ...[
          const SizedBox(height: 8),
          Text(
            'Phone: ${address['phone'] ?? address['phone_number'] ?? ''}',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade700,
            ),
          ),
        ],
      ],
    );
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return dateString;
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'submitted':
        return Colors.blue;
      case 'confirmed':
      case 'processing':
        return Colors.blue;
      case 'shipped':
      case 'in_transit':
        return Colors.purple;
      case 'delivered':
      case 'completed':
      case 'paid':
        return Colors.green;
      case 'cancelled':
      case 'failed':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Color _getInstallmentStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'submitted':
        return Colors.blue;
      case 'paid':
        return Colors.green;
      case 'overdue':
        return Colors.red;
      case 'cancelled':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  void _showFullScreenImage(String imageUrl) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            InteractiveViewer(
              minScale: 0.5,
              maxScale: 4.0,
              child: Center(
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: Colors.grey.shade900,
                    child: const Center(
                      child: Icon(
                        Icons.image_not_supported,
                        color: Colors.white,
                        size: 64,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

