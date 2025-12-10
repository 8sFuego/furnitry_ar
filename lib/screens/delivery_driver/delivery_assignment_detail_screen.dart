import 'package:flutter/material.dart';
import '../../services/delivery_service.dart';

class DeliveryAssignmentDetailScreen extends StatefulWidget {
  final String assignmentId;

  const DeliveryAssignmentDetailScreen({
    super.key,
    required this.assignmentId,
  });

  @override
  State<DeliveryAssignmentDetailScreen> createState() =>
      _DeliveryAssignmentDetailScreenState();
}

class _DeliveryAssignmentDetailScreenState
    extends State<DeliveryAssignmentDetailScreen> {
  final _deliveryService = DeliveryService();
  final TextEditingController _notesController = TextEditingController();

  Map<String, dynamic>? _assignment;
  bool _isLoading = true;
  bool _isUpdating = false;
  String? _error;
  String? _selectedNextStatus;

  @override
  void initState() {
    super.initState();
    _loadAssignment();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadAssignment() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final assignment =
          await _deliveryService.getAssignmentById(widget.assignmentId);
      if (mounted) {
        setState(() {
          _assignment = assignment;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  bool get _isWarrantyReturn {
    final warrantyClaimId = _assignment?['warranty_claim_id'];
    return warrantyClaimId != null;
  }

  String? get _orderType {
    final order = _assignment?['orders'] as Map<String, dynamic>?;
    return order?['order_type'] as String?;
  }

  String? get _currentStatus {
    return _assignment?['status'] as String?;
  }

  List<String> get _availableNextStatuses {
    final current = _currentStatus;
    if (current == null) return [];

    // If it's a warranty return, show "Return to Shop" option
    if (_isWarrantyReturn) {
      if (current == 'assigned' || current == 'picked_up') {
        return ['in_transit', 'out_for_delivery'];
      }
      if (current == 'in_transit' || current == 'out_for_delivery') {
        return ['delivered_back_to_shop'];
      }
      if (current == 'delivered_back_to_shop') {
        return ['completed'];
      }
    } else {
      // Regular or custom design order - deliver to customer
      if (current == 'assigned' || current == 'picked_up') {
        return ['in_transit', 'out_for_delivery'];
      }
      if (current == 'in_transit' || current == 'out_for_delivery') {
        return ['delivered'];
      }
      if (current == 'delivered') {
        return ['completed'];
      }
    }

    return [];
  }

  Future<void> _updateStatus() async {
    if (_selectedNextStatus == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a status')),
      );
      return;
    }

    setState(() => _isUpdating = true);

    try {
      final orderId = _assignment?['order_id'] as String?;
      if (orderId == null) {
        throw Exception('Order ID not found');
      }

      await _deliveryService.updateDeliveryStatus(
        orderId: orderId,
        nextStatus: _selectedNextStatus!,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Status updated to ${_getStatusLabel(_selectedNextStatus)}'),
          backgroundColor: Colors.green,
        ),
      );

      // Reload assignment to show updated status
      await _loadAssignment();
      setState(() {
        _selectedNextStatus = null;
        _notesController.clear();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update status: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  String _getStatusLabel(String? status) {
    switch (status) {
      case 'assigned':
        return 'Assigned';
      case 'picked_up':
        return 'Picked Up';
      case 'in_transit':
        return 'In Transit';
      case 'out_for_delivery':
        return 'Out for Delivery';
      case 'delivered':
        return 'Delivered';
      case 'delivered_back_to_shop':
        return 'Returned to Shop';
      case 'completed':
        return 'Completed';
      case 'failed':
        return 'Failed';
      case 'cancelled':
        return 'Cancelled';
      default:
        return status ?? 'Unknown';
    }
  }

  Color _getStatusColor(String? status) {
    switch (status) {
      case 'assigned':
        return Colors.blue;
      case 'picked_up':
      case 'in_transit':
        return Colors.orange;
      case 'out_for_delivery':
        return Colors.deepOrange;
      case 'delivered':
      case 'delivered_back_to_shop':
        return Colors.green;
      case 'completed':
        return Colors.teal;
      case 'failed':
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Delivery Details'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.error_outline,
                          size: 64, color: Colors.red.shade300),
                      const SizedBox(height: 16),
                      Text(
                        _error ?? 'Something went wrong',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 16),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: _loadAssignment,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : _assignment == null
                  ? const Center(child: Text('Assignment not found'))
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Order Info Card
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Order ${(_assignment?['orders'] as Map<String, dynamic>?)?['order_number'] ?? 'N/A'}',
                                              style: const TextStyle(
                                                fontSize: 20,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              (_assignment?['orders']
                                                          as Map<String,
                                                              dynamic>?)?['users']
                                                      ?['full_name'] ??
                                                  'Customer',
                                              style: TextStyle(
                                                fontSize: 16,
                                                color: Colors.grey.shade600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: _getStatusColor(_currentStatus)
                                              .withOpacity(0.1),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          _getStatusLabel(_currentStatus),
                                          style: TextStyle(
                                            color:
                                                _getStatusColor(_currentStatus),
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  if (_isWarrantyReturn) ...[
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.orange.shade50,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: Colors.orange.shade200,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(Icons.warning_amber_rounded,
                                              color: Colors.orange.shade700),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              'Warranty Return - Return to Shop',
                                              style: TextStyle(
                                                color: Colors.orange.shade900,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                  ] else ...[
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.blue.shade50,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: Colors.blue.shade200,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(Icons.local_shipping,
                                              color: Colors.blue.shade700),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              _orderType == 'custom_design'
                                                  ? 'Custom Design Order - Deliver to Customer'
                                                  : 'Regular Order - Deliver to Customer',
                                              style: TextStyle(
                                                color: Colors.blue.shade900,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                  ],
                                  Divider(color: Colors.grey.shade200),
                                  const SizedBox(height: 12),
                                  _buildInfoRow(
                                    Icons.location_on_outlined,
                                    _formatAddress(
                                      (_assignment?['orders']
                                              as Map<String, dynamic>?)?[
                                          'shipping_address'] as Map<String,
                                          dynamic>?,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  _buildInfoRow(
                                    Icons.phone_outlined,
                                    (_assignment?['orders']
                                            as Map<String, dynamic>?)?['users']
                                        ?['phone_number'] ??
                                    '—',
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Status Update Section
                          if (_availableNextStatuses.isNotEmpty) ...[
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Update Status',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    DropdownButtonFormField<String>(
                                      value: _selectedNextStatus,
                                      decoration: const InputDecoration(
                                        labelText: 'Next Status',
                                        border: OutlineInputBorder(),
                                      ),
                                      items: _availableNextStatuses
                                          .map((status) =>
                                              DropdownMenuItem<String>(
                                                value: status,
                                                child: Text(_getStatusLabel(
                                                    status)),
                                              ))
                                          .toList(),
                                      onChanged: (value) {
                                        setState(() {
                                          _selectedNextStatus = value;
                                        });
                                      },
                                    ),
                                    const SizedBox(height: 16),
                                    TextField(
                                      controller: _notesController,
                                      decoration: const InputDecoration(
                                        labelText: 'Delivery Notes (Optional)',
                                        border: OutlineInputBorder(),
                                        hintText:
                                            'Add any notes about the delivery...',
                                      ),
                                      maxLines: 3,
                                    ),
                                    const SizedBox(height: 16),
                                    SizedBox(
                                      width: double.infinity,
                                      child: ElevatedButton(
                                        onPressed: _isUpdating
                                            ? null
                                            : _updateStatus,
                                        style: ElevatedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 16),
                                          backgroundColor: _isWarrantyReturn
                                              ? Colors.orange
                                              : Colors.blue,
                                        ),
                                        child: _isUpdating
                                            ? const SizedBox(
                                                height: 20,
                                                width: 20,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  valueColor:
                                                      AlwaysStoppedAnimation<
                                                          Color>(Colors.white),
                                                ),
                                              )
                                            : Text(
                                                _isWarrantyReturn
                                                    ? 'Return to Shop'
                                                    : 'Update Delivery Status',
                                                style: const TextStyle(
                                                    fontSize: 16),
                                              ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
    );
  }

  Widget _buildInfoRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Colors.grey.shade600),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade700,
            ),
          ),
        ),
      ],
    );
  }
}
