import 'package:flutter/material.dart';
import '../services/warranty_service.dart';
import 'warranty_detail_screen.dart';
import 'warranty_claim_form_screen.dart';

class WarrantiesListScreen extends StatefulWidget {
  const WarrantiesListScreen({super.key});

  @override
  State<WarrantiesListScreen> createState() => _WarrantiesListScreenState();
}

class _WarrantiesListScreenState extends State<WarrantiesListScreen> {
  final _warrantyService = WarrantyService();
  List<Map<String, dynamic>> _warranties = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadWarranties();
  }

  Future<void> _loadWarranties() async {
    setState(() => _isLoading = true);
    try {
      final warranties = await _warrantyService.getCustomerWarranties();
      setState(() {
        _warranties = warranties;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading warranties: $e')),
        );
      }
    }
  }

  String _getStatusLabel(String? status) {
    switch (status) {
      case 'active':
        return 'Active';
      case 'expired':
        return 'Expired';
      case 'voided':
        return 'Voided';
      case 'cancelled':
        return 'Cancelled';
      default:
        return 'Unknown';
    }
  }

  Color _getStatusColor(String? status) {
    switch (status) {
      case 'active':
        return Colors.green;
      case 'expired':
        return Colors.grey;
      case 'voided':
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Warranties'),
        backgroundColor: Colors.brown.shade700,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _warranties.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.verified_user_outlined, size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 16),
                      Text('No warranties found', style: TextStyle(color: Colors.grey.shade600)),
                      const SizedBox(height: 8),
                      Text(
                        'Warranties are automatically created when you receive your order',
                        style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadWarranties,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _warranties.length,
                    itemBuilder: (context, index) {
                      final warranty = _warranties[index];
                      final order = warranty['orders'] as Map<String, dynamic>?;
                      final orderItem = warranty['order_items'] as Map<String, dynamic>?;
                      final furniture = warranty['furniture'] as Map<String, dynamic>?;
                      
                      final furnitureName = furniture?['name'] ?? 
                                          orderItem?['furniture_name'] ?? 
                                          'Unknown Product';
                      final orderNumber = order?['order_number'] ?? 'N/A';
                      final warrantyEndDate = warranty['warranty_end_date'] as String?;
                      final status = warranty['status'] as String?;
                      final isExpired = status == 'expired' || 
                                       (warrantyEndDate != null && 
                                        DateTime.parse(warrantyEndDate).isBefore(DateTime.now()));

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => WarrantyDetailScreen(
                                  warrantyId: warranty['id'],
                                ),
                              ),
                            ).then((_) => _loadWarranties());
                          },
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
                                            furnitureName,
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Order #$orderNumber',
                                            style: TextStyle(
                                              color: Colors.grey.shade600,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _getStatusColor(status).withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(12),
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
                                  ],
                                ),
                                const SizedBox(height: 12),
                                if (warrantyEndDate != null) ...[
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.calendar_today,
                                        size: 16,
                                        color: isExpired ? Colors.red : Colors.green,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        isExpired
                                            ? 'Expired: ${_formatDate(warrantyEndDate)}'
                                            : 'Valid until: ${_formatDate(warrantyEndDate)}',
                                        style: TextStyle(
                                          color: isExpired ? Colors.red : Colors.grey.shade700,
                                          fontSize: 13,
                                          fontWeight: isExpired ? FontWeight.w600 : FontWeight.normal,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                ],
                                if (warranty['warranty_type'] != null) ...[
                                  Row(
                                    children: [
                                      Icon(Icons.shield, size: 16, color: Colors.blue.shade700),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Type: ${_capitalizeFirst(warranty['warranty_type'])}',
                                        style: TextStyle(
                                          color: Colors.grey.shade700,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                ],
                                if (status == 'active' && !isExpired)
                                  ElevatedButton.icon(
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => WarrantyClaimFormScreen(
                                            warrantyId: warranty['id'],
                                            orderId: warranty['order_id'],
                                            orderItemId: warranty['order_item_id'],
                                          ),
                                        ),
                                      ).then((_) => _loadWarranties());
                                    },
                                    icon: const Icon(Icons.report_problem, size: 18),
                                    label: const Text('File a Claim'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.orange,
                                      foregroundColor: Colors.white,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateString;
    }
  }

  String _capitalizeFirst(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }
}

