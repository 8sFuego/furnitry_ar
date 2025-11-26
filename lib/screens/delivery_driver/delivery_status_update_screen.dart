import 'package:flutter/material.dart';

import '../../services/delivery_service.dart';

class DeliveryStatusUpdateScreen extends StatefulWidget {
  const DeliveryStatusUpdateScreen({super.key});

  @override
  State<DeliveryStatusUpdateScreen> createState() =>
      _DeliveryStatusUpdateScreenState();
}

class _DeliveryStatusUpdateScreenState
    extends State<DeliveryStatusUpdateScreen> {
  final _deliveryService = DeliveryService();
  final TextEditingController _notesController = TextEditingController();

  List<Map<String, dynamic>> _assignments = [];
  String? _selectedAssignmentId;
  String? _selectedNextStatus;
  bool _isLoading = true;
  bool _isUpdating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAssignments();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadAssignments() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final assignments = await _deliveryService.getAssignments();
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

  Future<void> _updateStatus() async {
    if (_selectedAssignmentId == null || _selectedNextStatus == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a delivery and next status')),
      );
      return;
    }

    setState(() => _isUpdating = true);
    try {
      await _deliveryService.updateDeliveryStatus(
        orderId: _selectedAssignmentId!,
        nextStatus: _selectedNextStatus!,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Delivery updated to ${_statusLabel(_selectedNextStatus)}',
          ),
        ),
      );

      setState(() {
        _selectedAssignmentId = null;
        _selectedNextStatus = null;
        _notesController.clear();
      });
      await _loadAssignments();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update status: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  Map<String, dynamic>? get _selectedAssignment {
    if (_selectedAssignmentId == null) return null;
    final match = _assignments.firstWhere(
      (assignment) =>
          assignment['order_id']?.toString() == _selectedAssignmentId,
      orElse: () => <String, dynamic>{},
    );
    return match.isEmpty ? null : match;
  }

  String? get _currentOrderStatus {
    final order = _selectedAssignment?['orders'] as Map<String, dynamic>?;
    return order?['status'] as String?;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Update Delivery Status'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Container(
        color: const Color(0xFFF8FAFC),
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? _buildError()
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Update Delivery Status',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Mark orders as out for delivery, delivered, or completed.',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 32),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildAssignmentSelector(),
                                const SizedBox(height: 24),
                                _buildStatusSelector(),
                                const SizedBox(height: 24),
                                _buildNotesField(),
                                const SizedBox(height: 32),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton(
                                    onPressed:
                                        _isUpdating ? null : _updateStatus,
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      backgroundColor: Colors.blue.shade600,
                                      foregroundColor: Colors.white,
                                    ),
                                    child: Text(
                                      _isUpdating
                                          ? 'Updating...'
                                          : 'Update Status',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _buildAssignmentSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Select Delivery Assignment',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade900,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _selectedAssignmentId,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: 'Choose a delivery',
          ),
          items: _assignments.map<DropdownMenuItem<String>>((assignment) {
            final order = assignment['orders'] as Map<String, dynamic>? ?? {};
            final orderNumber = order['order_number'] ?? 'Order';
            final status = order['status'] as String?;
            final label = '$orderNumber • ${_statusLabel(status)}';
            return DropdownMenuItem<String>(
              value: assignment['order_id']?.toString(),
              child: Text(label),
            );
          }).toList(),
          onChanged: (value) {
            setState(() {
              _selectedAssignmentId = value;
              final available =
                  _deliveryService.allowedNextStatuses(_currentOrderStatus);
              _selectedNextStatus =
                  available.contains(_selectedNextStatus)
                      ? _selectedNextStatus
                      : (available.isNotEmpty ? available.first : null);
            });
          },
        ),
        if (_selectedAssignment != null) ...[
          const SizedBox(height: 12),
          _buildAssignmentSummary(_selectedAssignment!),
        ],
      ],
    );
  }

  Widget _buildAssignmentSummary(Map<String, dynamic> assignment) {
    final order = assignment['orders'] as Map<String, dynamic>?;
    final customer = order?['users']?['full_name'] ?? 'Customer';
    final address = order?['shipping_address'] as Map<String, dynamic>?;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            customer.toString(),
            style: const TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _formatAddress(address),
            style: TextStyle(
              color: Colors.grey.shade700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Current status: ${_statusLabel(_currentOrderStatus)}',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusSelector() {
    final available =
        _deliveryService.allowedNextStatuses(_currentOrderStatus);
    final isDisabled = available.isEmpty || _selectedAssignmentId == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Delivery Status',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade900,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: available.contains(_selectedNextStatus)
              ? _selectedNextStatus
              : null,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: 'Select next status',
          ),
          items: available
              .map(
                (status) => DropdownMenuItem<String>(
                  value: status,
                  child: Text(_statusLabel(status)),
                ),
              )
              .toList(),
          onChanged: isDisabled
              ? null
              : (value) {
                  setState(() => _selectedNextStatus = value);
                },
        ),
        if (isDisabled)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _selectedAssignmentId == null
                  ? 'Select an assignment to continue.'
                  : 'This delivery is already completed.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildNotesField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Notes (Optional)',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade900,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _notesController,
          maxLines: 4,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText:
                'Add any notes or comments about this delivery update...',
          ),
        ),
      ],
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

  String _statusLabel(String? status) {
    switch (status) {
      case 'ready_for_delivery':
        return 'Ready for Delivery';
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
    if (data == null) return 'Address unavailable';
    final parts = [
      data['street'],
      data['barangay'],
      data['city'],
      data['province'],
      data['postal_code'],
    ].whereType<String>().where((p) => p.trim().isNotEmpty).toList();
    if (parts.isEmpty) return 'Address unavailable';
    return parts.join(', ');
  }
}

