import 'package:flutter/material.dart';
import '../../services/admin_shipping_service.dart';

class ShippingManagementScreen extends StatefulWidget {
  const ShippingManagementScreen({super.key});

  @override
  State<ShippingManagementScreen> createState() => _ShippingManagementScreenState();
}

class _ShippingManagementScreenState extends State<ShippingManagementScreen> {
  final _adminShippingService = AdminShippingService();
  List<Map<String, dynamic>> _shipping = [];
  Map<String, dynamic>? _stats;
  bool _isLoading = true;
  String? _selectedStatus;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final shipping = await _adminShippingService.getAllShipping(
        status: _selectedStatus,
      );
      final stats = await _adminShippingService.getShippingStats();
      setState(() {
        _shipping = shipping;
        _stats = stats;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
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
        title: const Text('Shipping Management'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Container(
        color: const Color(0xFFF8FAFC),
        child: Column(
          children: [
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
                    'Shipping Management',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  DropdownButton<String>(
                    value: _selectedStatus,
                    hint: const Text('All Status'),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('All Status')),
                      DropdownMenuItem(value: 'pending', child: Text('Pending')),
                      DropdownMenuItem(value: 'preparing', child: Text('Preparing')),
                      DropdownMenuItem(value: 'shipped', child: Text('Shipped')),
                      DropdownMenuItem(value: 'in_transit', child: Text('In Transit')),
                      DropdownMenuItem(value: 'out_for_delivery', child: Text('Out for Delivery')),
                      DropdownMenuItem(value: 'delivered', child: Text('Delivered')),
                      DropdownMenuItem(value: 'completed', child: Text('Completed')),
                      DropdownMenuItem(value: 'failed', child: Text('Failed')),
                    ],
                    onChanged: (value) {
                      setState(() => _selectedStatus = value);
                      _loadData();
                    },
                  ),
                ],
              ),
            ),
            if (_stats != null)
              Container(
                padding: const EdgeInsets.all(24),
                child: Row(
                  children: [
                    _buildStatCard('Total', '${_stats!['total'] ?? 0}', Colors.blue),
                    const SizedBox(width: 16),
                    _buildStatCard('Pending', '${_stats!['pending'] ?? 0}', Colors.orange),
                    const SizedBox(width: 16),
                    _buildStatCard('Shipped', '${_stats!['shipped'] ?? 0}', Colors.teal),
                    const SizedBox(width: 16),
                    _buildStatCard('Delivered', '${_stats!['delivered'] ?? 0}', Colors.green),
                  ],
                ),
              ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _shipping.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.local_shipping_outlined, size: 64, color: Colors.grey.shade400),
                              const SizedBox(height: 16),
                              Text('No shipping records found', style: TextStyle(color: Colors.grey.shade600)),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(24),
                          itemCount: _shipping.length,
                          itemBuilder: (context, index) {
                            final ship = _shipping[index];
                            final status = ship['status'] as String?;
                            final orderNumber = ship['orders']?['order_number'] ?? ship['order_number'] ?? 'Unknown';
                            final customerName = ship['orders']?['users']?['full_name'] ?? 'Unknown';
                            final trackingNumber = ship['tracking_number'] ?? 'N/A';
                            
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: ListTile(
                                title: Text('Order #$orderNumber', style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: Text('Customer: $customerName\nTracking: $trackingNumber'),
                                trailing: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(status).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: _getStatusColor(status).withOpacity(0.3),
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    _getStatusLabel(status),
                                    style: TextStyle(
                                      color: _getStatusColor(status),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                onTap: () {
                                  // TODO: Show shipping details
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

  Widget _buildStatCard(String title, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 4),
            Text(title, style: TextStyle(fontSize: 14, color: Colors.grey.shade600)),
          ],
        ),
      ),
    );
  }

  String _getStatusLabel(String? status) {
    if (status == null) return 'Unknown';
    
    switch (status) {
      case 'assigned':
        return 'Assigned';
      case 'pending':
        return 'Pending';
      case 'preparing':
        return 'Preparing';
      case 'picked_up':
        return 'Picked Up';
      case 'shipped':
        return 'Shipped';
      case 'in_transit':
        return 'In Transit';
      case 'out_for_delivery':
        return 'Out for Delivery';
      case 'delivered':
        return 'Delivered';
      case 'completed':
        return 'Completed';
      case 'failed':
        return 'Failed';
      case 'cancelled':
        return 'Cancelled';
      default:
        return 'Unknown';
    }
  }

  Color _getStatusColor(String? status) {
    if (status == null) return Colors.grey;
    
    switch (status) {
      case 'assigned':
      case 'pending':
        return Colors.orange;
      case 'preparing':
        return Colors.blue;
      case 'picked_up':
      case 'shipped':
      case 'in_transit':
      case 'out_for_delivery':
        return Colors.teal;
      case 'delivered':
      case 'completed':
        return Colors.green;
      case 'failed':
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}

