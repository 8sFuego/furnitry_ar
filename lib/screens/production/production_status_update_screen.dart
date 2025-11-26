import 'package:flutter/material.dart';

import '../../services/production_service.dart';

class ProductionStatusUpdateScreen extends StatefulWidget {
  const ProductionStatusUpdateScreen({super.key});

  @override
  State<ProductionStatusUpdateScreen> createState() => _ProductionStatusUpdateScreenState();
}

class _ProductionStatusUpdateScreenState extends State<ProductionStatusUpdateScreen> {
  final _productionService = ProductionService();
  final List<Map<String, String>> _statusOptions = const [
    {'value': 'waiting_for_production', 'label': 'Waiting for Production'},
    {'value': 'in_production', 'label': 'In Production'},
    {'value': 'waiting_for_qc', 'label': 'Waiting for QC'},
  ];

  List<Map<String, dynamic>> _orders = [];
  Map<String, dynamic>? _selectedOrder;
  String? _selectedOrderId;
  String? _selectedStatus;
  bool _isLoading = true;
  bool _isUpdating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final orders = await _productionService.getProductionOrders(
        productionStatus: _selectedStatus,
      );
      setState(() {
        _orders = orders;
        if (_selectedOrderId != null) {
          final matchedOrder = orders.firstWhere(
            (order) => _normalizeOrderId(order['id']) == _selectedOrderId,
            orElse: () => <String, dynamic>{},
          );
          _selectedOrder = matchedOrder.isEmpty ? null : matchedOrder;
          _selectedStatus = _selectedOrder?['status'] as String?;
        }
      });
    } catch (e) {
      setState(() => _error = 'Failed to load orders: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _onOrderChanged(String? orderId) {
    setState(() {
      _selectedOrderId = orderId;
      if (orderId == null) {
        _selectedOrder = null;
        _selectedStatus = null;
        return;
      }

      final matchedOrder = _orders.firstWhere(
        (order) => _normalizeOrderId(order['id']) == orderId,
        orElse: () => <String, dynamic>{},
      );
      _selectedOrder = matchedOrder.isEmpty ? null : matchedOrder;
      _selectedStatus = _selectedOrder?['status'] as String?;
    });
  }

  Future<void> _updateStatus(String newStatus) async {
    final orderId = _selectedOrder?['id']?.toString();
    if (orderId == null) {
      _showSnack('Please select an order first');
      return;
    }

    setState(() => _isUpdating = true);

    try {
      if (newStatus == 'in_production') {
        await _productionService.startProduction(orderId);
      } else if (newStatus == 'waiting_for_qc') {
        await _productionService.markProductionDone(orderId);
      } else {
        throw Exception('Status can only be set via admin approval.');
      }

      await _loadOrders();
      _showSnack('Status updated to ${_statusLabel(newStatus)}');
    } catch (e) {
      _showSnack('Failed to update status: $e');
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  void _handleSaveStatus() {
    final status = _selectedStatus;
    if (status == null || status.isEmpty) {
      _showSnack('Select a status first');
      return;
    }
    if (status == 'waiting_for_production') {
      _showSnack('Orders enter this state through admin approval.');
      return;
    }
    _updateStatus(status);
  }

  String _statusLabel(String? value) {
    if (value == null) return 'Pending';
    return _statusOptions.firstWhere(
      (option) => option['value'] == value,
      orElse: () => {'label': value},
    )['label']!;
  }

  String _orderLabel(Map<String, dynamic> order) {
    final orderNumber = order['order_number'] ?? 'N/A';
    final customer = order['users']?['full_name'] ?? 'Unknown';
    final status = _statusLabel(order['status'] as String?);
    return '$orderNumber • $customer • $status';
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Update Production Status'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh orders',
            onPressed: _isLoading ? null : _loadOrders,
          ),
        ],
      ),
      body: Container(
        color: const Color(0xFFF8FAFC),
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? _buildErrorState()
                : _orders.isEmpty
                    ? _buildEmptyState()
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildHeader(),
                            const SizedBox(height: 24),
                            _buildFormCard(),
                          ],
                        ),
                      ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Update Production Status',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.grey.shade900,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Select an order and move it through the production pipeline.',
          style: TextStyle(
            fontSize: 16,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  Widget _buildFormCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionTitle('Select Order'),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _selectedOrderId,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Choose an order',
              ),
              items: _orders
                  .map(
                    (order) => DropdownMenuItem<String>(
                      value: _normalizeOrderId(order['id']),
                      child: Text(_orderLabel(order)),
                    ),
                  )
                  .toList(),
              onChanged: _isUpdating ? null : _onOrderChanged,
            ),
            if (_selectedOrder != null) ...[
              const SizedBox(height: 16),
              _buildOrderSnapshot(),
            ],
            const SizedBox(height: 24),
            _buildSectionTitle('Production Status'),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _selectedStatus,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Select status',
              ),
              items: _statusOptions
                  .map(
                    (option) => DropdownMenuItem<String>(
                      value: option['value'],
                      child: Text(option['label']!),
                    ),
                  )
                  .toList(),
              onChanged: _isUpdating
                  ? null
                  : (value) {
                      setState(() => _selectedStatus = value);
                    },
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _isUpdating ? null : _handleSaveStatus,
              icon: _isUpdating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_isUpdating ? 'Updating...' : 'Apply Status Change'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor: Colors.orange.shade600,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderSnapshot() {
    final customer = _selectedOrder?['users']?['full_name'] ?? 'Unknown';
    final createdAt = _selectedOrder?['created_at'];
    final createdLabel = _formatDate(createdAt);
    final statusLabel = _statusLabel(_selectedOrder?['status'] as String?);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Customer: $customer',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text('Current Status: $statusLabel'),
          const SizedBox(height: 4),
          Text('Placed on: $createdLabel'),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: Colors.grey.shade900,
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.assignment_turned_in_outlined, size: 72, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'No production orders available.',
              style: TextStyle(fontSize: 18, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 8),
            const Text('Orders will show here once assigned to production.'),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 72, color: Colors.red.shade300),
            const SizedBox(height: 16),
            Text(
              _error ?? 'Something went wrong.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.grey.shade800),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadOrders,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(dynamic date) {
    if (date == null) return 'N/A';
    try {
      final dateTime = date is String ? DateTime.parse(date).toLocal() : (date as DateTime).toLocal();
      return '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')} '
          '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return date.toString();
    }
  }

  String? _normalizeOrderId(dynamic id) {
    if (id == null) return null;
    return id is String ? id : id.toString();
  }

}

