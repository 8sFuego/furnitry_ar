import 'package:flutter/material.dart';

import '../../services/quality_controller_service.dart';

class QualityItemsListScreen extends StatefulWidget {
  const QualityItemsListScreen({super.key});

  @override
  State<QualityItemsListScreen> createState() => _QualityItemsListScreenState();
}

class _QualityItemsListScreenState extends State<QualityItemsListScreen> {
  final _qualityService = QualityControllerService();

  List<Map<String, dynamic>> _items = [];
  bool _isLoading = true;
  String? _selectedStatus;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  Future<void> _loadItems() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final items = await _qualityService.getQualityItems(
        status: _selectedStatus,
        allowedStatuses: const ['pending', 'in_progress', 'passed', 'failed'],
      );
      if (mounted) {
        setState(() {
          _items = items;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Failed to load items: $e');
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
        title: const Text('Items for Quality Check'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Container(
        color: const Color(0xFFF8FAFC),
        child: Column(
          children: [
            _buildFilters(),
            Expanded(child: _buildContent()),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return Container(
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
            'Items for Quality Check',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const Spacer(),
          DropdownButton<String>(
            value: _selectedStatus,
            hint: const Text('All Status'),
            items: const [
              DropdownMenuItem(value: null, child: Text('All Status')),
              DropdownMenuItem(value: 'pending', child: Text('Pending')),
              DropdownMenuItem(
                value: 'in_progress',
                child: Text('In Progress'),
              ),
              DropdownMenuItem(value: 'passed', child: Text('Passed')),
              DropdownMenuItem(value: 'failed', child: Text('Failed')),
            ],
            onChanged: (value) {
              setState(() => _selectedStatus = value);
              _loadItems();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 56, color: Colors.red.shade300),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _loadItems,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      );
    }

    if (_items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.checklist_outlined,
              size: 64,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 16),
            Text(
              'No items found',
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(24),
      itemCount: _items.length,
      itemBuilder: (context, index) {
        final item = _items[index];
        return _buildItemCard(item);
      },
    );
  }

  Widget _buildItemCard(Map<String, dynamic> item) {
    final orderItem = item['order_items'] as Map<String, dynamic>?;
    final order = item['orders'] as Map<String, dynamic>?;
    final furniture = orderItem?['furniture'] as Map<String, dynamic>?;
    final furnitureName =
        orderItem?['furniture_name'] ?? furniture?['name'] ?? 'Furniture Item';
    final orderNumber = order?['order_number'] ?? 'N/A';
    final customer = order?['users']?['full_name'] ?? 'Customer';
    final createdAt = item['created_at'];
    final quantity = (orderItem?['quantity'] as num?)?.toInt() ?? 0;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: _getStatusColor(item['status']).withOpacity(0.1),
          child: Icon(
            Icons.inventory_2_outlined,
            color: _getStatusColor(item['status']),
          ),
        ),
        title: Text(
          furnitureName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Order: $orderNumber'),
            Text('Customer: $customer'),
            Text('Quantity: $quantity'),
            if (createdAt != null) Text('Assigned: ${_formatDate(createdAt)}'),
            const SizedBox(height: 4),
            _buildStatusChip(item['status'] as String?),
          ],
        ),
        onTap: () {},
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
        return Colors.orange;
      case 'in_progress':
        return Colors.blue;
      case 'passed':
        return Colors.green;
      case 'failed':
        return Colors.red;
      case 'approved':
        return Colors.teal;
      default:
        return Colors.grey;
    }
  }

  String _getStatusLabel(String? status) {
    switch (status) {
      case 'pending':
        return 'Pending';
      case 'in_progress':
        return 'In Progress';
      case 'passed':
        return 'Passed';
      case 'failed':
        return 'Failed';
      case 'approved':
        return 'Approved';
      default:
        return 'Unknown';
    }
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'N/A';
    try {
      final dateTime = value is String
          ? DateTime.parse(value)
          : value as DateTime;
      return '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')}';
    } catch (_) {
      return value.toString();
    }
  }
}
