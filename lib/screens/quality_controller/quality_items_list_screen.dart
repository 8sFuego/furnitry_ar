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
  final Set<String> _ordersPackaging = {};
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
        allowedStatuses: const ['pending', 'in_progress', 'approved', 'failed'],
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
              DropdownMenuItem(value: 'approved', child: Text('Approved')),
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

    final grouped = _groupItemsByOrder(_items);

    return ListView.builder(
      padding: const EdgeInsets.all(24),
      itemCount: grouped.length,
      itemBuilder: (context, index) {
        final group = grouped[index];
        return _buildOrderCard(group);
      },
    );
  }

  List<_OrderGroup> _groupItemsByOrder(List<Map<String, dynamic>> items) {
    final Map<String, _OrderGroup> groups = {};
    for (final item in items) {
      final order = item['orders'] as Map<String, dynamic>?;
      final orderId = order?['id'] as String?;
      if (orderId == null) continue;

      groups.putIfAbsent(
        orderId,
        () => _OrderGroup(orderId: orderId, order: order ?? {}),
      );

      groups[orderId]!.items.add(item);
    }
    return groups.values.toList();
  }

  Widget _buildOrderCard(_OrderGroup group) {
    final order = group.order;
    final orderNumber = order['order_number'] ?? 'N/A';
    final customer = order['users']?['full_name'] ?? 'Customer';
    final orderStatus = order['status']?.toString();
    final canMarkReady =
        _canMarkReady(group.items) && orderStatus == 'waiting_for_qc';
    final isPackaging = _ordersPackaging.contains(group.orderId);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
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
                      const SizedBox(height: 2),
                      Text(
                        'Customer: $customer',
                        style: TextStyle(color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
                _buildStatusChip(orderStatus),
              ],
            ),
            const Divider(height: 24),
            ...group.items.map(_buildItemSummary),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: canMarkReady && !isPackaging
                  ? () => _handleMarkReady(group.orderId)
                  : null,
              icon: isPackaging
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.inventory_outlined),
              label: Text(
                canMarkReady
                    ? 'Mark as Packaged / Ready for Delivery'
                    : orderStatus == 'waiting_for_qc'
                        ? 'Awaiting QC Approval'
                        : 'Not Eligible',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    canMarkReady ? Colors.teal : Colors.grey.shade400,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.grey.shade300,
                disabledForegroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemSummary(Map<String, dynamic> item) {
    final orderItem = item['order_items'] as Map<String, dynamic>?;
    final furnitureName =
        orderItem?['furniture_name'] ?? orderItem?['furniture']?['name'] ?? 'Item';
    final quantity = (orderItem?['quantity'] as num?)?.toInt() ?? 0;
    final status = item['status'] as String?;
    final createdAt = item['created_at'];

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  furnitureName,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  'Quantity: $quantity • Assigned: ${_formatDate(createdAt)}',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
              ],
            ),
          ),
          _buildStatusChip(status),
        ],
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
      case 'approved':
        return Colors.green;
      case 'failed':
        return Colors.red;
      case 'waiting_for_qc':
        return Colors.deepPurple;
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
      case 'approved':
        return 'Approved';
      case 'failed':
        return 'Failed';
      case 'waiting_for_qc':
        return 'Waiting for QC';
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

  bool _canMarkReady(List<Map<String, dynamic>> items) {
    if (items.isEmpty) return false;
    return items.every((item) {
      final status = (item['status'] as String?)?.toLowerCase();
      return status == 'approved' || status == 'passed';
    });
  }

  Future<void> _handleMarkReady(String orderId) async {
    setState(() {
      _ordersPackaging.add(orderId);
    });

    try {
      await _qualityService.markOrderReadyForDelivery(orderId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order marked ready for delivery'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      await _loadItems();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to mark order ready: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _ordersPackaging.remove(orderId);
        });
      }
    }
  }
}

class _OrderGroup {
  _OrderGroup({
    required this.orderId,
    required this.order,
  });

  final String orderId;
  final Map<String, dynamic> order;
  final List<Map<String, dynamic>> items = [];
}
