import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../services/custom_design_service.dart';
import '../services/address_service.dart';
import '../services/order_service.dart';
import '../services/storage_service.dart';
import 'address_form_screen.dart';
import 'custom_design_detail_screen.dart';

class CustomDesignCheckoutScreen extends StatefulWidget {
  final String designId;

  const CustomDesignCheckoutScreen({
    super.key,
    required this.designId,
  });

  @override
  State<CustomDesignCheckoutScreen> createState() => _CustomDesignCheckoutScreenState();
}

class _CustomDesignCheckoutScreenState extends State<CustomDesignCheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _customDesignService = CustomDesignService();
  final _addressService = AddressService();
  final _orderService = OrderService();
  final _storageService = StorageService();
  final _imagePicker = ImagePicker();

  Map<String, dynamic>? _design;
  Map<String, dynamic>? _selectedAddress;
  Map<String, dynamic>? _qrCode;
  bool _isLoading = true;
  bool _isProcessing = false;
  File? _proofImage;

  // Payment options
  String _paymentPlan = 'full'; // 'full' or 'installment_3months'
  String _paymentMethod = 'gcash'; // 'gcash' or 'maya'

  // Controllers
  final _referenceNumberController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _referenceNumberController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final design = await _customDesignService.getCustomDesignById(widget.designId);
      final defaultAddress = await _addressService.getDefaultAddress();
      final qrCode = await _orderService.getPaymentQRCode(_paymentMethod);

      setState(() {
        _design = design;
        _selectedAddress = defaultAddress;
        _qrCode = qrCode;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading data: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadQRCode() async {
    try {
      final qrCode = await _orderService.getPaymentQRCode(_paymentMethod);
      setState(() {
        _qrCode = qrCode;
      });
    } catch (e) {
      // QR code not found, that's okay
    }
  }

  void _showFullScreenQRCode(String imageUrl) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4.0,
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.qr_code,
                    size: 300,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(
                  Icons.close,
                  color: Colors.white,
                  size: 30,
                ),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            Positioned(
              bottom: 20,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Pinch to zoom • Tap outside to close',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickProofImage() async {
    try {
      final pickedFile = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );

      if (pickedFile != null) {
        setState(() {
          _proofImage = File(pickedFile.path);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error picking image: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _submitPayment() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedAddress == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a delivery address'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_proofImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload payment proof'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    try {
      // Upload payment proof
      final proofImageUrl = await _storageService.uploadPaymentProof(_proofImage!);

      // Prepare shipping address
      Map<String, dynamic>? shippingAddress;
      if (_selectedAddress != null) {
        shippingAddress = {
          'address_id': _selectedAddress!['id'],
          'full_name': _selectedAddress!['full_name'] ?? '',
          'phone': _selectedAddress!['phone_number'] ?? '',
          'address_line1': _selectedAddress!['address_line1'] ?? '',
          'address_line2': _selectedAddress!['address_line2'],
          'city': _selectedAddress!['city'] ?? '',
          'state': _selectedAddress!['state'] ?? '',
          'postal_code': _selectedAddress!['postal_code'] ?? '',
          'country': _selectedAddress!['country'] ?? 'PH',
        };
      }
      
      // Create payment with reference number and proof
      await _customDesignService.createCustomDesignPayment(
        widget.designId,
        _paymentMethod,
        _paymentPlan,
        _referenceNumberController.text.trim(),
        proofImageUrl,
        shippingAddress,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment submitted successfully! We will verify your payment and update the status.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 4),
          ),
        );
        
        // Navigate back to design detail
        Navigator.of(context).popUntil((route) => route.isFirst || route.settings.name == '/home');
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => CustomDesignDetailScreen(designId: widget.designId),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error submitting payment: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_design == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: const Center(child: Text('Design not found')),
      );
    }

    final finalPrice = _design!['final_price'] as num? ?? _design!['estimated_price'] as num?;
    final installmentAmount = _paymentPlan == 'installment_3months' && finalPrice != null
        ? finalPrice.toDouble() / 3
        : finalPrice?.toDouble() ?? 0.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Checkout'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Design Summary
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _design!['title'] ?? 'Custom Design',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Estimated Price Display (showing if higher or lower)
                      if (_design!['estimated_price'] != null && finalPrice != null) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Estimated Price:'),
                            Text(
                              '₱${(_design!['estimated_price'] as num).toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Final Price:'),
                            Text(
                              '₱${finalPrice.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: finalPrice > (_design!['estimated_price'] as num)
                                    ? Colors.orange
                                    : finalPrice < (_design!['estimated_price'] as num)
                                        ? Colors.green
                                        : Colors.blue,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: finalPrice > (_design!['estimated_price'] as num)
                                ? Colors.orange.shade50
                                : finalPrice < (_design!['estimated_price'] as num)
                                    ? Colors.green.shade50
                                    : Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: finalPrice > (_design!['estimated_price'] as num)
                                  ? Colors.orange.shade300
                                  : finalPrice < (_design!['estimated_price'] as num)
                                      ? Colors.green.shade300
                                      : Colors.blue.shade300,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                finalPrice > (_design!['estimated_price'] as num)
                                    ? Icons.trending_up
                                    : finalPrice < (_design!['estimated_price'] as num)
                                        ? Icons.trending_down
                                        : Icons.remove,
                                color: finalPrice > (_design!['estimated_price'] as num)
                                    ? Colors.orange.shade700
                                    : finalPrice < (_design!['estimated_price'] as num)
                                        ? Colors.green.shade700
                                        : Colors.blue.shade700,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  finalPrice > (_design!['estimated_price'] as num)
                                      ? 'Price increased by ₱${(finalPrice - (_design!['estimated_price'] as num)).toStringAsFixed(2)} from estimate'
                                      : finalPrice < (_design!['estimated_price'] as num)
                                          ? 'Price decreased by ₱${((_design!['estimated_price'] as num) - finalPrice).toStringAsFixed(2)} from estimate'
                                          : 'Price matches the estimated price',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: finalPrice > (_design!['estimated_price'] as num)
                                        ? Colors.orange.shade700
                                        : finalPrice < (_design!['estimated_price'] as num)
                                            ? Colors.green.shade700
                                            : Colors.blue.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Total Amount:'),
                            Text(
                              '₱${finalPrice?.toStringAsFixed(2) ?? '0.00'}',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.green,
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (_paymentPlan == 'installment_3months') ...[
                        const SizedBox(height: 8),
                        Text(
                          'Per Month: ₱${installmentAmount.toStringAsFixed(2)} (3 months)',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Delivery Address Section
              _buildSectionHeader('Delivery Address', Icons.location_on),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_selectedAddress != null) ...[
                        _buildAddressCard(_selectedAddress!),
                        const SizedBox(height: 12),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                // Show address selection dialog
                                final addresses = await _addressService.getUserAddresses();
                                if (addresses.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('No addresses available. Please add an address first.'),
                                      backgroundColor: Colors.orange,
                                    ),
                                  );
                                  return;
                                }

                                final selected = await showDialog<Map<String, dynamic>>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: const Text('Select Address'),
                                    content: SizedBox(
                                      width: double.maxFinite,
                                      child: ListView.builder(
                                        shrinkWrap: true,
                                        itemCount: addresses.length,
                                        itemBuilder: (context, index) {
                                          final address = addresses[index];
                                          final isDefault = address['is_default'] == true;
                                          return ListTile(
                                            title: Text(address['label'] ?? 'Address'),
                                            subtitle: Text(
                                              '${address['address_line1'] ?? ''}, ${address['city'] ?? ''}',
                                            ),
                                            trailing: isDefault
                                                ? Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.green.shade100,
                                                      borderRadius: BorderRadius.circular(4),
                                                    ),
                                                    child: Text(
                                                      'DEFAULT',
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.bold,
                                                        color: Colors.green.shade700,
                                                      ),
                                                    ),
                                                  )
                                                : null,
                                            onTap: () => Navigator.pop(context, address),
                                          );
                                        },
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: const Text('Cancel'),
                                      ),
                                    ],
                                  ),
                                );

                                if (selected != null) {
                                  setState(() {
                                    _selectedAddress = selected;
                                  });
                                }
                              },
                              icon: const Icon(Icons.list),
                              label: const Text('Select Address'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                final result = await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => const AddressFormScreen(),
                                  ),
                                );
                                if (result == true) {
                                  // Reload to get updated default address
                                  final defaultAddress = await _addressService.getDefaultAddress();
                                  setState(() {
                                    _selectedAddress = defaultAddress;
                                  });
                                }
                              },
                              icon: const Icon(Icons.add),
                              label: const Text('Add New'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Payment Plan Section
              _buildSectionHeader('Payment Plan', Icons.payment),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      RadioListTile<String>(
                        title: const Text('Full Payment'),
                        subtitle: Text('Pay ₱${finalPrice?.toStringAsFixed(2) ?? '0.00'} now'),
                        value: 'full',
                        groupValue: _paymentPlan,
                        onChanged: (value) {
                          setState(() {
                            _paymentPlan = value!;
                          });
                        },
                      ),
                      RadioListTile<String>(
                        title: const Text('3-Month Installment'),
                        subtitle: Text(
                          'Pay ₱${installmentAmount.toStringAsFixed(2)} per month for 3 months',
                        ),
                        value: 'installment_3months',
                        groupValue: _paymentPlan,
                        onChanged: (value) {
                          setState(() {
                            _paymentPlan = value!;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),

              // Installment Schedule (only show if installment is selected)
              if (_paymentPlan == 'installment_3months' && finalPrice != null) ...[
                const SizedBox(height: 16),
                Card(
                  color: Colors.blue.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.calendar_today, color: Colors.blue.shade700, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'Installment Schedule',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue.shade700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ...List.generate(3, (index) {
                          final today = DateTime.now();
                          final dueDate = DateTime(today.year, today.month + index + 1, today.day);
                          final dateFormat = DateFormat('MMMM dd, yyyy');
                          final isFirst = index == 0;
                          
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isFirst ? Colors.green.shade300 : Colors.grey.shade300,
                                width: isFirst ? 2 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: isFirst ? Colors.green.shade100 : Colors.blue.shade100,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Text(
                                      '${index + 1}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: isFirst ? Colors.green.shade700 : Colors.blue.shade700,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Month ${index + 1}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        dateFormat.format(dueDate),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '₱${installmentAmount.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: isFirst ? Colors.green.shade700 : Colors.blue.shade700,
                                  ),
                                ),
                                if (isFirst) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade100,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      'First Payment',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green.shade700,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade100,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.info_outline, size: 16, color: Colors.blue.shade700),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Total amount: ₱${finalPrice.toStringAsFixed(2)} (₱${installmentAmount.toStringAsFixed(2)} × 3 months)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.blue.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // Payment Method Section
              _buildSectionHeader('Payment Method', Icons.qr_code),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      RadioListTile<String>(
                        title: const Text('GCash'),
                        value: 'gcash',
                        groupValue: _paymentMethod,
                        onChanged: (value) {
                          setState(() {
                            _paymentMethod = value!;
                          });
                          _loadQRCode();
                        },
                      ),
                      RadioListTile<String>(
                        title: const Text('Maya'),
                        value: 'maya',
                        groupValue: _paymentMethod,
                        onChanged: (value) {
                          setState(() {
                            _paymentMethod = value!;
                          });
                          _loadQRCode();
                        },
                      ),
                    ],
                  ),
                ),
              ),

              // QR Code Display
              if (_qrCode != null && _qrCode!['qr_code_image_url'] != null) ...[
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Text(
                          'Scan ${_paymentMethod.toUpperCase()} QR Code',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        GestureDetector(
                          onTap: () => _showFullScreenQRCode(_qrCode!['qr_code_image_url']),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Stack(
                              children: [
                                Image.network(
                                  _qrCode!['qr_code_image_url'],
                                  width: 200,
                                  height: 200,
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) => const Icon(
                                    Icons.qr_code,
                                    size: 200,
                                  ),
                                ),
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Icon(
                                      Icons.fullscreen,
                                      color: Colors.white,
                                      size: 16,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Tap to enlarge',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                        if (_qrCode!['account_name'] != null || _qrCode!['account_number'] != null) ...[
                          const SizedBox(height: 12),
                          if (_qrCode!['account_name'] != null)
                            Text('Account: ${_qrCode!['account_name']}'),
                          if (_qrCode!['account_number'] != null)
                            Text('Number: ${_qrCode!['account_number']}'),
                        ],
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // Reference Number
              _buildSectionHeader('Payment Details', Icons.receipt),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _referenceNumberController,
                        decoration: const InputDecoration(
                          labelText: 'Reference Number *',
                          hintText: 'Enter transaction reference number',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.numbers),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter reference number';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Payment Proof
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Payment Proof *',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_proofImage != null) ...[
                        Container(
                          height: 200,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              _proofImage!,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _pickProofImage,
                                icon: const Icon(Icons.change_circle),
                                label: const Text('Change Image'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  setState(() {
                                    _proofImage = null;
                                  });
                                },
                                icon: const Icon(Icons.delete),
                                label: const Text('Remove'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.red,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else
                        OutlinedButton.icon(
                          onPressed: _pickProofImage,
                          icon: const Icon(Icons.upload_file),
                          label: const Text('Upload Payment Proof'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 32),

              // Submit Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isProcessing ? null : _submitPayment,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isProcessing
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text(
                          'Submit Payment',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: Colors.brown.shade700),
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
    );
  }

  Widget _buildAddressCard(Map<String, dynamic> address) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  address['label'] ?? 'Address',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              if (address['is_default'] == true)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.green.shade100,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'DEFAULT',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.green.shade700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(address['full_name'] ?? ''),
          if (address['phone_number'] != null)
            Text(address['phone_number']),
          const SizedBox(height: 4),
          Text(address['address_line1'] ?? ''),
          if (address['address_line2'] != null)
            Text(address['address_line2']),
          Text(
            '${address['city'] ?? ''}, ${address['state'] ?? ''} ${address['postal_code'] ?? ''}',
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              TextButton.icon(
                onPressed: () async {
                  final result = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => AddressFormScreen(address: address),
                    ),
                  );
                  if (result == true) {
                    _loadData();
                  }
                },
                icon: const Icon(Icons.edit, size: 16),
                label: const Text('Edit'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
              TextButton.icon(
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Delete Address'),
                      content: const Text('Are you sure you want to delete this address?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          style: TextButton.styleFrom(foregroundColor: Colors.red),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  );

                  if (confirmed == true) {
                    try {
                      await _addressService.deleteAddress(address['id']);
                      _loadData();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Address deleted successfully'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Error: ${e.toString()}'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  }
                },
                icon: const Icon(Icons.delete, size: 16),
                label: const Text('Delete'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.red,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

