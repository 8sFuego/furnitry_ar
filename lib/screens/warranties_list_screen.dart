import 'package:flutter/material.dart';
import '../services/warranty_service.dart';
import 'warranty_detail_screen.dart';
import 'warranty_claim_form_screen.dart';
import 'warranty_claim_detail_screen.dart';

class WarrantiesListScreen extends StatefulWidget {
  const WarrantiesListScreen({super.key});

  @override
  State<WarrantiesListScreen> createState() => _WarrantiesListScreenState();
}

class _WarrantiesListScreenState extends State<WarrantiesListScreen> {
  final _warrantyService = WarrantyService();
  List<Map<String, dynamic>> _warranties = [];
  bool _isLoading = true;
  Set<String> _expandedOrderIds = {}; // Track which orders are expanded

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

  // Group warranties by order_id
  Map<String, List<Map<String, dynamic>>> _groupWarrantiesByOrder() {
    final Map<String, List<Map<String, dynamic>>> grouped = {};
    
    for (final warranty in _warranties) {
      final orderId = warranty['order_id'] as String? ?? '';
      if (orderId.isNotEmpty) {
        if (!grouped.containsKey(orderId)) {
          grouped[orderId] = [];
        }
        grouped[orderId]!.add(warranty);
      }
    }
    
    // Sort warranties within each order by warranty type priority
    grouped.forEach((orderId, warranties) {
      warranties.sort((a, b) {
        final typeA = a['warranty_type'] as String? ?? '';
        final typeB = b['warranty_type'] as String? ?? '';
        final order = ['replacement', 'functional', 'structural', 'manufacturer'];
        final indexA = order.indexOf(typeA);
        final indexB = order.indexOf(typeB);
        return (indexA == -1 ? 999 : indexA).compareTo(indexB == -1 ? 999 : indexB);
      });
    });
    
    return grouped;
  }

