import 'package:flutter/material.dart';
import '../../services/admin_payment_service.dart';

class PaymentsManagementScreen extends StatefulWidget {
  const PaymentsManagementScreen({super.key});

  @override
  State<PaymentsManagementScreen> createState() => _PaymentsManagementScreenState();
}

class _PaymentsManagementScreenState extends State<PaymentsManagementScreen> {
  final _adminPaymentService = AdminPaymentService();
  List<Map<String, dynamic>> _payments = [];
  Map<String, dynamic>? _stats;
  bool _isLoading = true;
  String? _selectedStatus;
  String? _selectedPaymentMethod;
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
      final payments = await _adminPaymentService.getAllPayments(
        status: _selectedStatus,
        paymentMethod: _selectedPaymentMethod,
        searchQuery: _searchController.text.trim().isEmpty ? null : _searchController.text.trim(),
      );
      final stats = await _adminPaymentService.getPaymentStats();
      setState(() {
        _payments = payments;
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

  Future<void> _updatePaymentStatus(String paymentId, String status) async {
    try {
      await _adminPaymentService.updatePaymentStatus(paymentId, status);
      _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Payment status updated to $status')),
        );
      }
    } catch (e) {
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
        title: const Text('Payments Management'),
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
              child: Column(
                children: [
                  Row(
                    children: [
                      const Text(
                        'Payments Management',
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      DropdownButton<String>(
                        value: _selectedStatus,
                        hint: const Text('All Status'),
                        items: const [
                          DropdownMenuItem(value: null, child: Text('All Status')),
                          DropdownMenuItem(value: 'pending', child: Text('Pending')),
                          DropdownMenuItem(value: 'processing', child: Text('Processing')),
                          DropdownMenuItem(value: 'completed', child: Text('Completed')),
                          DropdownMenuItem(value: 'verified', child: Text('Verified')),
                          DropdownMenuItem(value: 'failed', child: Text('Failed')),
                          DropdownMenuItem(value: 'refunded', child: Text('Refunded')),
                        ],
                        onChanged: (value) {
                          setState(() => _selectedStatus = value);
                          _loadData();
                        },
                      ),
                      const SizedBox(width: 12),
                      DropdownButton<String>(
                        value: _selectedPaymentMethod,
                        hint: const Text('All Methods'),
                        items: const [
                          DropdownMenuItem(value: null, child: Text('All Methods')),
                          DropdownMenuItem(value: 'gcash', child: Text('GCash')),
                          DropdownMenuItem(value: 'maya', child: Text('Maya')),
                        ],
                        onChanged: (value) {
                          setState(() => _selectedPaymentMethod = value);
                          _loadData();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search by order number, customer name, email, reference number...',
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
                    onChanged: (_) {
                      // Optional: Add debounce for real-time search
                      setState(() {});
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
                    _buildStatCard('Total', '${_stats!['total']}', Colors.blue),
                    const SizedBox(width: 16),
                    _buildStatCard('Verified', '${_stats!['verified']}', Colors.green),
                    const SizedBox(width: 16),
                    _buildStatCard('Total Amount', '₱${_stats!['verified_amount']?.toStringAsFixed(2) ?? '0'}', Colors.orange),
                    const SizedBox(width: 16),
                    _buildStatCard('Pending', '${_stats!['pending']}', Colors.red),
                  ],
                ),
              ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _payments.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.payment_outlined, size: 64, color: Colors.grey.shade400),
                              const SizedBox(height: 16),
                              Text('No payments found', style: TextStyle(color: Colors.grey.shade600)),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(24),
                          itemCount: _payments.length,
                          itemBuilder: (context, index) {
                            final payment = _payments[index];
                            final orderNumber = payment['orders']?['order_number'] ?? 
                                               (payment['custom_designs'] != null ? 'Custom Design' : 'N/A');
                            final customerName = payment['orders']?['customers']?['full_name'] ?? 'Unknown';
                            final isCustomDesign = payment['custom_designs'] != null;
                            
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: ListTile(
                                title: Text(
                                  isCustomDesign 
                                    ? 'Custom Design: ${payment['custom_designs']?['title'] ?? 'N/A'}'
                                    : 'Order #$orderNumber',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Customer: $customerName'),
                                    Text('Amount: ₱${(payment['amount'] as num?)?.toStringAsFixed(2) ?? '0.00'}'),
                                    if (payment['payment_method'] != null)
                                      Text('Method: ${(payment['payment_method'] as String).toUpperCase()}'),
                                    if (payment['payment_type'] == 'installment')
                                      Text('Type: Installment (${payment['installment_months'] ?? 3} months)'),
                                    if (payment['reference_number'] != null)
                                      Text('Ref: ${payment['reference_number']}'),
                                  ],
                                ),
                                trailing: PopupMenuButton(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: _getStatusColor(payment['payment_status']).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      _getStatusLabel(payment['payment_status']),
                                      style: TextStyle(
                                        color: _getStatusColor(payment['payment_status']),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  itemBuilder: (context) => [
                                    if (payment['payment_status'] == 'pending')
                                      const PopupMenuItem(
                                        value: 'verify',
                                        child: Text('Verify Payment'),
                                      ),
                                    if (payment['payment_status'] == 'pending')
                                      const PopupMenuItem(
                                        value: 'failed',
                                        child: Text('Mark as Failed'),
                                      ),
                                  ],
                                  onSelected: (value) {
                                    if (value == 'verify') {
                                      _updatePaymentStatus(payment['id'], 'verified');
                                    } else if (value == 'failed') {
                                      _updatePaymentStatus(payment['id'], 'failed');
                                    }
                                  },
                                ),
                                onTap: () {
                                  // TODO: Show payment details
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
    switch (status) {
      case 'pending':
        return 'Pending';
      case 'processing':
        return 'Processing';
      case 'completed':
        return 'Completed';
      case 'verified':
        return 'Verified';
      case 'failed':
        return 'Failed';
      case 'refunded':
        return 'Refunded';
      default:
        return 'Unknown';
    }
  }

  Color _getStatusColor(String? status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'processing':
        return Colors.blue;
      case 'completed':
      case 'verified':
        return Colors.green;
      case 'failed':
        return Colors.red;
      case 'refunded':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }
}

