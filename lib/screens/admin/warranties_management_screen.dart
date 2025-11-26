import 'package:flutter/material.dart';
import '../../services/admin_warranty_service.dart';
import 'warranty_claim_detail_screen.dart';

class WarrantiesManagementScreen extends StatefulWidget {
  const WarrantiesManagementScreen({super.key});

  @override
  State<WarrantiesManagementScreen> createState() => _WarrantiesManagementScreenState();
}

class _WarrantiesManagementScreenState extends State<WarrantiesManagementScreen> {
  final _adminWarrantyService = AdminWarrantyService();
  List<Map<String, dynamic>> _warranties = [];
  List<Map<String, dynamic>> _claims = [];
  Map<String, dynamic>? _stats;
  bool _isLoading = true;
  int _selectedTab = 0; // 0 = Warranties, 1 = Claims
  String? _selectedStatus;
  String? _selectedClaimType;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      if (_selectedTab == 0) {
        final warranties = await _adminWarrantyService.getAllWarranties(
          status: _selectedStatus,
          searchQuery: _searchController.text.trim().isEmpty ? null : _searchController.text.trim(),
        );
        setState(() => _warranties = warranties);
      } else {
        final claims = await _adminWarrantyService.getAllWarrantyClaims(
          status: _selectedStatus,
          claimType: _selectedClaimType,
          searchQuery: _searchController.text.trim().isEmpty ? null : _searchController.text.trim(),
        );
        setState(() => _claims = claims);
      }
      final stats = await _adminWarrantyService.getWarrantyStats();
      setState(() {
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
        title: const Text('Warranties Management'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Container(
        color: const Color(0xFFF8FAFC),
        child: Column(
          children: [
            // Tabs
            Container(
              color: Colors.white,
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        setState(() => _selectedTab = 0);
                        _loadData();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: _selectedTab == 0 ? Colors.brown.shade700 : Colors.transparent,
                              width: 2,
                            ),
                          ),
                        ),
                        child: Text(
                          'Warranties',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: _selectedTab == 0 ? FontWeight.bold : FontWeight.normal,
                            color: _selectedTab == 0 ? Colors.brown.shade700 : Colors.grey,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        setState(() => _selectedTab = 1);
                        _loadData();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: _selectedTab == 1 ? Colors.brown.shade700 : Colors.transparent,
                              width: 2,
                            ),
                          ),
                        ),
                        child: Text(
                          'Claims',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: _selectedTab == 1 ? FontWeight.bold : FontWeight.normal,
                            color: _selectedTab == 1 ? Colors.brown.shade700 : Colors.grey,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Filters and Search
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
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: _selectedTab == 0 
                                ? 'Search by order number, customer name...'
                                : 'Search by claim number, order number...',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear),
                                    onPressed: () {
                                      _searchController.clear();
                                      _loadData();
                                    },
                                  )
                                : null,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            filled: true,
                            fillColor: Colors.white,
                          ),
                          onSubmitted: (_) => _loadData(),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (_selectedTab == 0)
                        DropdownButton<String>(
                          value: _selectedStatus,
                          hint: const Text('All Status'),
                          items: const [
                            DropdownMenuItem(value: null, child: Text('All Status')),
                            DropdownMenuItem(value: 'active', child: Text('Active')),
                            DropdownMenuItem(value: 'expired', child: Text('Expired')),
                            DropdownMenuItem(value: 'voided', child: Text('Voided')),
                            DropdownMenuItem(value: 'cancelled', child: Text('Cancelled')),
                          ],
                          onChanged: (value) {
                            setState(() => _selectedStatus = value);
                            _loadData();
                          },
                        )
                      else ...[
                        DropdownButton<String>(
                          value: _selectedStatus,
                          hint: const Text('All Status'),
                          items: const [
                            DropdownMenuItem(value: null, child: Text('All Status')),
                            DropdownMenuItem(value: 'submitted', child: Text('Submitted')),
                            DropdownMenuItem(value: 'under_review', child: Text('Under Review')),
                            DropdownMenuItem(value: 'approved', child: Text('Approved')),
                            DropdownMenuItem(value: 'rejected', child: Text('Rejected')),
                            DropdownMenuItem(value: 'in_progress', child: Text('In Progress')),
                            DropdownMenuItem(value: 'resolved', child: Text('Resolved')),
                            DropdownMenuItem(value: 'closed', child: Text('Closed')),
                          ],
                          onChanged: (value) {
                            setState(() => _selectedStatus = value);
                            _loadData();
                          },
                        ),
                        const SizedBox(width: 12),
                        DropdownButton<String>(
                          value: _selectedClaimType,
                          hint: const Text('All Types'),
                          items: const [
                            DropdownMenuItem(value: null, child: Text('All Types')),
                            DropdownMenuItem(value: 'damage', child: Text('Damage')),
                            DropdownMenuItem(value: 'defect', child: Text('Defect')),
                            DropdownMenuItem(value: 'delivery_issue', child: Text('Delivery Issue')),
                            DropdownMenuItem(value: 'other', child: Text('Other')),
                          ],
                          onChanged: (value) {
                            setState(() => _selectedClaimType = value);
                            _loadData();
                          },
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            // Stats
            if (_stats != null && _selectedTab == 1)
              Container(
                padding: const EdgeInsets.all(24),
                child: Row(
                  children: [
                    _buildStatCard('Total', '${_stats!['total_claims']}', Colors.blue),
                    const SizedBox(width: 16),
                    _buildStatCard('Submitted', '${_stats!['submitted_claims']}', Colors.orange),
                    const SizedBox(width: 16),
                    _buildStatCard('Resolved', '${_stats!['resolved_claims']}', Colors.green),
                    const SizedBox(width: 16),
                    _buildStatCard('Rejected', '${_stats!['rejected_claims']}', Colors.red),
                  ],
                ),
              ),

            // List
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _selectedTab == 0
                      ? _buildWarrantiesList()
                      : _buildClaimsList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWarrantiesList() {
    if (_warranties.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.verified_user_outlined, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text('No warranties found', style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(24),
      itemCount: _warranties.length,
      itemBuilder: (context, index) {
        final warranty = _warranties[index];
        final order = warranty['orders'] as Map<String, dynamic>?;
        final customer = warranty['users'] as Map<String, dynamic>?;
        final furniture = warranty['furniture'] as Map<String, dynamic>?;
        final orderItem = warranty['order_items'] as Map<String, dynamic>?;

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            title: Text(
              furniture?['name'] ?? orderItem?['furniture_name'] ?? 'Unknown Product',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Order: ${order?['order_number'] ?? 'N/A'}'),
                Text('Customer: ${customer?['full_name'] ?? 'Unknown'}'),
                if (warranty['warranty_end_date'] != null)
                  Text('Valid until: ${_formatDate(warranty['warranty_end_date'])}'),
              ],
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _getStatusColor(warranty['status']).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _getStatusLabel(warranty['status']),
                style: TextStyle(
                  color: _getStatusColor(warranty['status']),
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildClaimsList() {
    if (_claims.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.report_problem_outlined, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text('No warranty claims found', style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(24),
      itemCount: _claims.length,
      itemBuilder: (context, index) {
        final claim = _claims[index];
        final order = claim['orders'] as Map<String, dynamic>?;
        final customer = claim['users'] as Map<String, dynamic>?;
        final orderItem = claim['order_items'] as Map<String, dynamic>?;

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => WarrantyClaimDetailScreen(
                    claimId: claim['id'],
                  ),
                ),
              ).then((_) => _loadData());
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
                              'Claim #${claim['claim_number'] ?? 'N/A'}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Product: ${orderItem?['furniture_name'] ?? 'Unknown'}',
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                            Text(
                              'Customer: ${customer?['full_name'] ?? 'Unknown'}',
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                            Text(
                              'Order: ${order?['order_number'] ?? 'N/A'}',
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: _getClaimStatusColor(claim['status']).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _getClaimStatusLabel(claim['status']),
                          style: TextStyle(
                            color: _getClaimStatusColor(claim['status']),
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          _getClaimTypeLabel(claim['claim_type']),
                          style: TextStyle(
                            color: Colors.blue.shade700,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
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

  String _getClaimStatusLabel(String? status) {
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

  Color _getClaimStatusColor(String? status) {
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

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateString;
    }
  }
}

