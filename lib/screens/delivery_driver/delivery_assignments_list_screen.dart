import 'package:flutter/material.dart';

import '../../services/delivery_service.dart';
import 'delivery_assignment_detail_screen.dart';

class DeliveryAssignmentsListScreen extends StatefulWidget {
  const DeliveryAssignmentsListScreen({super.key});

  @override
  State<DeliveryAssignmentsListScreen> createState() =>
      _DeliveryAssignmentsListScreenState();
}

class _DeliveryAssignmentsListScreenState
    extends State<DeliveryAssignmentsListScreen> {
  final _deliveryService = DeliveryService();

  List<Map<String, dynamic>> _assignments = [];
  bool _isLoading = true;
  String? _selectedStatus;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAssignments();
  }

  Future<void> _loadAssignments() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final assignments =
          await _deliveryService.getAssignments(status: _selectedStatus);
      if (mounted) {
        setState(() => _assignments = assignments);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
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
        title: const Text('Assigned Deliveries'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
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
                  Expanded(
                    child: const Text(
                      'Assigned Deliveries',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DropdownButton<String?>(
                    value: _selectedStatus,
                    hint: const Text('All Status'),
                    items: const [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text('All Status'),
                      ),
                      DropdownMenuItem<String?>(
                        value: 'ready_for_delivery',
                        child: Text('Ready for Delivery'),
                      ),
                      DropdownMenuItem<String?>(
                        value: 'out_for_delivery',
                        child: Text('Out for Delivery'),
                      ),
                      DropdownMenuItem<String?>(
                        value: 'delivered',
                        child: Text('Delivered'),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() => _selectedStatus = value);
                      _loadAssignments();
                    },
                  ),
                ],
              ),
            ),

            // Assignments List
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? _buildError()
                      : _assignments.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.delivery_dining_outlined,
                                    size: 64,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'No deliveries found for this status',
                                    style: TextStyle(color: Colors.grey.shade600),
                                  ),
                                ],
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _loadAssignments,
                              child: ListView.builder(
                                padding: const EdgeInsets.all(24),
                                physics:
                                    const AlwaysScrollableScrollPhysics(),
                                itemCount: _assignments.length,
                                itemBuilder: (context, index) {
                                  final assignment = _assignments[index];
                                  return _buildAssignmentCard(assignment);
                                },
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 56, color: Colors.red.shade300),
          const SizedBox(height: 12),
          Text(
            _error ?? 'Something went wrong',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _loadAssignments,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }

  Widget _buildAssignmentCard(Map<String, dynamic> assignment) {
    final order = assignment['orders'] as Map<String, dynamic>?;
    final orderStatus = order?['status'] as String?;
    final orderNumber = order?['order_number'] ?? 'N/A';
    final customer = order?['users']?['full_name']?.toString() ?? 'Customer';
    final phone = order?['users']?['phone_number']?.toString() ??
        order?['users']?['phone']?.toString() ??
        '—';
    final shipping =
        assignment['shipping'] as Map<String, dynamic>?;
    final address = _formatAddress(
      (order?['shipping_address'] as Map<String, dynamic>?) ??
          (shipping?['shipping_address'] as Map<String, dynamic>?),
    );
    final deliveryDate = _formatDate(assignment['delivery_date']);
    final deliveryTime = assignment['delivery_time_slot']?.toString() ?? '';
    final driver = assignment['users'] as Map<String, dynamic>?;
    final driverName = driver?['full_name']?.toString() ?? 'Not assigned';

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: () {
          final assignmentId = assignment['id'] as String?;
          if (assignmentId != null) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => DeliveryAssignmentDetailScreen(
                  assignmentId: assignmentId,
                ),
              ),
            ).then((_) => _loadAssignments());
          }
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: _getStatusColor(orderStatus).withOpacity(0.12),
                  child: Icon(
                    Icons.local_shipping_outlined,
                    color: _getStatusColor(orderStatus),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Order $orderNumber',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        customer,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                _buildStatusChip(orderStatus),
              ],
            ),
            const SizedBox(height: 12),
            Divider(color: Colors.grey.shade200),
            const SizedBox(height: 12),
            // Driver assignment info
            if (driverName != 'Not assigned') ...[
              Row(
                children: [
                  Icon(Icons.person_outline,
                      size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 4),
                  Text(
                    'Driver: $driverName',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            // Delivery details
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.location_on_outlined,
                    size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    address,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.phone_outlined,
                    size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text(
                  phone,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(width: 16),
                Icon(Icons.calendar_today_outlined,
                    size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text(
                  deliveryDate,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade700,
                  ),
                ),
                if (deliveryTime.isNotEmpty) ...[
                  const SizedBox(width: 16),
                  Icon(Icons.access_time,
                      size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 4),
                  Text(
                    deliveryTime,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ],
            ),
            // Order items summary
            if (order?['order_items'] != null) ...[
              const SizedBox(height: 8),
              Divider(color: Colors.grey.shade200),
              const SizedBox(height: 4),
              Text(
                'Items to deliver:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 4),
              ...((order?['order_items'] as List?) ?? []).take(3).map((item) {
                final itemName = item['furniture_name'] ?? 'Unknown';
                final quantity = item['quantity'] ?? 1;
                return Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    '• $itemName x$quantity',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                );
              }),
              if (((order?['order_items'] as List?)?.length ?? 0) > 3)
                Text(
                  '... and ${((order?['order_items'] as List?)?.length ?? 0) - 3} more',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade500,
                    fontStyle: FontStyle.italic,
                  ),
                ),
            ],
          ],
        ),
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
      case 'ready_for_delivery':
        return Colors.blue;
      case 'out_for_delivery':
        return Colors.orange;
      case 'delivered':
        return Colors.green;
      case 'completed':
        return Colors.teal;
      default:
        return Colors.grey;
    }
  }

  String _getStatusLabel(String? status) {
    switch (status) {
      case 'ready_for_delivery':
        return 'Ready';
      case 'out_for_delivery':
        return 'Out for Delivery';
      case 'delivered':
        return 'Delivered';
      case 'completed':
        return 'Completed';
      default:
        return 'Unknown';
    }
  }

  String _formatAddress(Map<String, dynamic>? data) {
    if (data == null || data.isEmpty) return 'Address unavailable';
    final parts = [
      data['street'],
      data['barangay'],
      data['city'],
      data['province'],
      data['postal_code'],
    ].whereType<String>().where((part) => part.trim().isNotEmpty).toList();
    if (parts.isEmpty) return 'Address unavailable';
    return parts.join(', ');
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'TBD';
    try {
      final dateTime =
          value is DateTime ? value : DateTime.parse(value.toString());
      return '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')}';
    } catch (_) {
      return value.toString();
    }
  }
}
