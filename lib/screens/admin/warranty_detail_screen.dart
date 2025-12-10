import 'package:flutter/material.dart';
import '../../services/admin_warranty_service.dart';

class AdminWarrantyDetailScreen extends StatefulWidget {
  final String warrantyId;

  const AdminWarrantyDetailScreen({
    super.key,
    required this.warrantyId,
  });

  @override
  State<AdminWarrantyDetailScreen> createState() => _AdminWarrantyDetailScreenState();
}

class _AdminWarrantyDetailScreenState extends State<AdminWarrantyDetailScreen> {
  final _adminWarrantyService = AdminWarrantyService();
  Map<String, dynamic>? _warranty;
  bool _isLoading = true;
  bool _isUpdating = false;

  final _statusController = TextEditingController();
  final _coverageController = TextEditingController();
  final _termsController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadWarranty();
  }

  @override
  void dispose() {
    _statusController.dispose();
    _coverageController.dispose();
    _termsController.dispose();
    super.dispose();
  }

  Future<void> _loadWarranty() async {
    setState(() => _isLoading = true);
    try {
      final warranty = await _adminWarrantyService.getWarrantyById(widget.warrantyId);
      setState(() {
        _warranty = warranty;
        _statusController.text = warranty?['status'] ?? 'active';
        _coverageController.text = warranty?['coverage_description'] ?? '';
        _termsController.text = warranty?['terms_and_conditions'] ?? '';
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

  Future<void> _updateWarranty() async {
    if (_warranty == null) return;

    setState(() => _isUpdating = true);
    try {
      await _adminWarrantyService.updateWarranty(
        warrantyId: widget.warrantyId,
        status: _statusController.text,
        coverageDescription: _coverageController.text.isEmpty ? null : _coverageController.text,
        termsAndConditions: _termsController.text.isEmpty ? null : _termsController.text,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Warranty updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
        _loadWarranty();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating warranty: $e'),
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
    // Get customer from users table (warranties.customer_id references users.id)
    final customer = _warranty!['users'] as Map<String, dynamic>?;
    final status = _warranty!['status'] as String?;
    final warrantyEndDate = _warranty!['warranty_end_date'] as String?;
    final isExpired = status == 'expired' || 
                     (warrantyEndDate != null && 
                      DateTime.parse(warrantyEndDate).isBefore(DateTime.now()));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Warranty Details'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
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

            // Customer Information
            _buildSectionTitle('Customer Information'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildDetailRow(
                      'Customer Name',
                      customer?['full_name'] ?? 'Unknown',
                    ),
                    if (customer?['email'] != null) ...[
                      const Divider(),
                      _buildDetailRow(
                        'Email',
                        customer?['email'] ?? 'N/A',
                      ),
                    ],
                    if (customer?['phone_number'] != null) ...[
                      const Divider(),
                      _buildDetailRow(
                        'Phone',
                        customer?['phone_number'] ?? 'N/A',
                      ),
                    ],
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
                      _getWarrantyTypeLabel(_warranty!['warranty_type']),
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
                    if (_warranty!['terms_and_conditions'] != null) ...[
                      const Divider(),
                      _buildDetailRow(
                        'Terms & Conditions',
                        _warranty!['terms_and_conditions'],
                        isMultiline: true,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Edit Warranty Section
            _buildSectionTitle('Edit Warranty'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Status Dropdown
                    DropdownButtonFormField<String>(
                      value: _statusController.text,
                      decoration: const InputDecoration(
                        labelText: 'Status',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'active', child: Text('Active')),
                        DropdownMenuItem(value: 'expired', child: Text('Expired')),
                        DropdownMenuItem(value: 'voided', child: Text('Voided')),
                        DropdownMenuItem(value: 'cancelled', child: Text('Cancelled')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _statusController.text = value);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    // Coverage Description
                    TextField(
                      controller: _coverageController,
                      decoration: const InputDecoration(
                        labelText: 'Coverage Description',
                        border: OutlineInputBorder(),
                        hintText: 'What is covered under this warranty',
                      ),
                      maxLines: 3,
                    ),
                    const SizedBox(height: 16),
                    // Terms & Conditions
                    TextField(
                      controller: _termsController,
                      decoration: const InputDecoration(
                        labelText: 'Terms & Conditions',
                        border: OutlineInputBorder(),
                        hintText: 'Warranty terms and conditions',
                      ),
                      maxLines: 3,
                    ),
                    const SizedBox(height: 16),
                    // Update Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isUpdating ? null : _updateWarranty,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.brown.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        child: _isUpdating
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : const Text('Update Warranty'),
                      ),
                    ),
                  ],
                ),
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
            width: 140,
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

  String _getWarrantyTypeLabel(String? type) {
    switch (type) {
      case 'replacement':
        return '7-Day Replacement';
      case 'functional':
        return '30-Day Functional';
      case 'structural':
        return '6-Month Structural';
      case 'manufacturer':
        return '1-Year Manufacturer';
      default:
        return _capitalizeFirst(type ?? 'Standard');
    }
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

