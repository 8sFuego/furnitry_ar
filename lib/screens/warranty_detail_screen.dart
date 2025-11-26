import 'package:flutter/material.dart';
import '../services/warranty_service.dart';
import 'warranty_claim_form_screen.dart';

class WarrantyDetailScreen extends StatefulWidget {
  final String warrantyId;

  const WarrantyDetailScreen({
    super.key,
    required this.warrantyId,
  });

  @override
  State<WarrantyDetailScreen> createState() => _WarrantyDetailScreenState();
}

class _WarrantyDetailScreenState extends State<WarrantyDetailScreen> {
  final _warrantyService = WarrantyService();
  Map<String, dynamic>? _warranty;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadWarranty();
  }

  Future<void> _loadWarranty() async {
    setState(() => _isLoading = true);
    try {
      final warranty = await _warrantyService.getWarrantyById(widget.warrantyId);
      setState(() {
        _warranty = warranty;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading warranty: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Warranty Details')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_warranty == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Warranty Details')),
        body: const Center(child: Text('Warranty not found')),
      );
    }

    final order = _warranty!['orders'] as Map<String, dynamic>?;
    final orderItem = _warranty!['order_items'] as Map<String, dynamic>?;
    final furniture = _warranty!['furniture'] as Map<String, dynamic>?;
    final status = _warranty!['status'] as String?;
    final warrantyEndDate = _warranty!['warranty_end_date'] as String?;
    final isExpired = status == 'expired' || 
                     (warrantyEndDate != null && 
                      DateTime.parse(warrantyEndDate).isBefore(DateTime.now()));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Warranty Details'),
        backgroundColor: Colors.brown.shade700,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status Card
            Card(
              color: isExpired ? Colors.red.shade50 : Colors.green.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      isExpired ? Icons.error_outline : Icons.verified_user,
                      color: isExpired ? Colors.red : Colors.green,
                      size: 32,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isExpired ? 'Warranty Expired' : 'Warranty Active',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: isExpired ? Colors.red : Colors.green,
                            ),
                          ),
                          if (warrantyEndDate != null)
                            Text(
                              'Valid until: ${_formatDate(warrantyEndDate)}',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 14,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Product Information
            _buildSectionTitle('Product Information'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildDetailRow(
                      'Product',
                      furniture?['name'] ?? orderItem?['furniture_name'] ?? 'Unknown',
                    ),
                    const Divider(),
                    _buildDetailRow(
                      'Order Number',
                      order?['order_number'] ?? 'N/A',
                    ),
                    const Divider(),
                    _buildDetailRow(
                      'Quantity',
                      '${orderItem?['quantity'] ?? 1}',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Warranty Information
            _buildSectionTitle('Warranty Information'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildDetailRow(
                      'Warranty Type',
                      _capitalizeFirst(_warranty!['warranty_type'] ?? 'standard'),
                    ),
                    const Divider(),
                    _buildDetailRow(
                      'Warranty Period',
                      '${_warranty!['warranty_period_months'] ?? 12} months',
                    ),
                    const Divider(),
                    if (_warranty!['warranty_start_date'] != null)
                      _buildDetailRow(
                        'Start Date',
                        _formatDate(_warranty!['warranty_start_date']),
                      ),
                    if (_warranty!['warranty_start_date'] != null)
                      const Divider(),
                    if (warrantyEndDate != null)
                      _buildDetailRow(
                        'End Date',
                        _formatDate(warrantyEndDate),
                      ),
                    if (_warranty!['coverage_description'] != null) ...[
                      const Divider(),
                      _buildDetailRow(
                        'Coverage',
                        _warranty!['coverage_description'],
                        isMultiline: true,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // File Claim Button
            if (status == 'active' && !isExpired)
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => WarrantyClaimFormScreen(
                        warrantyId: _warranty!['id'],
                        orderId: _warranty!['order_id'],
                        orderItemId: _warranty!['order_item_id'],
                      ),
                    ),
                  ).then((_) => _loadWarranty());
                },
                icon: const Icon(Icons.report_problem),
                label: const Text('File a Warranty Claim'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  minimumSize: const Size(double.infinity, 50),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isMultiline = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: isMultiline ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ],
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

