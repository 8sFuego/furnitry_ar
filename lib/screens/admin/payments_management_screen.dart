import 'dart:async';
import 'package:flutter/foundation.dart';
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
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _loadData();
    // Listen to search changes for debouncing
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    // Cancel previous timer
    _searchDebounce?.cancel();
    
    // Create new timer for debouncing
    _searchDebounce = Timer(const Duration(milliseconds: 500), () {
      _loadData();
    });
    
    setState(() {}); // Update UI to show/hide clear button
  }

  Future<void> _loadData() async {
    debugPrint('[PaymentsManagementScreen] Loading payments data...');
    setState(() => _isLoading = true);
    try {
      final searchQuery = _searchController.text.trim().isEmpty ? null : _searchController.text.trim();
      debugPrint('[PaymentsManagementScreen] Loading with filters - status: $_selectedStatus, method: $_selectedPaymentMethod, search: $searchQuery');
      
      final payments = await _adminPaymentService.getAllPayments(
        status: _selectedStatus,
        paymentMethod: _selectedPaymentMethod,
        searchQuery: searchQuery,
      );
      final stats = await _adminPaymentService.getPaymentStats();
      
      debugPrint('[PaymentsManagementScreen] Loaded ${payments.length} payments');
      
      setState(() {
        _payments = payments;
        _stats = stats;
        _isLoading = false;
      });
    } catch (e, stackTrace) {
      debugPrint('[PaymentsManagementScreen] Error loading payments: $e');
      debugPrint('[PaymentsManagementScreen] Stack trace: $stackTrace');
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  Future<void> _updatePaymentStatus(String paymentId, String status) async {
    debugPrint('[PaymentsManagementScreen] Updating payment status - paymentId: $paymentId, status: $status');
    // Show confirmation dialog using root navigator to ensure it appears above modal
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (context) => AlertDialog(
        title: Text(_getStatusUpdateTitle(status)),
        content: Text(_getStatusUpdateMessage(status)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _getStatusColor(status) == Colors.green 
                  ? Colors.green 
                  : _getStatusColor(status) == Colors.red 
                      ? Colors.red 
                      : Colors.orange,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _adminPaymentService.updatePaymentStatus(paymentId, status);
      debugPrint('[PaymentsManagementScreen] Payment status updated successfully');
      _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Payment status updated to ${_getStatusLabel(status)}'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e, stackTrace) {
      debugPrint('[PaymentsManagementScreen] Error updating payment status: $e');
      debugPrint('[PaymentsManagementScreen] Stack trace: $stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  String _getStatusUpdateTitle(String status) {
    switch (status.toLowerCase()) {
      case 'verified':
      case 'paid':
        return 'Verify Payment';
      case 'failed':
        return 'Mark as Failed';
      case 'refunded':
        return 'Mark as Refunded';
      default:
        return 'Update Payment Status';
    }
  }

  String _getStatusUpdateMessage(String status) {
    switch (status.toLowerCase()) {
      case 'verified':
      case 'paid':
        return 'Are you sure you want to verify this payment? This action will mark the payment as paid.';
      case 'failed':
        return 'Are you sure you want to mark this payment as failed? This action cannot be easily undone.';
      case 'refunded':
        return 'Are you sure you want to mark this payment as refunded? This action will update the payment status.';
      default:
        return 'Are you sure you want to update the payment status to ${_getStatusLabel(status)}?';
    }
  }

  void _showPaymentDetails(Map<String, dynamic> payment) async {
    // Fetch full payment details with installments
    try {
      final fullPayment = await _adminPaymentService.getPaymentById(payment['id']);
      if (fullPayment != null && mounted) {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (context) => PaymentDetailSheet(
            payment: fullPayment,
            onStatusUpdate: (newStatus) async {
              await _updatePaymentStatus(payment['id'], newStatus);
              if (context.mounted) {
                Navigator.pop(context);
              }
            },
            onInstallmentStatusUpdate: (installmentId, newStatus) async {
              // Show confirmation dialog
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: Text(_getInstallmentStatusUpdateTitle(newStatus)),
                  content: Text(_getInstallmentStatusUpdateMessage(newStatus)),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _getStatusColor(newStatus) == Colors.green 
                            ? Colors.green 
                            : Colors.red,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Confirm'),
                    ),
                  ],
                ),
              );

              if (confirmed != true) return;

              try {
                await _adminPaymentService.updateInstallmentStatus(installmentId, newStatus);
                _loadData();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Installment status updated to ${_getStatusLabel(newStatus)}')),
                  );
                  // Reload payment details and refresh modal
                  final updatedPayment = await _adminPaymentService.getPaymentById(payment['id']);
                  if (updatedPayment != null && context.mounted) {
                  Navigator.pop(context);
                    _showPaymentDetails(updatedPayment);
                  }
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e')),
                  );
                }
              }
            },
            onVerifyAll: (paymentId) async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Verify All Installments'),
                  content: const Text('Are you sure you want to verify all pending installments? This will mark all pending installments as paid.'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Verify All'),
                    ),
                  ],
                ),
              );

              if (confirmed != true) return;

              try {
                await _adminPaymentService.verifyAllPendingInstallments(paymentId);
                _loadData();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('All pending installments have been verified'),
                      backgroundColor: Colors.green,
                    ),
                  );
                  // Reload payment details and refresh modal
                  final updatedPayment = await _adminPaymentService.getPaymentById(paymentId);
                  if (updatedPayment != null && context.mounted) {
                    Navigator.pop(context);
                    _showPaymentDetails(updatedPayment);
                  }
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading payment details: $e')),
        );
      }
    }
  }

  String _getInstallmentStatusUpdateTitle(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
        return 'Mark Installment as Paid';
      case 'failed':
        return 'Mark Installment as Failed';
      default:
        return 'Update Installment Status';
    }
  }

  String _getInstallmentStatusUpdateMessage(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
        return 'Are you sure you want to mark this installment as paid? This will update the installment status and may affect the overall payment status.';
      case 'failed':
        return 'Are you sure you want to mark this installment as failed? This action cannot be easily undone.';
      default:
        return 'Are you sure you want to update the installment status to ${_getStatusLabel(status)}?';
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
                          DropdownMenuItem(value: 'submitted', child: Text('Submitted')),
                          DropdownMenuItem(value: 'processing', child: Text('Processing')),
                          DropdownMenuItem(value: 'completed', child: Text('Completed')),
                          DropdownMenuItem(value: 'verified', child: Text('Verified')),
                          DropdownMenuItem(value: 'paid', child: Text('Paid')),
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
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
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
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: _loadData,
                        icon: const Icon(Icons.search, size: 20),
                        label: const Text('Search'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.brown.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ],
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
                            
                            // Regular payment card (same for full and installment)
                            final orderNumber = payment['orders']?['order_number'] ?? 
                                               (payment['custom_designs'] != null ? 'Custom Design' : 'N/A');
                            // Fix: Access users table instead of customers
                            final customerName = payment['orders']?['users']?['full_name'] ?? 
                                                payment['orders']?['customers']?['full_name'] ?? 
                                                'Unknown';
                            final customerEmail = payment['orders']?['users']?['email'] ?? 
                                                  payment['orders']?['customers']?['email'] ?? 
                                                  '';
                            final isCustomDesign = payment['custom_designs'] != null;
                            
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: InkWell(
                                onTap: () {
                                  _showPaymentDetails(payment);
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
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Column(
                                                        crossAxisAlignment: CrossAxisAlignment.start,
                                                        children: [
                                                          Row(
                                                            children: [
                                                              Expanded(
                                                                child: Text(
                                                                  isCustomDesign 
                                                                    ? 'Custom Design: ${payment['custom_designs']?['title'] ?? 'N/A'}'
                                                                    : 'Order #$orderNumber',
                                                                  style: const TextStyle(
                                                                    fontWeight: FontWeight.w600,
                                                                    fontSize: 16,
                                                                  ),
                                                                ),
                                                              ),
                                                              if (payment['proof_image_url'] != null && 
                                                                  payment['proof_image_url'].toString().isNotEmpty)
                                                                Container(
                                                                  margin: const EdgeInsets.only(left: 8),
                                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                                  decoration: BoxDecoration(
                                                                    color: Colors.blue.shade50,
                                                                    borderRadius: BorderRadius.circular(4),
                                                                    border: Border.all(color: Colors.blue.shade200),
                                                                  ),
                                                                  child: Row(
                                                                    mainAxisSize: MainAxisSize.min,
                                                                    children: [
                                                                      Icon(
                                                                        Icons.image,
                                                                        size: 12,
                                                                        color: Colors.blue.shade700,
                                                                      ),
                                                                      const SizedBox(width: 4),
                                                                      Text(
                                                                        'Proof',
                                                                        style: TextStyle(
                                                                          color: Colors.blue.shade700,
                                                                          fontSize: 10,
                                                                          fontWeight: FontWeight.w600,
                                                                        ),
                                                                      ),
                                                                    ],
                                                                  ),
                                                                ),
                                                            ],
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  'Customer: $customerName',
                                                  style: TextStyle(
                                                    color: Colors.grey.shade700,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                                if (customerEmail.isNotEmpty)
                                                  Text(
                                                    customerEmail,
                                                    style: TextStyle(
                                                      color: Colors.grey.shade600,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                          Container(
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
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      const Divider(),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  'Amount',
                                                  style: TextStyle(
                                                    color: Colors.grey.shade600,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                                Text(
                                                  '₱${(payment['amount'] as num?)?.toStringAsFixed(2) ?? '0.00'}',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 16,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (payment['payment_method'] != null)
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Method',
                                                    style: TextStyle(
                                                      color: Colors.grey.shade600,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                  Text(
                                                    (payment['payment_method'] as String).toUpperCase(),
                                                    style: const TextStyle(
                                                      fontWeight: FontWeight.w600,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          if (payment['reference_number'] != null)
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Reference',
                                                    style: TextStyle(
                                                      color: Colors.grey.shade600,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                  Text(
                                                    payment['reference_number'],
                                                    style: const TextStyle(
                                                      fontWeight: FontWeight.w600,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                      ),
                                      if (payment['payment_type'] == 'installment')
                                        Padding(
                                          padding: const EdgeInsets.only(top: 8),
                                          child: Text(
                                            'Type: Installment (${payment['installment_months'] ?? payment['total_installments'] ?? 3} months)',
                                            style: TextStyle(
                                              color: Colors.grey.shade600,
                                              fontSize: 12,
                                            ),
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

  String _formatDate(dynamic date) {
    if (date == null) return 'N/A';
    try {
      final dateTime = date is String ? DateTime.parse(date) : date as DateTime;
      return '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')} '
          '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return date.toString();
    }
  }

  Future<void> _verifyAllInstallments(String paymentId) async {
    debugPrint('[PaymentsManagementScreen] Verifying all pending installments for payment: $paymentId');
    
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Verify All Installments'),
        content: const Text('Are you sure you want to verify all pending installments? This will mark all pending installments as paid.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            child: const Text('Verify All'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _adminPaymentService.verifyAllPendingInstallments(paymentId);
      debugPrint('[PaymentsManagementScreen] All installments verified successfully');
      _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('All pending installments have been verified'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e, stackTrace) {
      debugPrint('[PaymentsManagementScreen] Error verifying all installments: $e');
      debugPrint('[PaymentsManagementScreen] Stack trace: $stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  Future<void> _updateInstallmentStatus(String installmentId, String status) async {
    debugPrint('[PaymentsManagementScreen] Updating installment status - installmentId: $installmentId, status: $status');
    
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(status == 'paid' ? 'Verify Installment' : 'Mark Installment as Failed'),
        content: Text(
          status == 'paid' 
            ? 'Are you sure you want to mark this installment as paid?'
            : 'Are you sure you want to mark this installment as failed?'
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: status == 'paid' ? Colors.green : Colors.red,
              foregroundColor: Colors.white,
            ),
            child: Text(status == 'paid' ? 'Verify' : 'Mark Failed'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _adminPaymentService.updateInstallmentStatus(installmentId, status);
      debugPrint('[PaymentsManagementScreen] Installment status updated successfully');
      _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Installment status updated to ${_getStatusLabel(status)}'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e, stackTrace) {
      debugPrint('[PaymentsManagementScreen] Error updating installment status: $e');
      debugPrint('[PaymentsManagementScreen] Stack trace: $stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  String _getStatusLabel(String? status) {
    if (status == null || status.isEmpty) return 'Pending';
    
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Pending';
      case 'submitted':
        return 'Submitted';
      case 'processing':
        return 'Processing';
      case 'completed':
        return 'Completed';
      case 'verified':
        return 'Verified';
      case 'paid':
        return 'Paid';
      case 'failed':
        return 'Failed';
      case 'refunded':
        return 'Refunded';
      default:
        return status.toUpperCase();
    }
  }

  Color _getStatusColor(String? status) {
    if (status == null || status.isEmpty) return Colors.orange;
    
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'submitted':
        return Colors.blue;
      case 'processing':
        return Colors.blue;
      case 'completed':
      case 'verified':
      case 'paid':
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

// Payment Detail Sheet
class PaymentDetailSheet extends StatelessWidget {
  final Map<String, dynamic> payment;
  final Future<void> Function(String) onStatusUpdate;
  final Future<void> Function(String, String) onInstallmentStatusUpdate;
  final Future<void> Function(String) onVerifyAll;

  const PaymentDetailSheet({
    super.key,
    required this.payment,
    required this.onStatusUpdate,
    required this.onInstallmentStatusUpdate,
    required this.onVerifyAll,
  });

  String _getStatusLabel(String? status) {
    if (status == null || status.isEmpty) return 'Pending';
    
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Pending';
      case 'submitted':
        return 'Submitted';
      case 'processing':
        return 'Processing';
      case 'completed':
        return 'Completed';
      case 'verified':
        return 'Verified';
      case 'paid':
        return 'Paid';
      case 'failed':
        return 'Failed';
      case 'refunded':
        return 'Refunded';
      default:
        return status.toUpperCase();
    }
  }

  Color _getStatusColor(String? status) {
    if (status == null || status.isEmpty) return Colors.orange;
    
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'submitted':
        return Colors.blue;
      case 'processing':
        return Colors.blue;
      case 'completed':
      case 'verified':
      case 'paid':
        return Colors.green;
      case 'failed':
        return Colors.red;
      case 'refunded':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final orderNumber = payment['orders']?['order_number'] ?? 
                       (payment['custom_designs'] != null ? 'Custom Design' : 'N/A');
    final customerName = payment['orders']?['users']?['full_name'] ?? 
                        payment['orders']?['customers']?['full_name'] ?? 
                        'Unknown';
    final customerEmail = payment['orders']?['users']?['email'] ?? 
                         payment['orders']?['customers']?['email'] ?? 
                         '';
    final isCustomDesign = payment['custom_designs'] != null;
    final currentStatus = payment['payment_status'] as String?;
    final proofImageUrl = payment['proof_image_url'] as String?;

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                const Text(
                  'Payment Details',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(),
          // Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status Card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _getStatusColor(currentStatus).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _getStatusColor(currentStatus).withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: _getStatusColor(currentStatus),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Payment Status',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _getStatusLabel(currentStatus),
                                style: TextStyle(
                                  color: _getStatusColor(currentStatus),
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  // Order Information
                  _buildSectionTitle('Order Information'),
                  const SizedBox(height: 12),
                  _buildDetailRow('Order Number', orderNumber),
                  if (isCustomDesign)
                    _buildDetailRow('Design Title', payment['custom_designs']?['title'] ?? 'N/A'),
                  const SizedBox(height: 16),
                  
                  // Customer Information
                  _buildSectionTitle('Customer Information'),
                  const SizedBox(height: 12),
                  _buildDetailRow('Name', customerName),
                  if (customerEmail.isNotEmpty)
                    _buildDetailRow('Email', customerEmail),
                  const SizedBox(height: 16),
                  
                  // Payment Information
                  _buildSectionTitle('Payment Information'),
                  const SizedBox(height: 12),
                  // For installment payments, show total order amount from orders table
                  if (payment['payment_type'] == 'installment' && payment['orders'] != null)
                    _buildDetailRow(
                      'Total Order Amount',
                      '₱${(payment['orders']?['total_amount'] as num?)?.toStringAsFixed(2) ?? '0.00'}',
                      isBold: true,
                    ),
                  _buildDetailRow(
                    payment['payment_type'] == 'installment' ? 'First Installment Amount' : 'Amount',
                    '₱${(payment['amount'] as num?)?.toStringAsFixed(2) ?? '0.00'}',
                    isBold: payment['payment_type'] != 'installment',
                  ),
                  if (payment['payment_method'] != null)
                    _buildDetailRow(
                      'Payment Method',
                      (payment['payment_method'] as String).toUpperCase(),
                    ),
                  if (payment['payment_type'] != null)
                    _buildDetailRow(
                      'Payment Type',
                      payment['payment_type'] == 'installment'
                          ? 'Installment (${payment['installment_months'] ?? payment['total_installments'] ?? 3} months)'
                          : 'Full Payment',
                    ),
                  if (payment['reference_number'] != null)
                    _buildDetailRow('Reference Number', payment['reference_number']),
                  if (payment['transaction_id'] != null)
                    _buildDetailRow('Transaction ID', payment['transaction_id']),
                  if (payment['payment_gateway'] != null)
                    _buildDetailRow('Payment Gateway', payment['payment_gateway']),
                  if (payment['paid_at'] != null)
                    _buildDetailRow(
                      'Paid At',
                      _formatDate(payment['paid_at']),
                    ),
                  _buildDetailRow(
                    'Created At',
                    _formatDate(payment['created_at']),
                  ),
                  if (proofImageUrl != null && proofImageUrl.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _buildSectionTitle('Proof of Payment'),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () => _showFullScreenProof(context, proofImageUrl),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: AspectRatio(
                            aspectRatio: 4 / 3,
                            child: Image.network(
                              proofImageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) => Container(
                                color: Colors.grey.shade200,
                                alignment: Alignment.center,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.broken_image, size: 32, color: Colors.grey),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Unable to load proof image',
                                      style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tap image to view full screen',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                    ),
                  ],
                  if (payment['payment_data'] != null && payment['payment_data'] is Map)
                    ...[
                      const SizedBox(height: 16),
                      _buildSectionTitle('Additional Payment Data'),
                      const SizedBox(height: 12),
                      ...((payment['payment_data'] as Map).entries.map((entry) => 
                        _buildDetailRow(
                          entry.key.toString(),
                          entry.value.toString(),
                        ),
                      )),
                    ],
                  
                  // Installments Section (if payment type is installment)
                  if (payment['payment_type'] == 'installment' && payment['payment_installments'] != null)
                    ...[
                      const SizedBox(height: 24),
                      _buildSectionTitle('Installment Schedule'),
                      const SizedBox(height: 12),
                      // Add "Verify All" button if there are pending installments
                      if ((payment['payment_installments'] as List).any((inst) => 
                        inst['status'] == 'pending' || inst['status'] == 'overdue'
                      ))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => onVerifyAll(payment['id']),
                              icon: const Icon(Icons.verified, size: 20),
                              label: const Text('Verify All Pending Installments'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                            ),
                          ),
                        ),
                      ...((payment['payment_installments'] as List).map((installment) {
                        return _buildInstallmentCard(
                          context, 
                          installment,
                          paymentStatus: currentStatus,
                          onPaymentStatusUpdate: onStatusUpdate,
                          onInstallmentStatusUpdate: onInstallmentStatusUpdate,
                        );
                      })),
                    ],
                  
                  // Status Update Section (only for non-installment payments)
                  if (payment['payment_type'] != 'installment')
                    ...[
                      const SizedBox(height: 24),
                      if (currentStatus == 'pending' || currentStatus == 'submitted' || currentStatus == 'processing')
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildSectionTitle('Update Status'),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              onPressed: () async => await onStatusUpdate('verified'),
                              icon: const Icon(Icons.check_circle),
                              label: const Text('Verify Payment'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                              ),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: () async => await onStatusUpdate('failed'),
                              icon: const Icon(Icons.cancel),
                              label: const Text('Mark as Failed'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                              ),
                            ),
                          ],
                        ),
                      if (currentStatus == 'verified' || currentStatus == 'completed' || currentStatus == 'paid')
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildSectionTitle('Update Status'),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: () async => await onStatusUpdate('refunded'),
                              icon: const Icon(Icons.refresh),
                              label: const Text('Mark as Refunded'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.orange,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                              ),
                            ),
                          ],
                        ),
                    ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: Colors.black87,
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(dynamic date) {
    if (date == null) return 'N/A';
    try {
      final dateTime = date is String ? DateTime.parse(date) : date as DateTime;
      return '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')} '
          '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return date.toString();
    }
  }

  Widget _buildInstallmentCard(
    BuildContext context, 
    Map<String, dynamic> installment, {
    String? paymentStatus,
    Function(String)? onPaymentStatusUpdate,
    Function(String, String)? onInstallmentStatusUpdate,
  }) {
    final installmentNumber = installment['installment_number'] ?? 0;
    final status = installment['status'] as String? ?? 'pending';
    final amount = installment['amount'] as num? ?? 0;
    final dueDate = installment['due_date'];
    final paidAt = installment['paid_at'];
    final proofImageUrl = installment['proof_image_url'];
    final isFirstInstallment = installmentNumber == 1;
    
    // Map installment status to payment status for display
    String displayStatus = status;
    if (status == 'paid') {
      displayStatus = 'paid';
    } else if (status == 'overdue' || status == 'cancelled') {
      displayStatus = 'failed';
    } else {
      displayStatus = 'pending';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _getStatusColor(displayStatus).withOpacity(0.3),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.purple.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.purple.shade200),
                ),
                child: Text(
                  'Installment $installmentNumber',
                  style: TextStyle(
                    color: Colors.purple.shade700,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _getStatusColor(displayStatus).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _getStatusLabel(displayStatus),
                  style: TextStyle(
                    color: _getStatusColor(displayStatus),
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Amount',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '₱${amount.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
              if (dueDate != null)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Due Date',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatDate(dueDate).split(' ')[0], // Just the date part
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              if (paidAt != null)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Paid At',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatDate(paidAt).split(' ')[0],
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (proofImageUrl != null && proofImageUrl.toString().isNotEmpty) ...[
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => _showFullScreenImage(context, proofImageUrl),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.image, size: 16, color: Colors.blue.shade700),
                    const SizedBox(width: 8),
                    Text(
                      'View Proof',
                      style: TextStyle(
                        color: Colors.blue.shade700,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (installment['reference_number'] != null) ...[
            const SizedBox(height: 8),
            Text(
              'Reference: ${installment['reference_number']}',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 12,
              ),
            ),
          ],
          // Show installment status update buttons for pending/overdue installments OR first installment (if not paid)
          if (onInstallmentStatusUpdate != null && 
              ((status == 'pending' || status == 'overdue') || (isFirstInstallment && status != 'paid'))) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () async => await onInstallmentStatusUpdate(installment['id'], 'paid'),
                    icon: const Icon(Icons.check_circle, size: 18),
                    label: const Text('Verify'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async => await onInstallmentStatusUpdate(installment['id'], 'failed'),
                    icon: const Icon(Icons.cancel, size: 18),
                    label: const Text('Mark Failed'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _showFullScreenProof(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          children: [
            InteractiveViewer(
              child: Center(
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: Colors.black,
                    alignment: Alignment.center,
                    child: const Icon(Icons.broken_image, color: Colors.white, size: 48),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showFullScreenImage(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            InteractiveViewer(
              minScale: 0.5,
              maxScale: 4.0,
              child: Center(
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: Colors.grey.shade900,
                    child: const Center(
                      child: Icon(
                        Icons.image_not_supported,
                        color: Colors.white,
                        size: 64,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

