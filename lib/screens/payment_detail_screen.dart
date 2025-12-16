import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../services/payment_service.dart';
import '../services/storage_service.dart';

class PaymentDetailScreen extends StatefulWidget {
  final String paymentId;

  const PaymentDetailScreen({super.key, required this.paymentId});

  @override
  State<PaymentDetailScreen> createState() => _PaymentDetailScreenState();
}

class _PaymentDetailScreenState extends State<PaymentDetailScreen> {
  final _paymentService = PaymentService();
  final _storageService = StorageService();
  final _imagePicker = ImagePicker();
  final _referenceNumberController = TextEditingController();

  Map<String, dynamic>? _payment;
  bool _isLoading = true;
  String? _error;
  bool _isSubmittingRemaining = false;
  String? _payingInstallmentId; // Track which installment is being paid
  String _selectedPaymentMethod = 'gcash';
  File? _proofImage;
  Uint8List? _proofBytes;

  @override
  void initState() {
    super.initState();
    _loadPayment();
  }

  @override
  void dispose() {
    _referenceNumberController.dispose();
    super.dispose();
  }

  Future<void> _loadPayment() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final payment = await _paymentService.getPaymentById(widget.paymentId);
      if (!mounted) return;
      setState(() {
        _payment = payment;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment Details'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError()
              : _payment == null
                  ? _buildEmpty()
                  : RefreshIndicator(
                      onRefresh: _loadPayment,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        child: _buildContent(),
                      ),
                    ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 64, color: Colors.red),
          const SizedBox(height: 16),
          Text(
            'Failed to load payment',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _error ?? 'Unknown error',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _loadPayment,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.receipt_long, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          Text(
            'Payment not found',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'This payment record may have been removed.',
            style: TextStyle(color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    final payment = _payment!;
    final order = payment['orders'] as Map<String, dynamic>?;
    final installments = (payment['payment_installments'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final isInstallment = (payment['payment_type'] as String?) == 'installment';
    final double remainingBalance = isInstallment ? _calculateRemainingBalance(installments) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSection(
          title: 'Payment Summary',
          icon: Icons.account_balance_wallet,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSummaryRow('Amount Paid', '₱${_formatAmount(payment['amount'])}', isPrimary: true),
              const SizedBox(height: 12),
              _buildSummaryRow('Status', payment['payment_status'] ?? 'pending'),
              _buildSummaryRow('Payment Type', _formatPaymentType(payment['payment_type'] ?? 'full')),
              _buildSummaryRow('Method', _formatPaymentMethod(payment['payment_method'] ?? '')),
              if (payment['created_at'] != null)
                _buildSummaryRow('Created', _formatDateTime(payment['created_at'] as String)),
              if (payment['paid_at'] != null)
                _buildSummaryRow('Paid At', _formatDateTime(payment['paid_at'] as String)),
            ],
          ),
        ),
        if (isInstallment) ...[
          const SizedBox(height: 12),
          Card(
            color: Colors.blueGrey.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.blueGrey.shade700),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Your first installment has already been submitted with this payment.',
                          style: TextStyle(color: Colors.blueGrey.shade800),
                        ),
                      ),
                    ],
                  ),
                  if (remainingBalance > 0) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Remaining balance: ₱${_formatAmount(remainingBalance)}. You can pay it off anytime.',
                      style: TextStyle(
                        color: Colors.blueGrey.shade600,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        _buildSection(
          title: 'Order Information',
          icon: Icons.shopping_bag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSummaryRow('Order Number', order?['order_number'] ?? 'N/A'),
              _buildSummaryRow('Order Status', order?['status'] ?? 'pending'),
              if (order?['total_amount'] != null)
                _buildSummaryRow('Order Total', '₱${_formatAmount(order!['total_amount'])}'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildSection(
          title: 'Payment Details',
          icon: Icons.receipt,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSummaryRow('Reference Number', payment['reference_number'] ?? 'N/A'),
              _buildSummaryRow('Transaction ID', payment['transaction_id'] ?? 'N/A'),
              _buildSummaryRow('Installments', '${payment['installment_months'] ?? 1} month(s)'),
            ],
          ),
        ),
        if (payment['proof_image_url'] != null && (payment['proof_image_url'] as String).isNotEmpty) ...[
          const SizedBox(height: 16),
          _buildSection(
            title: 'Proof of Payment',
            icon: Icons.image,
            child: GestureDetector(
              onTap: () => _showFullScreenProof(payment['proof_image_url'] as String),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  payment['proof_image_url'] as String,
                  height: 200,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    height: 200,
                    color: Colors.grey.shade200,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.broken_image, size: 40, color: Colors.grey),
                        SizedBox(height: 8),
                        Text('Unable to load image'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
        if (installments.isNotEmpty) ...[
          const SizedBox(height: 16),
          _buildSection(
            title: 'Installment Schedule',
            icon: Icons.calendar_month,
            child: Column(
              children: installments
                  .map(
                    (installment) => _buildInstallmentCard(installment),
                  )
                  .toList(),
            ),
          ),
        ],
        if (isInstallment && remainingBalance > 0) ...[
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _isSubmittingRemaining ? null : () => _showPayRemainingDialog(remainingBalance),
            icon: _isSubmittingRemaining
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Icon(Icons.payments_outlined),
            label: Text(
              _isSubmittingRemaining
                  ? 'Submitting...'
                  : 'Pay Remaining Balance (₱${_formatAmount(remainingBalance)})',
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.brown.shade700,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildInstallmentCard(Map<String, dynamic> installment) {
    final installmentNumber = installment['installment_number'] as int? ?? 0;
    final status = (installment['status'] as String?)?.toLowerCase() ?? 'pending';
    final amount = (installment['amount'] as num?)?.toDouble() ?? 0;
    final dueDate = installment['due_date'] as String?;
    final installmentId = installment['id'] as String?;
    final isPaid = status == 'submitted' || status == 'paid' || status == 'completed';
    final isFirstInstallment = installmentNumber == 1;
    final isPayingThis = _payingInstallmentId == installmentId;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isPaid ? Colors.green.shade200 : Colors.grey.shade300,
          width: isPaid ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: isPaid ? Colors.green.shade100 : Colors.brown.shade100,
                  child: Text(
                    '$installmentNumber',
                    style: TextStyle(
                      color: isPaid ? Colors.green.shade700 : Colors.brown.shade700,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '₱${_formatAmount(amount)}',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.brown.shade800,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: _getStatusColor(status).withOpacity(0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              status.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: _getStatusColor(status),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (dueDate != null) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Icons.calendar_today, size: 14, color: Colors.grey.shade600),
                            const SizedBox(width: 4),
                            Text(
                              'Due: ${_formatDate(dueDate)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (isFirstInstallment) ...[
                        const SizedBox(height: 4),
                        Text(
                          'First installment (submitted)',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.green.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (!isPaid) ...[
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: isPayingThis
                      ? null
                      : () => _showPayInstallmentDialog(installment),
                  icon: isPayingThis
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.payment),
                  label: Text(
                    isPayingThis ? 'Processing...' : 'Pay Now',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.brown.shade700,
                    side: BorderSide(color: Colors.brown.shade700),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.brown.shade600),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.brown.shade700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool isPrimary = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: isPrimary ? 18 : 14,
                fontWeight: isPrimary ? FontWeight.bold : FontWeight.w600,
                color: isPrimary ? Colors.brown.shade800 : Colors.grey.shade800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatAmount(dynamic value) {
    final amount = (value as num?)?.toDouble() ?? 0;
    return amount.toStringAsFixed(2);
  }

  String _formatPaymentType(String type) {
    return type == 'installment' ? 'Installment Plan' : 'Full Payment';
  }

  String _formatPaymentMethod(String method) {
    if (method.isEmpty) return 'N/A';
    return method
        .split('_')
        .map((word) => word.isEmpty ? '' : word[0].toUpperCase() + word.substring(1))
        .join(' ');
  }

  String _formatDateTime(String date) {
    try {
      return DateFormat('MMM d, yyyy • h:mm a').format(DateTime.parse(date).toLocal());
    } catch (_) {
      return date;
    }
  }

  String _formatDate(String? date) {
    if (date == null) return 'N/A';
    try {
      return DateFormat('MMM d, yyyy').format(DateTime.parse(date).toLocal());
    } catch (_) {
      return date;
    }
  }

  Color _getStatusColor(String? status) {
    switch (status?.toLowerCase()) {
      case 'paid':
      case 'completed':
      case 'submitted':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'failed':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  void _showFullScreenProof(String imageUrl) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4,
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.broken_image,
                    size: 120,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 30),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _calculateRemainingBalance(List<Map<String, dynamic>> installments) {
    double total = 0;
    for (final installment in installments) {
      final status = (installment['status'] as String?)?.toLowerCase() ?? '';
      if (status == 'submitted' || status == 'paid' || status == 'completed') {
        continue;
      }
      total += (installment['amount'] as num?)?.toDouble() ?? 0;
    }
    return total;
  }

  Future<void> _showPayRemainingDialog(double remainingBalance) async {
    _referenceNumberController.clear();
    _proofImage = null;
    _proofBytes = null;
    _selectedPaymentMethod = 'gcash';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> pickImage() async {
              try {
                final picked = await _imagePicker.pickImage(
                  source: ImageSource.gallery,
                  maxWidth: 1920,
                  maxHeight: 1920,
                  imageQuality: 85,
                );
                if (picked != null) {
                  if (kIsWeb) {
                    final bytes = await picked.readAsBytes();
                    setModalState(() {
                      _proofBytes = bytes;
                      _proofImage = null;
                    });
                  } else {
                    setModalState(() {
                      _proofImage = File(picked.path);
                      _proofBytes = null;
                    });
                  }
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error picking image: $e')),
                  );
                }
              }
            }

            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                  top: 24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                  Center(
                    child: Container(
                      width: 60,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Pay Remaining Balance',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.brown.shade700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Amount: ₱${_formatAmount(remainingBalance)}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Reference Number *',
                    style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey.shade800),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _referenceNumberController,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: 'Enter transaction reference number',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Payment Method *',
                    style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey.shade800),
                  ),
                  RadioListTile<String>(
                    title: const Text('GCash'),
                    value: 'gcash',
                    groupValue: _selectedPaymentMethod,
                    onChanged: (value) => setModalState(() => _selectedPaymentMethod = value!),
                  ),
                  RadioListTile<String>(
                    title: const Text('Maya'),
                    value: 'maya',
                    groupValue: _selectedPaymentMethod,
                    onChanged: (value) => setModalState(() => _selectedPaymentMethod = value!),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Proof of Payment *',
                    style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey.shade800),
                  ),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: pickImage,
                    child: Container(
                      height: 180,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(12),
                        color: Colors.grey.shade50,
                      ),
                      child: _proofBytes != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(11),
                              child: Image.memory(_proofBytes!, fit: BoxFit.cover),
                            )
                          : _proofImage != null
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(11),
                                  child: Image.file(_proofImage!, fit: BoxFit.cover),
                                )
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.add_photo_alternate, size: 48, color: Colors.grey.shade400),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Tap to upload proof of payment',
                                      style: TextStyle(color: Colors.grey.shade600),
                                    ),
                                  ],
                                ),
                    ),
                  ),
                  const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isSubmittingRemaining
                            ? null
                            : () => _submitRemainingPayment(setModalState, remainingBalance),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.brown.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: _isSubmittingRemaining
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : const Text('Submit Payment'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showPayInstallmentDialog(Map<String, dynamic> installment) async {
    final installmentId = installment['id'] as String?;
    final amount = (installment['amount'] as num?)?.toDouble() ?? 0;
    final installmentNumber = installment['installment_number'] as int? ?? 0;

    if (installmentId == null) return;

    _referenceNumberController.clear();
    _proofImage = null;
    _proofBytes = null;
    _selectedPaymentMethod = 'gcash';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> pickImage() async {
              try {
                final picked = await _imagePicker.pickImage(
                  source: ImageSource.gallery,
                  maxWidth: 1920,
                  maxHeight: 1920,
                  imageQuality: 85,
                );
                if (picked != null) {
                  if (kIsWeb) {
                    final bytes = await picked.readAsBytes();
                    setModalState(() {
                      _proofBytes = bytes;
                      _proofImage = null;
                    });
                  } else {
                    setModalState(() {
                      _proofImage = File(picked.path);
                      _proofBytes = null;
                    });
                  }
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error picking image: $e')),
                  );
                }
              }
            }

            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                  top: 24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 60,
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Pay Installment #$installmentNumber',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.brown.shade700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Amount: ₱${_formatAmount(amount)}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Reference Number *',
                      style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey.shade800),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _referenceNumberController,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: 'Enter transaction reference number',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Payment Method *',
                      style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey.shade800),
                    ),
                    RadioListTile<String>(
                      title: const Text('GCash'),
                      value: 'gcash',
                      groupValue: _selectedPaymentMethod,
                      onChanged: (value) => setModalState(() => _selectedPaymentMethod = value!),
                    ),
                    RadioListTile<String>(
                      title: const Text('Maya'),
                      value: 'maya',
                      groupValue: _selectedPaymentMethod,
                      onChanged: (value) => setModalState(() => _selectedPaymentMethod = value!),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Proof of Payment *',
                      style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey.shade800),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: pickImage,
                      child: Container(
                        height: 180,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(12),
                          color: Colors.grey.shade50,
                        ),
                        child: _proofBytes != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(11),
                                child: Image.memory(_proofBytes!, fit: BoxFit.cover),
                              )
                            : _proofImage != null
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(11),
                                    child: Image.file(_proofImage!, fit: BoxFit.cover),
                                  )
                                : Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.add_photo_alternate, size: 48, color: Colors.grey.shade400),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Tap to upload proof of payment',
                                        style: TextStyle(color: Colors.grey.shade600),
                                      ),
                                    ],
                                  ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _payingInstallmentId != null
                            ? null
                            : () => _submitInstallmentPayment(setModalState, installmentId, amount),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.brown.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: _payingInstallmentId == installmentId
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : const Text('Submit Payment'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _submitInstallmentPayment(
    StateSetter setModalState,
    String installmentId,
    double amount,
  ) async {
    if (_referenceNumberController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter reference number'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_proofImage == null && _proofBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload proof of payment'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setModalState(() => _payingInstallmentId = installmentId);
    setState(() => _payingInstallmentId = installmentId);

    try {
      String proofUrl;
      if (kIsWeb && _proofBytes != null) {
        final fileName = '${DateTime.now().millisecondsSinceEpoch}_proof.jpg';
        proofUrl = await _storageService.uploadImageBytes(
          bytes: _proofBytes!,
          bucketName: 'payment-proofs',
          filePath: 'proofs/$fileName',
        );
      } else if (_proofImage != null) {
        proofUrl = await _storageService.uploadPaymentProof(_proofImage!);
      } else {
        throw Exception('No proof image selected');
      }

      await _paymentService.payIndividualInstallment(
        paymentId: widget.paymentId,
        installmentId: installmentId,
        paymentMethod: _selectedPaymentMethod,
        referenceNumber: _referenceNumberController.text.trim(),
        proofImageUrl: proofUrl,
      );

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Installment payment submitted for ₱${_formatAmount(amount)}'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadPayment();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error submitting payment: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setModalState(() => _payingInstallmentId = null);
        setState(() => _payingInstallmentId = null);
      }
    }
  }

  Future<void> _submitRemainingPayment(StateSetter setModalState, double remainingBalance) async {
    if (_referenceNumberController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter reference number'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_proofImage == null && _proofBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload proof of payment'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setModalState(() => _isSubmittingRemaining = true);
    setState(() => _isSubmittingRemaining = true);

    try {
      String proofUrl;
      if (kIsWeb && _proofBytes != null) {
        final fileName = '${DateTime.now().millisecondsSinceEpoch}_proof.jpg';
        proofUrl = await _storageService.uploadImageBytes(
          bytes: _proofBytes!,
          bucketName: 'payment-proofs',
          filePath: 'proofs/$fileName',
        );
      } else if (_proofImage != null) {
        proofUrl = await _storageService.uploadPaymentProof(_proofImage!);
      } else {
        throw Exception('No proof image selected');
      }

      await _paymentService.payRemainingBalance(
        paymentId: widget.paymentId,
        paymentMethod: _selectedPaymentMethod,
        referenceNumber: _referenceNumberController.text.trim(),
        proofImageUrl: proofUrl,
      );

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Remaining balance submitted for ₱${_formatAmount(remainingBalance)}'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadPayment();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error submitting payment: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setModalState(() => _isSubmittingRemaining = false);
        setState(() => _isSubmittingRemaining = false);
      }
    }
  }
}

