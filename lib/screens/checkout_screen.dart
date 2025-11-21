import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../services/cart_service.dart';
import '../services/order_service.dart';
import '../services/profile_service.dart';
import '../services/storage_service.dart';
import 'order_tracking_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _cartService = CartService();
  final _orderService = OrderService();
  final _profileService = ProfileService();
  final _storageService = StorageService();
  final _imagePicker = ImagePicker();

  Map<String, dynamic>? _cart;
  Map<String, dynamic>? _profile;
  Map<String, dynamic>? _qrCode;
  bool _isLoading = true;
  bool _isPlacingOrder = false;
  bool _useSameAddress = true;
  File? _proofImage;

  // Payment options
  String _paymentType = 'full'; // 'full' or 'installment'
  int _installmentMonths = 3;
  String _paymentMethod = 'gcash'; // 'gcash' or 'maya'

  // Controllers
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _stateController = TextEditingController();
  final _postalCodeController = TextEditingController();
  final _countryController = TextEditingController();

  // Billing address controllers
  final _billingFullNameController = TextEditingController();
  final _billingAddressController = TextEditingController();
  final _billingCityController = TextEditingController();
  final _billingStateController = TextEditingController();
  final _billingPostalCodeController = TextEditingController();
  final _billingCountryController = TextEditingController();

  final _notesController = TextEditingController();
  final _referenceNumberController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _postalCodeController.dispose();
    _countryController.dispose();
    _billingFullNameController.dispose();
    _billingAddressController.dispose();
    _billingCityController.dispose();
    _billingStateController.dispose();
    _billingPostalCodeController.dispose();
    _billingCountryController.dispose();
    _notesController.dispose();
    _referenceNumberController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final cart = await _cartService.getCart();
      final profile = await _profileService.getProfile();
      final qrCode = await _orderService.getPaymentQRCode(_paymentMethod);

      setState(() {
        _cart = cart;
        _profile = profile;
        _qrCode = qrCode;
        _populateFields();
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

  void _populateFields() {
    if (_profile != null) {
      _fullNameController.text = _profile!['full_name'] ?? '';
      _phoneController.text = _profile!['phone_number'] ?? '';
      _addressController.text = _profile!['address'] ?? '';
      _cityController.text = _profile!['city'] ?? '';
      _stateController.text = _profile!['state'] ?? '';
      _postalCodeController.text = _profile!['postal_code'] ?? '';
      _countryController.text = _profile!['country'] ?? 'US';

      if (_useSameAddress) {
        _billingFullNameController.text = _fullNameController.text;
        _billingAddressController.text = _addressController.text;
        _billingCityController.text = _cityController.text;
        _billingStateController.text = _stateController.text;
        _billingPostalCodeController.text = _postalCodeController.text;
        _billingCountryController.text = _countryController.text;
      }
    }
  }

  Future<void> _pickProofImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() {
          _proofImage = File(image.path);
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

  Future<void> _placeOrder() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_cart == null || (_cart!['cart_items'] as List?)?.isEmpty == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your cart is empty'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_referenceNumberController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter reference number'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_proofImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload proof of payment'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isPlacingOrder = true;
    });

    try {
      final subtotal = _cartService.calculateCartTotal(_cart!);
      final tax = subtotal * 0.1;
      final shippingCost = 0.0;
      final totalAmount = subtotal + tax + shippingCost;

      // Upload proof image
      String? proofImageUrl;
      try {
        proofImageUrl = await _storageService.uploadPaymentProof(_proofImage!);
      } catch (e) {
        throw Exception('Failed to upload proof image: ${e.toString()}');
      }

      // Prepare shipping address
      final shippingAddress = {
        'full_name': _fullNameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'address': _addressController.text.trim(),
        'city': _cityController.text.trim(),
        'state': _stateController.text.trim(),
        'postal_code': _postalCodeController.text.trim(),
        'country': _countryController.text.trim(),
      };

      // Prepare billing address
      Map<String, dynamic>? billingAddress;
      if (!_useSameAddress) {
        billingAddress = {
          'full_name': _billingFullNameController.text.trim(),
          'address': _billingAddressController.text.trim(),
          'city': _billingCityController.text.trim(),
          'state': _billingStateController.text.trim(),
          'postal_code': _billingPostalCodeController.text.trim(),
          'country': _billingCountryController.text.trim(),
        };
      }

      // Create order
      final order = await _orderService.createOrder(
        shippingAddress: shippingAddress,
        billingAddress: billingAddress,
        subtotal: subtotal,
        tax: tax,
        shippingCost: shippingCost,
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      );

      // Create payment record
      await _orderService.createPayment(
        orderId: order['id'] as String,
        amount: totalAmount,
        paymentMethod: _paymentMethod,
        paymentType: _paymentType,
        installmentMonths: _installmentMonths,
        referenceNumber: _referenceNumberController.text.trim(),
        proofImageUrl: proofImageUrl,
      );

      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (context) => OrderTrackingScreen(orderId: order['id'] as String),
          ),
          (route) => route.settings.name == '/home' || route.isFirst,
        );

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order placed successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error placing order: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() {
        _isPlacingOrder = false;
      });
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

    if (_cart == null || (_cart!['cart_items'] as List?)?.isEmpty == true) {
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: const Center(
          child: Text('Your cart is empty'),
        ),
      );
    }

    final items = _cart!['cart_items'] as List? ?? [];
    final subtotal = _cartService.calculateCartTotal(_cart!);
    final tax = subtotal * 0.1;
    final shippingCost = 0.0;
    final total = subtotal + tax + shippingCost;
    final paymentAmount = _paymentType == 'full' ? total : (total / _installmentMonths);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Checkout'),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Order Summary
              _buildSectionHeader('Order Summary', Icons.receipt),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      ...items.map((item) {
                        final furniture = item['furniture'] as Map<String, dynamic>?;
                        final quantity = item['quantity'] as int? ?? 1;
                        final price = (furniture?['price'] as num?)?.toDouble() ?? 0.0;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${furniture?['name'] ?? 'Unknown'} x$quantity',
                                  style: const TextStyle(fontSize: 14),
                                ),
                              ),
                              Text(
                                '\$${(price * quantity).toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const Divider(),
                      _buildSummaryRow('Subtotal', subtotal),
                      _buildSummaryRow('Tax (10%)', tax),
                      _buildSummaryRow('Shipping', shippingCost),
                      const Divider(),
                      _buildSummaryRow('Total', total, isTotal: true),
                      if (_paymentType == 'installment') ...[
                        const Divider(),
                        _buildSummaryRow('Payment Plan', '$_installmentMonths months', isTotal: false),
                        _buildSummaryRow('Amount per Payment', paymentAmount, isTotal: false),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Shipping Address
              _buildSectionHeader('Shipping Address', Icons.local_shipping),
              const SizedBox(height: 12),
              _buildAddressForm(isBilling: false),

              const SizedBox(height: 24),

              // Billing Address
              _buildSectionHeader('Billing Address', Icons.payment),
              const SizedBox(height: 12),
              CheckboxListTile(
                title: const Text('Same as shipping address'),
                value: _useSameAddress,
                onChanged: (value) {
                  setState(() {
                    _useSameAddress = value ?? true;
                    if (_useSameAddress) {
                      _populateFields();
                    }
                  });
                },
              ),
              if (!_useSameAddress) _buildAddressForm(isBilling: true),

              const SizedBox(height: 24),

              // Payment Type
              _buildSectionHeader('Payment Type', Icons.payment),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    RadioListTile<String>(
                      title: const Text('Full Payment'),
                      subtitle: Text('\$${total.toStringAsFixed(2)}'),
                      value: 'full',
                      groupValue: _paymentType,
                      onChanged: (value) {
                        setState(() {
                          _paymentType = value!;
                        });
                      },
                    ),
                    RadioListTile<String>(
                      title: const Text('Installment'),
                      subtitle: Text('Pay in ${_installmentMonths} months - \$${paymentAmount.toStringAsFixed(2)} per month'),
                      value: 'installment',
                      groupValue: _paymentType,
                      onChanged: (value) {
                        setState(() {
                          _paymentType = value!;
                        });
                      },
                    ),
                    if (_paymentType == 'installment') ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Row(
                          children: [
                            const Text('Number of months: '),
                            Expanded(
                              child: Slider(
                                value: _installmentMonths.toDouble(),
                                min: 3,
                                max: 12,
                                divisions: 9,
                                label: '$_installmentMonths months',
                                onChanged: (value) {
                                  setState(() {
                                    _installmentMonths = value.toInt();
                                  });
                                },
                              ),
                            ),
                            Text('$_installmentMonths'),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Installment Schedule (only show if installment is selected)
              if (_paymentType == 'installment' && total > 0) ...[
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
                        ...List.generate(_installmentMonths, (index) {
                          final today = DateTime.now();
                          final dueDate = DateTime(today.year, today.month + index + 1, today.day);
                          final dateFormat = DateFormat('MMMM dd, yyyy');
                          final isFirst = index == 0;
                          final monthlyAmount = total / _installmentMonths;
                          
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
                                  '\$${monthlyAmount.toStringAsFixed(2)}',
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
                                  'Total amount: \$${total.toStringAsFixed(2)} (\$${(total / _installmentMonths).toStringAsFixed(2)} × $_installmentMonths months)',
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

              // Payment Method
              _buildSectionHeader('Payment Method', Icons.qr_code),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    RadioListTile<String>(
                      title: const Text('GCash'),
                      value: 'gcash',
                      groupValue: _paymentMethod,
                      onChanged: (value) {
                        setState(() {
                          _paymentMethod = value!;
                          _loadQRCode();
                        });
                      },
                    ),
                    RadioListTile<String>(
                      title: const Text('Maya'),
                      value: 'maya',
                      groupValue: _paymentMethod,
                      onChanged: (value) {
                        setState(() {
                          _paymentMethod = value!;
                          _loadQRCode();
                        });
                      },
                    ),
                  ],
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
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.brown.shade700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        GestureDetector(
                          onTap: () => _showFullScreenQRCode(_qrCode!['qr_code_image_url']),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Stack(
                              children: [
                                Image.network(
                                  _qrCode!['qr_code_image_url'],
                                  width: 250,
                                  height: 250,
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) => const Icon(
                                    Icons.qr_code,
                                    size: 250,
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
              _buildSectionHeader('Payment Details', Icons.receipt_long),
              const SizedBox(height: 12),
              TextFormField(
                controller: _referenceNumberController,
                decoration: InputDecoration(
                  labelText: 'Reference Number *',
                  hintText: 'Enter transaction reference number',
                  prefixIcon: const Icon(Icons.numbers),
                  border: const OutlineInputBorder(),
                  helperText: 'Enter the reference number from your ${_paymentMethod.toUpperCase()} transaction',
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter reference number';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              // Proof Image
              Text(
                'Proof of Payment *',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.brown.shade700,
                ),
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: _pickProofImage,
                child: Container(
                  height: 200,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300, width: 2, style: BorderStyle.solid),
                    borderRadius: BorderRadius.circular(12),
                    color: Colors.grey.shade50,
                  ),
                  child: _proofImage != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.file(
                            _proofImage!,
                            fit: BoxFit.cover,
                          ),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_photo_alternate,
                              size: 64,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Tap to upload proof of payment',
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Screenshot or photo of transaction',
                              style: TextStyle(
                                color: Colors.grey.shade500,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              if (_proofImage != null) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _pickProofImage,
                  icon: const Icon(Icons.edit),
                  label: const Text('Change Image'),
                ),
              ],

              const SizedBox(height: 24),

              // Order Notes
              _buildSectionHeader('Order Notes (Optional)', Icons.note),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Any special instructions...',
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 32),

              // Place Order Button
              ElevatedButton(
                onPressed: _isPlacingOrder ? null : _placeOrder,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.brown.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isPlacingOrder
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Text(
                        'Place Order - \$${paymentAmount.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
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

  Widget _buildSummaryRow(String label, dynamic value, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isTotal ? 18 : 14,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value is double ? '\$${value.toStringAsFixed(2)}' : value.toString(),
            style: TextStyle(
              fontSize: isTotal ? 18 : 14,
              fontWeight: FontWeight.bold,
              color: isTotal ? Colors.brown.shade700 : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddressForm({required bool isBilling}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (isBilling)
              TextFormField(
                controller: _billingFullNameController,
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  prefixIcon: Icon(Icons.person),
                  border: OutlineInputBorder(),
                ),
                validator: isBilling && !_useSameAddress
                    ? (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter full name';
                        }
                        return null;
                      }
                    : null,
              )
            else
              TextFormField(
                controller: _fullNameController,
                decoration: const InputDecoration(
                  labelText: 'Full Name *',
                  prefixIcon: Icon(Icons.person),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter full name';
                  }
                  return null;
                },
              ),
            const SizedBox(height: 12),
            if (!isBilling)
              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(
                  labelText: 'Phone Number *',
                  prefixIcon: Icon(Icons.phone),
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.phone,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter phone number';
                  }
                  return null;
                },
              ),
            if (!isBilling) const SizedBox(height: 12),
            TextFormField(
              controller: isBilling ? _billingAddressController : _addressController,
              decoration: const InputDecoration(
                labelText: 'Address *',
                prefixIcon: Icon(Icons.home),
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter address';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: isBilling ? _billingCityController : _cityController,
                    decoration: const InputDecoration(
                      labelText: 'City *',
                      prefixIcon: Icon(Icons.location_city),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter city';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: isBilling ? _billingStateController : _stateController,
                    decoration: const InputDecoration(
                      labelText: 'State *',
                      prefixIcon: Icon(Icons.map),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter state';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: isBilling ? _billingPostalCodeController : _postalCodeController,
                    decoration: const InputDecoration(
                      labelText: 'Postal Code *',
                      prefixIcon: Icon(Icons.markunread_mailbox),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter postal code';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: isBilling ? _billingCountryController : _countryController,
                    decoration: const InputDecoration(
                      labelText: 'Country *',
                      prefixIcon: Icon(Icons.public),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter country';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