  void _toggleOrderExpansion(String orderId) {
    setState(() {
      if (_expandedOrderIds.contains(orderId)) {
        _expandedOrderIds.remove(orderId);
      } else {
        _expandedOrderIds.add(orderId);
      }
    });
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
                    itemCount: _groupWarrantiesByOrder().length,
                    itemBuilder: (context, index) {
                      final grouped = _groupWarrantiesByOrder();
                      final orderIds = grouped.keys.toList();
                      final orderId = orderIds[index];
                      final warranties = grouped[orderId]!;
                      
                      // Get order info from first warranty (all warranties in group have same order)
                      final firstWarranty = warranties.first;
                      final order = firstWarranty['orders'] as Map<String, dynamic>?;
                      final orderItem = firstWarranty['order_items'] as Map<String, dynamic>?;
                      final furniture = firstWarranty['furniture'] as Map<String, dynamic>?;
                      
                      final furnitureName = furniture?['name'] ?? 
                                          orderItem?['furniture_name'] ?? 
                                          'Unknown Product';
                      final orderNumber = order?['order_number'] ?? 'N/A';
                      final isExpanded = _expandedOrderIds.contains(orderId);
                      
                      // Count active warranties
                      final activeCount = warranties.where((w) {
                        final status = w['status'] as String?;
                        final endDate = w['warranty_end_date'] as String?;
                        final isExpired = status == 'expired' || 
                                         (endDate != null && 
                                          DateTime.parse(endDate).isBefore(DateTime.now()));
                        return status == 'active' && !isExpired;
                      }).length;

                      // Count total claims across all warranties in this order
                      int totalClaims = 0;
                      for (final w in warranties) {
                        final claims = w['warranty_claims'] as List<dynamic>? ?? [];
                        totalClaims += claims.length;
                      }

                      return Card(
                        margin: const EdgeInsets.only(bottom: 16),
                        elevation: 2,
                        child: Column(
                          children: [
                            // Order Header (Always Visible)
                            InkWell(
                              onTap: () => _toggleOrderExpansion(orderId),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    // Expand/Collapse Icon
                                    Icon(
                                      isExpanded ? Icons.expand_less : Icons.expand_more,
                                      color: Colors.brown.shade700,
                                    ),
                                    const SizedBox(width: 12),
                                    // Product Info
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            furnitureName,
                                            style: const TextStyle(
                                              fontSize: 18,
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
                                          const SizedBox(height: 4),
                                          Text(
                                            '${warranties.length} warranty${warranties.length > 1 ? 'ies' : ''} • $activeCount active${totalClaims > 0 ? ' • $totalClaims claim${totalClaims > 1 ? 's' : ''}' : ''}',
                                            style: TextStyle(
                                              color: Colors.grey.shade600,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    // Status Badge
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: activeCount > 0 
                                            ? Colors.green.withOpacity(0.1)
                                            : Colors.grey.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        activeCount > 0 ? '$activeCount Active' : 'No Active',
                                        style: TextStyle(
                                          color: activeCount > 0 ? Colors.green : Colors.grey,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            
                            // Warranties List (Shown when expanded)
                            if (isExpanded) ...[
                              const Divider(height: 1),
                              ...warranties.map((warranty) => _buildWarrantyItem(warranty)),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }

  Widget _buildWarrantyItem(Map<String, dynamic> warranty) {
    final warrantyEndDate = warranty['warranty_end_date'] as String?;
    final status = warranty['status'] as String?;
    final warrantyType = warranty['warranty_type'] as String?;
    final isExpired = status == 'expired' || 
                     (warrantyEndDate != null && 
                      DateTime.parse(warrantyEndDate).isBefore(DateTime.now()));
    final isActive = status == 'active' && !isExpired;

    // Get warranty claims for this warranty and sort by created_at (most recent first)
    final claimsRaw = warranty['warranty_claims'] as List<dynamic>? ?? [];
    final claims = claimsRaw.map((c) => c as Map<String, dynamic>).toList();
    claims.sort((a, b) {
      final dateA = a['created_at'] as String? ?? '';
      final dateB = b['created_at'] as String? ?? '';
      return dateB.compareTo(dateA); // Descending order (newest first)
    });
    final latestClaim = claims.isNotEmpty ? claims.first : null;

    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border(
          left: BorderSide(
            color: isActive ? Colors.green : Colors.grey.shade300,
            width: 3,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Warranty Type and Status
            Row(
              children: [
                Icon(
                  Icons.shield,
                  size: 20,
                  color: isActive ? Colors.blue.shade700 : Colors.grey.shade600,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _getWarrantyTypeLabel(warrantyType),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: isActive ? Colors.blue.shade700 : Colors.grey.shade700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _getStatusColor(status).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _getStatusLabel(status),
                    style: TextStyle(
                      color: _getStatusColor(status),
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            
            // Validity Period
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
              const SizedBox(height: 12),
            ],

            // Claim Status Section
            if (latestClaim != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _getClaimStatusColor(latestClaim['status']).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _getClaimStatusColor(latestClaim['status']).withOpacity(0.3),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _getClaimStatusIcon(latestClaim['status']),
                      size: 18,
                      color: _getClaimStatusColor(latestClaim['status']),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Claim Status',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _getClaimStatusLabel(latestClaim['status']),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _getClaimStatusColor(latestClaim['status']),
                            ),
                          ),
                          if (latestClaim['claim_number'] != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Claim #${latestClaim['claim_number']}',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (claims.length > 1)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '+${claims.length - 1} more',
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.orange.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            
            // Action Buttons
            Row(
              children: [
                // View Details Button
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => WarrantyDetailScreen(
                            warrantyId: warranty['id'],
                          ),
                        ),
                      ).then((_) => _loadWarranties());
                    },
                    icon: const Icon(Icons.info_outline, size: 18),
                    label: const Text('View Details'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.brown.shade700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // File Claim or View Claim Button
                if (isActive && latestClaim == null)
                  // File Claim Button (only if active, not expired, and no existing claim)
                  Expanded(
                    child: ElevatedButton.icon(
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
                  )
                else if (latestClaim != null)
                  // View Claim Button (if claim exists)
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => WarrantyClaimDetailScreen(
                              claimId: latestClaim['id'],
                            ),
                          ),
                        ).then((_) => _loadWarranties());
                      },
                      icon: const Icon(Icons.visibility, size: 18),
                      label: const Text('View Claim'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ],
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
        return Colors.blue;
      case 'under_review':
        return Colors.orange;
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
      case 'resolved':
        return Icons.verified;
      case 'closed':
        return Icons.close;
      default:
        return Icons.help_outline;
    }
  }
}
