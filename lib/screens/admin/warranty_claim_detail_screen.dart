import 'package:flutter/material.dart';
import '../../services/admin_warranty_service.dart';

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
  final _adminWarrantyService = AdminWarrantyService();
  Map<String, dynamic>? _claim;
  bool _isLoading = true;
  bool _isUpdating = false;

  final _statusController = TextEditingController();
  final _adminNotesController = TextEditingController();
  final _resolutionNotesController = TextEditingController();
  final _resolutionTypeController = TextEditingController();
  final _estimatedCostController = TextEditingController();
  final _actualCostController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadClaim();
  }

  @override
  void dispose() {
    _statusController.dispose();
    _adminNotesController.dispose();
    _resolutionNotesController.dispose();
    _resolutionTypeController.dispose();
    _estimatedCostController.dispose();
    _actualCostController.dispose();
    super.dispose();
  }

  Future<void> _loadClaim() async {
    setState(() => _isLoading = true);
    try {
      final claim = await _adminWarrantyService.getWarrantyClaimById(widget.claimId);
      if (claim != null) {
        setState(() {
          _claim = claim;
          _statusController.text = claim['status'] ?? 'submitted';
          _adminNotesController.text = claim['admin_notes'] ?? '';
          _resolutionNotesController.text = claim['resolution_notes'] ?? '';
          _resolutionTypeController.text = claim['resolution_type'] ?? '';
          _estimatedCostController.text = claim['estimated_repair_cost']?.toString() ?? '';
          _actualCostController.text = claim['actual_repair_cost']?.toString() ?? '';
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading claim: $e')),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _updateClaimStatus() async {
    setState(() => _isUpdating = true);
    try {
      await _adminWarrantyService.updateWarrantyClaimStatus(
        claimId: widget.claimId,
        status: _statusController.text.trim(),
        adminNotes: _adminNotesController.text.trim().isEmpty 
            ? null 
            : _adminNotesController.text.trim(),
        resolutionNotes: _resolutionNotesController.text.trim().isEmpty 
            ? null 
            : _resolutionNotesController.text.trim(),
        resolutionType: _resolutionTypeController.text.trim().isEmpty 
            ? null 
            : _resolutionTypeController.text.trim(),
        estimatedRepairCost: _estimatedCostController.text.trim().isEmpty 
            ? null 
            : double.tryParse(_estimatedCostController.text.trim()),
        actualRepairCost: _actualCostController.text.trim().isEmpty 
            ? null 
            : double.tryParse(_actualCostController.text.trim()),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Claim updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
        _loadClaim();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating claim: $e')),
        );
      }
    } finally {
      setState(() => _isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Warranty Claim Details')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_claim == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Warranty Claim Details')),
        body: const Center(child: Text('Claim not found')),
      );
    }

    final order = _claim!['orders'] as Map<String, dynamic>?;
    final customer = _claim!['users'] as Map<String, dynamic>?;
    final orderItem = _claim!['order_items'] as Map<String, dynamic>?;
    final images = _claim!['images'] as List?;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Warranty Claim Details'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Claim Information
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Claim #${_claim!['claim_number'] ?? 'N/A'}',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: _getStatusColor(_claim!['status']).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _getStatusLabel(_claim!['status']),
                            style: TextStyle(
                              color: _getStatusColor(_claim!['status']),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildDetailRow('Claim Type', _getClaimTypeLabel(_claim!['claim_type'])),
                    const Divider(),
                    _buildDetailRow('Order Number', order?['order_number'] ?? 'N/A'),
                    const Divider(),
                    _buildDetailRow('Product', orderItem?['furniture_name'] ?? 'Unknown'),
                    const Divider(),
                    _buildDetailRow('Customer', customer?['full_name'] ?? 'Unknown'),
                    if (customer?['email'] != null) ...[
                      const Divider(),
                      _buildDetailRow('Email', customer!['email']),
                    ],
                    if (customer?['phone_number'] != null) ...[
                      const Divider(),
                      _buildDetailRow('Phone', customer!['phone_number']),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Description
            _buildSectionTitle('Description'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(_claim!['description'] ?? 'No description'),
              ),
            ),
            const SizedBox(height: 24),

            // Images
            if (images != null && images.isNotEmpty) ...[
              _buildSectionTitle('Images'),
              SizedBox(
                height: 150,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: images.length,
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          images[index],
                          width: 150,
                          height: 150,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            width: 150,
                            height: 150,
                            color: Colors.grey.shade200,
                            child: const Icon(Icons.image_not_supported),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Admin Actions
            _buildSectionTitle('Update Claim Status'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      value: _statusController.text,
                      decoration: const InputDecoration(
                        labelText: 'Status',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'submitted', child: Text('Submitted')),
                        DropdownMenuItem(value: 'under_review', child: Text('Under Review')),
                        DropdownMenuItem(value: 'approved', child: Text('Approved')),
                        DropdownMenuItem(value: 'rejected', child: Text('Rejected')),
                        DropdownMenuItem(value: 'in_progress', child: Text('In Progress')),
                        DropdownMenuItem(value: 'resolved', child: Text('Resolved')),
                        DropdownMenuItem(value: 'closed', child: Text('Closed')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _statusController.text = value);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _adminNotesController,
                      decoration: const InputDecoration(
                        labelText: 'Admin Notes',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 3,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _resolutionNotesController,
                      decoration: const InputDecoration(
                        labelText: 'Resolution Notes',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 3,
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: _resolutionTypeController.text.isEmpty 
                          ? null 
                          : _resolutionTypeController.text,
                      decoration: const InputDecoration(
                        labelText: 'Resolution Type',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'repair', child: Text('Repair')),
                        DropdownMenuItem(value: 'replacement', child: Text('Replacement')),
                        DropdownMenuItem(value: 'refund', child: Text('Refund')),
                        DropdownMenuItem(value: 'partial_refund', child: Text('Partial Refund')),
                        DropdownMenuItem(value: 'denied', child: Text('Denied')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _resolutionTypeController.text = value);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _estimatedCostController,
                            decoration: const InputDecoration(
                              labelText: 'Estimated Cost (₱)',
                              border: OutlineInputBorder(),
                              prefixText: '₱ ',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextFormField(
                            controller: _actualCostController,
                            decoration: const InputDecoration(
                              labelText: 'Actual Cost (₱)',
                              border: OutlineInputBorder(),
                              prefixText: '₱ ',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _isUpdating ? null : _updateClaimStatus,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.brown.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: _isUpdating
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text('Update Claim'),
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

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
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
            child: Text(value),
          ),
        ],
      ),
    );
  }

  String _getStatusLabel(String? status) {
    switch (status) {
      case 'submitted':
        return 'Submitted';
      case 'under_review':
        return 'Under Review';
      case 'approved':
        return 'Approved';
      case 'rejected':
        return 'Rejected';
      case 'in_progress':
        return 'In Progress';
      case 'resolved':
        return 'Resolved';
      case 'closed':
        return 'Closed';
      default:
        return 'Unknown';
    }
  }

  Color _getStatusColor(String? status) {
    switch (status) {
      case 'submitted':
        return Colors.orange;
      case 'under_review':
        return Colors.blue;
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'in_progress':
        return Colors.purple;
      case 'resolved':
        return Colors.teal;
      case 'closed':
        return Colors.grey;
      default:
        return Colors.grey;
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
}

