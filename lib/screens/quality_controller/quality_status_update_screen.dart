import 'package:flutter/material.dart';

import '../../services/quality_controller_service.dart';

class QualityStatusUpdateScreen extends StatefulWidget {
  const QualityStatusUpdateScreen({super.key});

  @override
  State<QualityStatusUpdateScreen> createState() =>
      _QualityStatusUpdateScreenState();
}

class _QualityStatusUpdateScreenState extends State<QualityStatusUpdateScreen> {
  final _qualityService = QualityControllerService();
  final TextEditingController _notesController = TextEditingController();

  List<Map<String, dynamic>> _items = [];
  String? _selectedItemId;
  String? _selectedStatus;
  bool _isLoading = true;
  bool _isUpdating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      // Only show items that need to be processed (exclude approved/passed)
      // Once approved, items should not appear in the update dropdown
      final items = await _qualityService.getQualityItems(
        allowedStatuses: const ['pending', 'in_progress', 'failed'],
      );
      if (mounted) {
        setState(() {
          _items = items;
          if (_selectedItemId != null) {
            final match = items.firstWhere(
              (item) => item['id'] == _selectedItemId,
              orElse: () => <String, dynamic>{},
            );
            if (match.isNotEmpty) {
              final workflowStatus = match['status'] as String? ?? '';
              _selectedStatus = _mapWorkflowStatusToOldStatus(workflowStatus);
            } else {
              _selectedStatus = null;
            }
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Failed to load quality items: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _updateStatus() async {
    if (_selectedItemId == null ||
        _selectedStatus == null ||
        _selectedStatus!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an item and status')),
      );
      return;
    }

    setState(() => _isUpdating = true);

    try {
      // Service expects old status format and will map it internally
      await _qualityService.updateQualityStatus(
        qualityCheckId: _selectedItemId!,
        status: _selectedStatus!, // Pass old format: 'approved', 'failed', 'in_progress', 'pending'
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Status updated to ${_statusLabel(_selectedStatus)}'),
          ),
        );
      }

      _notesController.clear();
      setState(() {
        _selectedItemId = null;
        _selectedStatus = null;
      });
      await _loadItems();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to update status: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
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
        title: const Text('Update Quality Status'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Container(
        color: const Color(0xFFF8FAFC),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 32),
              if (_isLoading)
                const Center(child: CircularProgressIndicator())
              else if (_error != null)
                _buildError()
              else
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
          'Update Quality Status',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.grey.shade900,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Select an item and update its quality check status',
          style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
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

  Widget _buildFormCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select Item',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade900,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _selectedItemId,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Choose an item',
              ),
              items: _items.map<DropdownMenuItem<String>>((item) {
                final orderItem = item['order_items'] as Map<String, dynamic>?;
                final order = item['orders'] as Map<String, dynamic>?;
                final label =
                    '${orderItem?['furniture_name'] ?? 'Item'} (${order?['order_number'] ?? 'N/A'})';
                return DropdownMenuItem<String>(
                  value: item['id'] as String,
                  child: Text(label),
                );
              }).toList(),
              onChanged: _isUpdating
                  ? null
                  : (value) {
                      setState(() {
                        _selectedItemId = value;
                        final match = _items.firstWhere(
                          (item) => item['id'] == value,
                          orElse: () => <String, dynamic>{},
                        );
                        // Map workflow status to old status for dropdown
                        final workflowStatus = match['status'] as String? ?? '';
                        _selectedStatus = _mapWorkflowStatusToOldStatus(workflowStatus);
                      });
                    },
            ),
            const SizedBox(height: 24),
            Text(
              'Quality Status',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade900,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _selectedStatus,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Select status',
              ),
              items: const [
                DropdownMenuItem(value: 'pending', child: Text('Pending')),
                DropdownMenuItem(
                  value: 'in_progress',
                  child: Text('In Progress'),
                ),
                DropdownMenuItem(value: 'approved', child: Text('Approved')),
                DropdownMenuItem(value: 'failed', child: Text('Failed')),
              ],
              onChanged: _isUpdating
                  ? null
                  : (value) {
                      setState(() => _selectedStatus = value);
                    },
            ),
            const SizedBox(height: 24),
            Text(
              'Notes (Optional)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade900,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notesController,
              maxLines: 4,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText:
                    'Add any notes or comments about the quality check...',
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isUpdating ? null : _updateStatus,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Colors.green.shade600,
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  _isUpdating ? 'Updating...' : 'Update Status',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _statusLabel(String? status) {
    switch (status) {
      case 'approved':
        return 'Approved';
      case 'passed':
        return 'Passed';
      case 'failed':
        return 'Failed';
      case 'in_progress':
        return 'In Progress';
      default:
        return 'Pending';
    }
  }

  /// Map workflow status to old status format for dropdown compatibility
  /// The dropdown uses old status values ('pending', 'in_progress', 'approved', 'failed')
  /// but the database uses workflow statuses ('quality_check', 'qc_approved', 'qc_failed')
  String? _mapWorkflowStatusToOldStatus(String workflowStatus) {
    switch (workflowStatus) {
      case 'quality_check':
        return 'in_progress'; // Items in QC are shown as 'in_progress' in dropdown
      case 'qc_failed':
        return 'failed';
      case 'qc_approved':
        return 'approved';
      case 'pending_approval':
      case 'approved':
        return 'pending';
      default:
        return 'pending';
    }
  }
}
