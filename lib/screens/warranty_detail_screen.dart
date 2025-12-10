import 'package:flutter/material.dart';
import '../services/warranty_service.dart';
import 'warranty_claim_form_screen.dart';
import 'warranty_claim_detail_screen.dart';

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

    // Get existing warranty claims
    final claimsRaw = _warranty!['warranty_claims'] as List<dynamic>? ?? [];
    final claims = claimsRaw.map((c) => c as Map<String, dynamic>).toList();
    claims.sort((a, b) {
      final dateA = a['created_at'] as String? ?? '';
      final dateB = b['created_at'] as String? ?? '';
      return dateB.compareTo(dateA); // Descending order (newest first)
    });
    final existingClaim = claims.isNotEmpty ? claims.first : null;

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

            // Existing Claim Details or File Claim Button
            if (existingClaim != null) ...[
              // Show existing claim details
              _buildSectionTitle('Warranty Claim Details'),
              Card(
                color: _getClaimStatusColor(existingClaim['status']).withOpacity(0.05),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Claim Status Header
                      Row(
                        children: [
                          Icon(
                            _getClaimStatusIcon(existingClaim['status']),
                            color: _getClaimStatusColor(existingClaim['status']),
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _getClaimStatusLabel(existingClaim['status']),
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: _getClaimStatusColor(existingClaim['status']),
                                  ),
                                ),
                                if (existingClaim['claim_number'] != null)
                                  Text(
                                    'Claim #${existingClaim['claim_number']}',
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
                              color: _getClaimStatusColor(existingClaim['status']).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _getClaimStatusLabel(existingClaim['status']),
                              style: TextStyle(
                                color: _getClaimStatusColor(existingClaim['status']),
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 16),
                      
                      // Claim Details
                      if (existingClaim['claim_type'] != null)
                        _buildDetailRow(
                          'Claim Type',
                          _getClaimTypeLabel(existingClaim['claim_type']),
                        ),
                      if (existingClaim['claim_type'] != null) const Divider(),
                      if (existingClaim['description'] != null) ...[
                        _buildDetailRow(
                          'Description',
                          existingClaim['description'],
                          isMultiline: true,
                        ),
                        const Divider(),
                      ],
                      if (existingClaim['created_at'] != null)
                        _buildDetailRow(
                          'Submitted',
                          _formatDate(existingClaim['created_at']),
                        ),
                      if (existingClaim['created_at'] != null) const Divider(),
                      if (existingClaim['updated_at'] != null)
                        _buildDetailRow(
                          'Last Updated',
                          _formatDate(existingClaim['updated_at']),
                        ),
                      if (existingClaim['resolution_type'] != null) ...[
                        const Divider(),
                        _buildDetailRow(
                          'Resolution',
                          _getResolutionTypeLabel(existingClaim['resolution_type']),
                        ),
                      ],
                      if (existingClaim['resolution_notes'] != null) ...[
                        const Divider(),
                        _buildDetailRow(
                          'Resolution Notes',
                          existingClaim['resolution_notes'],
                          isMultiline: true,
                        ),
                      ],
                      if (existingClaim['admin_notes'] != null) ...[
                        const Divider(),
                        _buildDetailRow(
                          'Admin Notes',
                          existingClaim['admin_notes'],
                          isMultiline: true,
                        ),
                      ],
                      if (existingClaim['resolved_at'] != null) ...[
                        const Divider(),
                        _buildDetailRow(
                          'Resolved On',
                          _formatDate(existingClaim['resolved_at']),
                        ),
                      ],
                      if (existingClaim['customer_confirmed_at'] != null) ...[
                        const Divider(),
                        _buildDetailRow(
                          'Confirmed On',
                          _formatDate(existingClaim['customer_confirmed_at']),
                        ),
                      ],
                      
                      // View Full Claim Details Button
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => WarrantyClaimDetailScreen(
                                  claimId: existingClaim['id'] as String,
                                ),
                              ),
                            ).then((_) => _loadWarranty());
                          },
                          icon: const Icon(Icons.visibility),
                          label: const Text('View Full Claim Details'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.brown.shade700,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),
                      
                      // Customer Confirmation Button (if awaiting confirmation)
                      if (existingClaim['status'] == 'awaiting_customer_confirmation') ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => _confirmWarrantyReturn(existingClaim['id'] as String),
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
              ),
            ] else if (status == 'active' && !isExpired) ...[
              // Show File Claim Button only if no existing claim and not expired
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
            ] else if (isExpired) ...[
              // Show message if warranty is expired
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: Colors.red.shade700),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'This warranty has expired. You cannot file a claim.',
                        style: TextStyle(
                          color: Colors.red.shade900,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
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

  Future<void> _confirmWarrantyReturn(String claimId) async {
    // Show confirmation dialog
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
      await _warrantyService.confirmWarrantyReturn(claimId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Warranty return confirmed successfully'),
            backgroundColor: Colors.green,
          ),
        );
        _loadWarranty(); // Reload to show updated status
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
        return Colors.amber; // Yellow/amber to indicate action needed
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
        return Icons.notifications_active; // Alert icon for action needed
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
        return _capitalizeFirst(type ?? 'Unknown');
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
        return _capitalizeFirst(type ?? 'Unknown');
    }
  }
}

