import 'package:flutter/material.dart';

import '../../services/quality_controller_service.dart';

class QualityApprovalScreen extends StatefulWidget {
  const QualityApprovalScreen({super.key});

  @override
  State<QualityApprovalScreen> createState() => _QualityApprovalScreenState();
}

class _QualityApprovalScreenState extends State<QualityApprovalScreen> {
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
      final allowedStatuses = _selectedStatus == null
          ? ['passed', 'approved']
          : [_selectedStatus!];
      final items = await _qualityService.getQualityItems(
        allowedStatuses: allowedStatuses,
        status: _selectedStatus,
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

  Future<void> _approveForPackaging(String itemId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Approve for Packaging'),
        content: const Text(
          'Are you sure you want to approve this item for packaging?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await _qualityService.approveForPackaging(itemId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Item approved for packaging')),
        );
      }
      await _loadItems();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to approve item: $e')));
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
        title: const Text('Approve Items for Packaging'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Container(
        color: const Color(0xFFF8FAFC),
        child: Column(
          children: [
            _buildHeader(),
            Expanded(child: _buildContent()),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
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
            'Approve Items for Packaging',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const Spacer(),
          DropdownButton<String>(
            value: _selectedStatus,
            hint: const Text('All Status'),
            items: const [
              DropdownMenuItem(value: null, child: Text('All Status')),
              DropdownMenuItem(value: 'passed', child: Text('Passed')),
              DropdownMenuItem(value: 'approved', child: Text('Approved')),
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
              Icons.approval_outlined,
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
    final customer = order?['users'] as Map<String, dynamic>?;
    final furnitureName =
        orderItem?['furniture_name'] ??
        orderItem?['furniture']?['name'] ??
        'Furniture Item';
    final orderNumber = order?['order_number'] ?? 'N/A';
    final customerName = customer?['full_name'] ?? 'Customer';
    final checkedDate = item['check_date'];
    // Get status and normalize for comparison
    final rawStatus = item['status'] as String? ?? 'passed';
    final status = rawStatus.toLowerCase();
    final quantity = (orderItem?['quantity'] as num?)?.toInt() ?? 1;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: _isItemApproved(status)
                      ? Colors.teal.withOpacity(0.1) 
                      : Colors.green.withOpacity(0.1),
                  child: Icon(
                    _isItemApproved(status)
                        ? Icons.verified
                        : Icons.check_circle_outline,
                    color: _isItemApproved(status) 
                        ? Colors.teal.shade700 
                        : Colors.green.shade700,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        furnitureName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.receipt_long_outlined,
                            size: 14,
                            color: Colors.grey.shade600,
                        ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                        'Order: $orderNumber',
                        style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w500,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                            Icons.person_outline,
                            size: 14,
                          color: Colors.grey.shade600,
                        ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Customer: $customerName',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade700,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _isItemApproved(status)
                        ? Colors.teal 
                        : Colors.green
                        .withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _isItemApproved(status)
                          ? Colors.teal.shade300 
                          : Colors.green.shade300,
                      width: 1,
                    ),
                  ),
                  child: Text(
                    _isItemApproved(status) 
                        ? 'APPROVED' 
                        : 'PASSED',
                    style: TextStyle(
                      color: _isItemApproved(status) 
                          ? Colors.teal.shade800 
                          : Colors.green.shade800,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
              children: [
                Icon(
                    Icons.inventory_2_outlined,
                  size: 16,
                    color: Colors.grey.shade600,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Quantity: $quantity',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Spacer(),
                  if (checkedDate != null) ...[
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 14,
                  color: Colors.grey.shade600,
                ),
                const SizedBox(width: 4),
                Text(
                      'Checked: ${_formatDate(checkedDate)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                ),
              ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Only show approve button if item is NOT already approved
            if (!_isItemApproved(status))
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _approveForPackaging(item['id'] as String),
                  icon: const Icon(Icons.approval, size: 20),
                  label: const Text('Approve for Packaging'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade600,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 0,
                  ),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.teal.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.teal.shade200,
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.teal.shade600, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'This item is ready for packaging.',
                        style: TextStyle(
                          color: Colors.teal.shade800,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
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

  /// Check if item is already approved (handles both old and new workflow statuses)
  bool _isItemApproved(String status) {
    final normalizedStatus = status.toLowerCase();
    return normalizedStatus == 'approved' || 
           normalizedStatus == 'qc_approved' || 
           normalizedStatus == 'ready_to_ship';
  }
}
