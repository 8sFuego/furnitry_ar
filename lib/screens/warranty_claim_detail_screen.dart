import 'package:flutter/material.dart';
import '../services/warranty_service.dart';

class WarrantyClaimDetailScreen extends StatefulWidget {
  final String claimId;

  const WarrantyClaimDetailScreen({
    super.key,
    required this.claimId,
  });

  @override
  State<WarrantyClaimDetailScreen> createState() => _WarrantyClaimDetailScreenState();
}

class _WarrantyClaimDetailScreenState extends State<WarrantyClaimDetailScreen> {
  final _warrantyService = WarrantyService();
  Map<String, dynamic>? _claim;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadClaim();
  }

  Future<void> _loadClaim() async {
    setState(() => _isLoading = true);
    try {
      final claim = await _warrantyService.getWarrantyClaimById(widget.claimId);
      setState(() {
        _claim = claim;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading claim: $e')),
        );
      }
    }
  }

  Future<void> _confirmWarrantyReturn() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Warranty Return'),
        content: const Text(
          'Have you received the repaired/replaced item? '
          'Confirming will mark this warranty claim as resolved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _warrantyService.confirmWarrantyReturn(widget.claimId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Warranty return confirmed successfully'),
            backgroundColor: Colors.green,
          ),
        );
        _loadClaim(); // Reload to show updated status
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error confirming warranty return: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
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

  String _getClaimStatusLabel(String? status) {
    switch (status) {
      case 'submitted':
        return 'Submitted';
      case 'under_review':
        return 'Under Review';
      case 'approved':
        return 'Approved - Pickup Scheduled';
      case 'rejected':
        return 'Rejected';
      case 'in_progress':
        return 'In Repair/Replacement';
      case 'awaiting_customer_confirmation':
        return 'Delivered - Please Confirm';
      case 'resolved':
        return 'Resolved';
      case 'closed':
        return 'Closed';
      default:
        return 'Unknown';
    }
  }

  Color _getClaimStatusColor(String? status) {
    switch (status) {
      case 'submitted':
        return Colors.blue;
      case 'under_review':
        return Colors.orange;
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'in_progress':
        return Colors.purple;
      case 'awaiting_customer_confirmation':
        return Colors.amber;
      case 'resolved':
        return Colors.teal;
      case 'closed':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  IconData _getClaimStatusIcon(String? status) {
    switch (status) {
      case 'submitted':
        return Icons.send;
      case 'under_review':
        return Icons.visibility;
      case 'approved':
        return Icons.check_circle;
      case 'rejected':
        return Icons.cancel;
      case 'in_progress':
        return Icons.build;
      case 'awaiting_customer_confirmation':
        return Icons.notifications_active;
      case 'resolved':
        return Icons.verified;
      case 'closed':
        return Icons.close;
      default:
        return Icons.help_outline;
    }
  }

  String _getClaimTypeLabel(String? type) {
    switch (type) {
      case 'damage':
        return 'Damage';
      case 'defect':
        return 'Defect';
      case 'delivery_issue':
        return 'Delivery Issue';
      case 'other':
        return 'Other';
      default:
        return type ?? 'Unknown';
    }
  }

  String _getResolutionTypeLabel(String? type) {
    switch (type) {
      case 'repair':
        return 'Repair';
      case 'replacement':
        return 'Replacement';
      case 'refund':
        return 'Refund';
      case 'partial_refund':
        return 'Partial Refund';
      case 'denied':
        return 'Denied';
      default:
        return type ?? 'Unknown';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Warranty Claim Details'),
          backgroundColor: Colors.brown.shade700,
          foregroundColor: Colors.white,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_claim == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Warranty Claim Details'),
          backgroundColor: Colors.brown.shade700,
          foregroundColor: Colors.white,
        ),
        body: const Center(child: Text('Claim not found')),
      );
    }

    final order = _claim!['orders'] as Map<String, dynamic>?;
    final orderItem = _claim!['order_items'] as Map<String, dynamic>?;
    // Handle warranty data - could be a list or single object
    dynamic warrantyData = _claim!['warranties'];
    Map<String, dynamic>? warranty;
    if (warrantyData is List && warrantyData.isNotEmpty) {
      warranty = warrantyData.first as Map<String, dynamic>?;
    } else if (warrantyData is Map<String, dynamic>) {
      warranty = warrantyData;
    }
    final images = _claim!['images'] as List?;
    final status = _claim!['status'] as String?;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Warranty Claim Details'),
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
              color: _getClaimStatusColor(status).withOpacity(0.1),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      _getClaimStatusIcon(status),
                      color: _getClaimStatusColor(status),
                      size: 32,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _getClaimStatusLabel(status),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: _getClaimStatusColor(status),
                            ),
                          ),
                          if (_claim!['claim_number'] != null)
                            Text(
                              'Claim #${_claim!['claim_number']}',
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
                        color: _getClaimStatusColor(status).withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _getClaimStatusLabel(status),
                        style: TextStyle(
                          color: _getClaimStatusColor(status),
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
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
                      orderItem?['furniture_name'] ?? 'Unknown',
                    ),
                    const Divider(),
                    _buildDetailRow(
                      'Order Number',
                      order?['order_number'] ?? 'N/A',
                    ),
                    if (warranty?['warranty_type'] != null) ...[
                      const Divider(),
                      _buildDetailRow(
                        'Warranty Type',
                        _getWarrantyTypeLabel(warranty!['warranty_type']),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Claim Information
            _buildSectionTitle('Claim Information'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_claim!['claim_type'] != null)
                      _buildDetailRow(
                        'Claim Type',
                        _getClaimTypeLabel(_claim!['claim_type']),
                      ),
                    if (_claim!['claim_type'] != null) const Divider(),
                    if (_claim!['description'] != null) ...[
                      _buildDetailRow(
                        'Description',
                        _claim!['description'],
                        isMultiline: true,
                      ),
                      const Divider(),
                    ],
                    if (_claim!['created_at'] != null)
                      _buildDetailRow(
                        'Submitted',
                        _formatDate(_claim!['created_at']),
                      ),
                    if (_claim!['created_at'] != null) const Divider(),
                    if (_claim!['updated_at'] != null)
                      _buildDetailRow(
                        'Last Updated',
                        _formatDate(_claim!['updated_at']),
                      ),
                  ],
                ),
              ),
            ),

            // Images
            if (images != null && images.isNotEmpty) ...[
              const SizedBox(height: 24),
              _buildSectionTitle('Claim Images'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: images.length,
                    itemBuilder: (context, index) {
                      final imageUrl = images[index] as String?;
                      if (imageUrl == null) return const SizedBox();
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              color: Colors.grey.shade200,
                              child: const Icon(Icons.broken_image),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],

            // Resolution Information
            if (_claim!['resolution_type'] != null ||
                _claim!['resolution_notes'] != null ||
                _claim!['resolved_at'] != null) ...[
              const SizedBox(height: 24),
              _buildSectionTitle('Resolution Information'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_claim!['resolution_type'] != null)
                        _buildDetailRow(
                          'Resolution',
                          _getResolutionTypeLabel(_claim!['resolution_type']),
                        ),
                      if (_claim!['resolution_type'] != null) const Divider(),
                      if (_claim!['resolution_notes'] != null) ...[
                        _buildDetailRow(
                          'Resolution Notes',
                          _claim!['resolution_notes'],
                          isMultiline: true,
                        ),
                        const Divider(),
                      ],
                      if (_claim!['resolved_at'] != null)
                        _buildDetailRow(
                          'Resolved On',
                          _formatDate(_claim!['resolved_at']),
                        ),
                    ],
                  ),
                ),
              ),
            ],

            // Admin Notes (if available)
            if (_claim!['admin_notes'] != null) ...[
              const SizedBox(height: 24),
              _buildSectionTitle('Admin Notes'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    _claim!['admin_notes'],
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              ),
            ],

            // Customer Confirmation Button
            if (status == 'awaiting_customer_confirmation') ...[
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _confirmWarrantyReturn,
                  icon: const Icon(Icons.check_circle),
                  label: const Text('Confirm Warranty Return Delivery'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Please confirm that you have received the repaired/replaced item',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
                textAlign: TextAlign.center,
              ),
            ],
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
        return type ?? 'Standard';
    }
  }
}

