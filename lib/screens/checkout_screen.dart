import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:intl/intl.dart';
import '../services/cart_service.dart';
import '../services/order_service.dart';
import '../services/profile_service.dart';
import '../services/storage_service.dart';
import '../services/address_service.dart';
import 'order_tracking_screen.dart';
import 'addresses_list_screen.dart';

class CheckoutScreen extends StatefulWidget {
  final List<String>? selectedCartItemIds;
  
  const CheckoutScreen({super.key, this.selectedCartItemIds});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _cartService = CartService();
  final _orderService = OrderService();
  final _profileService = ProfileService();
  final _storageService = StorageService();
  final _addressService = AddressService();
  final _imagePicker = ImagePicker();

  Map<String, dynamic>? _cart;
  Map<String, dynamic>? _profile;
  Map<String, dynamic>? _qrCode;
  List<Map<String, dynamic>> _addresses = [];
  Map<String, dynamic>? _selectedShippingAddress;
  Map<String, dynamic>? _selectedBillingAddress;
  bool _isLoading = true;
  bool _isPlacingOrder = false;
  bool _useSameAddress = true;
  File? _proofImage;

  // Payment options
  String _paymentType = 'full'; // 'full' or 'first_payment'
  int _installmentMonths = 3;
  String _paymentMethod = 'gcash'; // 'gcash' or 'maya'
  
  // Delivery method
  String _deliveryMethod = 'standard'; // 'standard' or 'pickup'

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
  final _customizationNotesController = TextEditingController();
  bool _requiresCustomization = false;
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
    _customizationNotesController.dispose();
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
      final addresses = await _addressService.getUserAddresses();
      final defaultAddress = await _addressService.getDefaultAddress();

      setState(() {
        _cart = cart;
        _profile = profile;
        _qrCode = qrCode;
        _addresses = addresses;
        // Use the same reference from addresses list to avoid dropdown comparison issues
        if (defaultAddress != null) {
          _selectedShippingAddress = addresses.firstWhere(
            (addr) => addr['id'] == defaultAddress['id'],
            orElse: () => defaultAddress,
          );
        } else if (addresses.isNotEmpty) {
          _selectedShippingAddress = addresses.first;
        } else {
          _selectedShippingAddress = null;
        }
        _selectedBillingAddress = _selectedShippingAddress;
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

  Future<void> _reloadAddressesPreservingSelection(Map<String, dynamic> selectedAddress) async {
    try {
      final addresses = await _addressService.getUserAddresses();
      final selectedAddressId = selectedAddress['id'] as String?;
      
      setState(() {
        _addresses = addresses;
        // Preserve the selected address, whether it's default or not
        if (selectedAddressId != null) {
          _selectedShippingAddress = addresses.firstWhere(
            (addr) => addr['id'] == selectedAddressId,
            orElse: () => selectedAddress,
          );
        } else {
          _selectedShippingAddress = selectedAddress;
        }
        if (_useSameAddress) {
          _selectedBillingAddress = _selectedShippingAddress;
        }
        _populateFields();
      });
    } catch (e) {
      // If reload fails, keep the selected address
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error reloading addresses: ${e.toString()}'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  void _populateFields() {
    if (_selectedShippingAddress != null) {
      _fullNameController.text = _selectedShippingAddress!['full_name'] ?? '';
      _phoneController.text = _selectedShippingAddress!['phone_number'] ?? '';
      _addressController.text = _selectedShippingAddress!['address_line1'] ?? '';
      _cityController.text = _selectedShippingAddress!['city'] ?? '';
      _stateController.text = _selectedShippingAddress!['state'] ?? '';
      _postalCodeController.text = _selectedShippingAddress!['postal_code'] ?? '';
      _countryController.text = _selectedShippingAddress!['country'] ?? 'PH';

      if (_useSameAddress) {
        _selectedBillingAddress = _selectedShippingAddress;
      }
      
      if (_selectedBillingAddress != null) {
        _billingFullNameController.text = _selectedBillingAddress!['full_name'] ?? '';
        _billingAddressController.text = _selectedBillingAddress!['address_line1'] ?? '';
        _billingCityController.text = _selectedBillingAddress!['city'] ?? '';
        _billingStateController.text = _selectedBillingAddress!['state'] ?? '';
        _billingPostalCodeController.text = _selectedBillingAddress!['postal_code'] ?? '';
        _billingCountryController.text = _selectedBillingAddress!['country'] ?? 'PH';
      }
    } else if (_profile != null) {
      _fullNameController.text = _profile!['full_name'] ?? '';
      _phoneController.text = _profile!['phone_number'] ?? '';
    }
  }

  Future<void> _selectShippingAddress(Map<String, dynamic>? address) async {
    if (address == null) {
      setState(() {
        _selectedShippingAddress = null;
      });
      _populateFields();
      return;
    }
    
    // Find the same reference from _addresses list to avoid dropdown comparison issues
    final addressId = address['id'] as String?;
    if (addressId != null) {
      final matchingAddress = _addresses.firstWhere(
        (addr) => addr['id'] == addressId,
        orElse: () => address,
      );
      setState(() {
        _selectedShippingAddress = matchingAddress;
      });
    } else {
      setState(() {
        _selectedShippingAddress = address;
      });
    }
    _populateFields();
  }

  Future<void> _selectBillingAddress(Map<String, dynamic>? address) async {
    if (address == null) {
      setState(() {
        _selectedBillingAddress = null;
      });
      if (!_useSameAddress) {
        _populateFields();
      }
      return;
    }
    
    // Find the same reference from _addresses list to avoid dropdown comparison issues
    final addressId = address['id'] as String?;
    if (addressId != null) {
      final matchingAddress = _addresses.firstWhere(
        (addr) => addr['id'] == addressId,
        orElse: () => address,
      );
      setState(() {
        _selectedBillingAddress = matchingAddress;
      });
    } else {
      setState(() {
        _selectedBillingAddress = address;
      });
    }
    if (!_useSameAddress) {
      _populateFields();
    }
  }


  Future<void> _pickProofImage() async {
    // Show source selection dialog
    final ImageSource? source = await showDialog<ImageSource>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Select Image Source'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Gallery'),
              onTap: () => Navigator.of(context).pop(ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Camera'),
              onTap: () => Navigator.of(context).pop(ImageSource.camera),
            ),
          ],
        ),
      ),
    );

    if (source == null) return;

    try {
      // Try to check and request permissions, but don't block if checks fail
      // The image_picker plugin will handle permissions automatically
      
      if (source == ImageSource.camera) {
        // Request camera permission
        try {
          final cameraStatus = await Permission.camera.status;
          if (!cameraStatus.isGranted) {
            final requestedStatus = await Permission.camera.request();
            if (requestedStatus.isPermanentlyDenied && mounted) {
              _showPermissionDialog(
                'Camera Permission Required',
                'Camera permission is permanently denied. Please enable it in app settings and restart the app.',
              );
              return;
            }
          }
        } catch (e) {
          debugPrint('Error checking camera permission: $e');
          // Continue anyway - image_picker will try
        }
      } else {
        // Request gallery permissions for different Android versions
        try {
          // Check photos permission (Android 13+)
          PermissionStatus? photosStatus;
          try {
            photosStatus = await Permission.photos.status;
            if (!photosStatus.isGranted) {
              photosStatus = await Permission.photos.request();
            }
          } catch (e) {
            debugPrint('Photos permission check failed: $e');
          }
          
          // Check storage permission (Android 12 and below)
          PermissionStatus? storageStatus;
          try {
            storageStatus = await Permission.storage.status;
            if (!storageStatus.isGranted) {
              storageStatus = await Permission.storage.request();
            }
          } catch (e) {
            debugPrint('Storage permission check failed: $e');
          }
          
          // Check if permanently denied
          final isPermanentlyDenied = 
              (photosStatus?.isPermanentlyDenied ?? false) ||
              (storageStatus?.isPermanentlyDenied ?? false);
          
          if (isPermanentlyDenied && mounted) {
            _showPermissionDialog(
              'Storage Permission Required',
              'Storage permission is permanently denied. Please enable it in app settings and restart the app.',
            );
            return;
          }
          
          debugPrint('Gallery permissions - Photos: $photosStatus, Storage: $storageStatus');
        } catch (e) {
          debugPrint('Error checking gallery permissions: $e');
          // Continue anyway - image_picker will try
        }
      }

      // Small delay to ensure permissions are processed
      await Future.delayed(const Duration(milliseconds: 500));
      
      debugPrint('Picking image with source: $source');
      
      // Try to pick image even if permission check had issues
      // The image_picker plugin will handle permissions itself

      // Pick image - image_picker will handle permissions if needed
      final XFile? image = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      ).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw TimeoutException('Image picker timed out');
        },
      );

      if (image != null) {
        setState(() {
          _proofImage = File(image.path);
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Image selected successfully'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    } on TimeoutException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Image picker timed out. Please try again.'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        String errorMessage = 'Error picking image';
        final errorString = e.toString();
        
        // Provide user-friendly error messages
        if (errorString.contains('channel-error') || errorString.contains('Unable to establish connection')) {
          errorMessage = 'Image picker is not available. Please restart the app.';
        } else if (errorString.contains('permission') || errorString.contains('Permission')) {
          errorMessage = 'Permission denied. Please grant permission in app settings and restart the app.';
          debugPrint('Permission error details: $errorString');
          
          // Check current permission status
          try {
            if (source == ImageSource.gallery) {
              final photosStatus = await Permission.photos.status;
              final storageStatus = await Permission.storage.status;
              debugPrint('Current photos status: $photosStatus');
              debugPrint('Current storage status: $storageStatus');
            } else {
              final cameraStatus = await Permission.camera.status;
              debugPrint('Current camera status: $cameraStatus');
            }
          } catch (e) {
            debugPrint('Error checking permission status in catch: $e');
          }
          
          _showPermissionDialog(
            'Permission Required',
            'Please grant the required permission in app settings and restart the app to ensure it takes effect.',
          );
        } else if (errorString.contains('PlatformException')) {
          errorMessage = 'Unable to access images. Please check app permissions and try again.';
        } else {
          errorMessage = 'Error picking image: ${errorString.length > 100 ? errorString.substring(0, 100) + "..." : errorString}';
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  void _showPermissionDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(context).pop();
              await openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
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

  void _showFullScreenProofImage(File imageFile) {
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
                child: Image.file(
                  imageFile,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.image_not_supported,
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

    // Filter cart items to only selected ones if provided
    final allItems = _cart!['cart_items'] as List? ?? [];
    final selectedItems = widget.selectedCartItemIds != null
        ? allItems.where((item) => widget.selectedCartItemIds!.contains(item['id'] as String)).toList()
        : allItems;

    if (selectedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No items selected for checkout'),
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
      // Calculate subtotal from selected items only
      double subtotal = 0.0;
      for (var item in selectedItems) {
        final furniture = item['furniture'] as Map<String, dynamic>?;
        if (furniture != null) {
          final price = (furniture['price'] as num?)?.toDouble() ?? 0.0;
          final quantity = (item['quantity'] as int?) ?? 0;
          subtotal += price * quantity;
        }
      }
      final shippingCost = 0.0; // Free shipping - shop will determine actual cost based on product readiness
      final total = subtotal + shippingCost;
      // Payment amount is always the amount to pay now (full or first payment)
      final paymentAmount = _paymentType == 'full' ? total : (total / _installmentMonths);

      // Upload proof image
      String? proofImageUrl;
      try {
        proofImageUrl = await _storageService.uploadPaymentProof(_proofImage!);
      } catch (e) {
        throw Exception('Failed to upload proof image: ${e.toString()}');
      }

      // Prepare shipping address from selected address or form
      Map<String, dynamic> shippingAddress;
      if (_selectedShippingAddress != null) {
        shippingAddress = {
          'address_id': _selectedShippingAddress!['id'],
          'full_name': _selectedShippingAddress!['full_name'] ?? '',
          'phone': _selectedShippingAddress!['phone_number'] ?? '',
          'address_line1': _selectedShippingAddress!['address_line1'] ?? '',
          'address_line2': _selectedShippingAddress!['address_line2'],
          'city': _selectedShippingAddress!['city'] ?? '',
          'state': _selectedShippingAddress!['state'] ?? '',
          'postal_code': _selectedShippingAddress!['postal_code'] ?? '',
          'country': _selectedShippingAddress!['country'] ?? 'PH',
        };
      } else {
        shippingAddress = {
          'full_name': _fullNameController.text.trim(),
          'phone': _phoneController.text.trim(),
          'address_line1': _addressController.text.trim(),
          'city': _cityController.text.trim(),
          'state': _stateController.text.trim(),
          'postal_code': _postalCodeController.text.trim(),
          'country': _countryController.text.trim(),
        };
      }

      // Prepare billing address
      Map<String, dynamic>? billingAddress;
      if (!_useSameAddress) {
        if (_selectedBillingAddress != null) {
          billingAddress = {
            'address_id': _selectedBillingAddress!['id'],
            'full_name': _selectedBillingAddress!['full_name'] ?? '',
            'phone': _selectedBillingAddress!['phone_number'] ?? '',
            'address_line1': _selectedBillingAddress!['address_line1'] ?? '',
            'address_line2': _selectedBillingAddress!['address_line2'],
            'city': _selectedBillingAddress!['city'] ?? '',
            'state': _selectedBillingAddress!['state'] ?? '',
            'postal_code': _selectedBillingAddress!['postal_code'] ?? '',
            'country': _selectedBillingAddress!['country'] ?? 'PH',
          };
        } else {
          billingAddress = {
            'full_name': _billingFullNameController.text.trim(),
            'address_line1': _billingAddressController.text.trim(),
            'city': _billingCityController.text.trim(),
            'state': _billingStateController.text.trim(),
            'postal_code': _billingPostalCodeController.text.trim(),
            'country': _billingCountryController.text.trim(),
          };
        }
      }

      // Create order with selected items
      final order = await _orderService.createOrder(
        shippingAddress: shippingAddress,
        billingAddress: billingAddress,
        subtotal: subtotal,
        tax: 0.0,
        shippingCost: shippingCost,
        deliveryMethod: _deliveryMethod,
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
        selectedCartItemIds: widget.selectedCartItemIds,
        requiresCustomization: _requiresCustomization,
        customizationNotes: _requiresCustomization
            ? (_customizationNotesController.text.trim().isEmpty
                ? null
                : _customizationNotesController.text.trim())
            : null,
      );

      // Create payment record
      await _orderService.createPayment(
        orderId: order['id'] as String,
        amount: paymentAmount, // Amount to pay now (full or first payment)
        paymentMethod: _paymentMethod,
        paymentType: _paymentType == 'first_payment' ? 'installment' : _paymentType,
        installmentMonths: _paymentType == 'first_payment' ? _installmentMonths : 1,
        totalOrderAmount: total, // Pass total order amount for installment calculation
        referenceNumber: _referenceNumberController.text.trim(),
        proofImageUrl: proofImageUrl,
      );

      // Remove only selected items from cart after successful order creation
      if (widget.selectedCartItemIds != null && widget.selectedCartItemIds!.isNotEmpty) {
        await _cartService.removeSelectedItems(widget.selectedCartItemIds!);
      }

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

    // Filter cart items to only selected ones if provided
    final allItems = _cart!['cart_items'] as List? ?? [];
    final items = widget.selectedCartItemIds != null
        ? allItems.where((item) => widget.selectedCartItemIds!.contains(item['id'] as String)).toList()
        : allItems;

    if (items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: const Center(
          child: Text('No items selected for checkout'),
        ),
      );
    }

    // Calculate subtotal from selected items only
    double subtotal = 0.0;
    for (var item in items) {
      final furniture = item['furniture'] as Map<String, dynamic>?;
      if (furniture != null) {
        final price = (furniture['price'] as num?)?.toDouble() ?? 0.0;
        final quantity = (item['quantity'] as int?) ?? 0;
        subtotal += price * quantity;
      }
    }
    final shippingCost = 0.0; // Free shipping - shop will determine actual cost based on product readiness
    final total = subtotal + shippingCost;
    // Payment amount is always the amount to pay now (full or first payment)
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
                                '₱${(price * quantity).toStringAsFixed(2)}',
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
                      _buildSummaryRow('Shipping', shippingCost),
                      const Divider(),
                      _buildSummaryRow('Total', total, isTotal: true),
                      if (_paymentType == 'first_payment') ...[
                        const Divider(),
                        _buildSummaryRow('Payment Plan', '$_installmentMonths months', isTotal: false),
                        _buildSummaryRow('First Payment (Now)', paymentAmount, isTotal: false),
                        _buildSummaryRow('Remaining Balance', total - paymentAmount, isTotal: false),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Delivery Method
              _buildSectionHeader('Delivery Method', Icons.local_shipping),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    RadioListTile<String>(
                      title: const Text('Standard Delivery'),
                      subtitle: const Text('Free - Shop will arrange delivery when product is ready'),
                      value: 'standard',
                      groupValue: _deliveryMethod,
                      onChanged: (value) {
                        setState(() {
                          _deliveryMethod = value!;
                        });
                      },
                    ),
                    RadioListTile<String>(
                      title: const Text('Pickup'),
                      subtitle: const Text('Free - Pick up from store when product is ready'),
                      value: 'pickup',
                      groupValue: _deliveryMethod,
                      onChanged: (value) {
                        setState(() {
                          _deliveryMethod = value!;
                        });
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Shipping Address
              _buildSectionHeader('Shipping Address', Icons.location_on),
              const SizedBox(height: 12),
              _buildAddressSelection(isBilling: false),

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
                      _selectedBillingAddress = _selectedShippingAddress;
                      _populateFields();
                    }
                  });
                },
              ),
              if (!_useSameAddress) ...[
                const SizedBox(height: 12),
                _buildAddressSelection(isBilling: true),
              ],

              const SizedBox(height: 24),

              // Payment Type
              _buildSectionHeader('Payment Type', Icons.payment),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    RadioListTile<String>(
                      title: const Text('Full Payment'),
                      subtitle: Text('Pay full amount now: ₱${total.toStringAsFixed(2)}'),
                      value: 'full',
                      groupValue: _paymentType,
                      onChanged: (value) {
                        setState(() {
                          _paymentType = value!;
                        });
                      },
                    ),
                    RadioListTile<String>(
                      title: const Text('First Payment'),
                      subtitle: Text('Pay first installment now: ₱${paymentAmount.toStringAsFixed(2)} (${_installmentMonths} months plan)'),
                      value: 'first_payment',
                      groupValue: _paymentType,
                      onChanged: (value) {
                        setState(() {
                          _paymentType = value!;
                        });
                      },
                    ),
                    if (_paymentType == 'first_payment') ...[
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

              // Payment Schedule (only show if first payment is selected)
              if (_paymentType == 'first_payment' && total > 0) ...[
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
                              'Payment Schedule',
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
                          // First payment is now (index 0), subsequent payments start next month
                          final dueDate = index == 0 
                              ? today 
                              : DateTime(today.year, today.month + index, today.day);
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
                                  '₱${monthlyAmount.toStringAsFixed(2)}',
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
                                  'Total amount: ₱${total.toStringAsFixed(2)} (₱${(total / _installmentMonths).toStringAsFixed(2)} × $_installmentMonths months)',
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: () => _showFullScreenProofImage(_proofImage!),
                      icon: const Icon(Icons.fullscreen),
                      label: const Text('View in Full Screen'),
                    ),
                    const SizedBox(width: 16),
                    TextButton.icon(
                      onPressed: _pickProofImage,
                      icon: const Icon(Icons.edit),
                      label: const Text('Change Image'),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 24),

              // Customization Request
              _buildSectionHeader('Customization Request', Icons.design_services),
              const SizedBox(height: 12),
              SwitchListTile(
                value: _requiresCustomization,
                onChanged: (value) {
                  setState(() {
                    _requiresCustomization = value;
                    if (!value) {
                      _customizationNotesController.clear();
                    }
                  });
                },
                title: const Text('Request customization for this order'),
                subtitle: const Text('Toggle on if you want modifications or personalized details.'),
                contentPadding: EdgeInsets.zero,
              ),
              if (_requiresCustomization) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _customizationNotesController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Describe your customization request...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                // Estimated price for customization
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.info_outline, color: Colors.orange.shade700, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Estimated Price for Customization',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.orange.shade700,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Customization may add 10-30% to the base price. Final price will be confirmed after review.',
                        style: TextStyle(
                          color: Colors.orange.shade900,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Estimated additional cost: ₱${(total * 0.2).toStringAsFixed(2)} - ₱${(total * 0.3).toStringAsFixed(2)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.orange.shade700,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],

              // Order Notes
              _buildSectionHeader('Order Notes (Optional)', Icons.note),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Any special instructions (e.g., delivery details)...',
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
                        'Place Order - ₱${paymentAmount.toStringAsFixed(2)}',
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
            value is double ? '₱${value.toStringAsFixed(2)}' : value.toString(),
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

  Widget _buildAddressSelection({required bool isBilling}) {
    final selectedAddress = isBilling ? _selectedBillingAddress : _selectedShippingAddress;
    final onAddressSelected = isBilling ? _selectBillingAddress : _selectShippingAddress;

    return Card(
      child: InkWell(
        onTap: () async {
          final result = await Navigator.push<Map<String, dynamic>>(
            context,
            MaterialPageRoute(
              builder: (context) => AddressesListScreen(
                allowSelection: true,
                selectedAddressId: selectedAddress?['id'] as String?,
              ),
            ),
          );
          if (result != null && mounted) {
            // Update the selected address first
            onAddressSelected(result);
            // Reload addresses to get latest data, but preserve the selected address
            await _reloadAddressesPreservingSelection(result);
          }
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (selectedAddress == null)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, color: Colors.orange.shade700, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Tap to select an address',
                          style: TextStyle(
                            color: Colors.orange.shade900,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Icon(Icons.chevron_right, color: Colors.orange.shade700),
                    ],
                  ),
                )
              else ...[
                Row(
                  children: [
                    Icon(Icons.location_on, color: Colors.brown.shade700),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        selectedAddress['label'] ?? 'Address',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.brown.shade700,
                        ),
                      ),
                    ),
                    if (selectedAddress['is_default'] == true)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        margin: const EdgeInsets.only(left: 8),
                        decoration: BoxDecoration(
                          color: Colors.brown.shade700,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'DEFAULT',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    const SizedBox(width: 8),
                    Icon(Icons.chevron_right, color: Colors.brown.shade700),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  selectedAddress['full_name'] ?? '',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (selectedAddress['phone_number'] != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    selectedAddress['phone_number'],
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  selectedAddress['address_line1'] ?? '',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade700,
                  ),
                ),
                if (selectedAddress['address_line2'] != null && 
                    selectedAddress['address_line2'].toString().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    selectedAddress['address_line2'],
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
                const SizedBox(height: 2),
                Text(
                  '${selectedAddress['city'] ?? ''}, ${selectedAddress['state'] ?? ''} ${selectedAddress['postal_code'] ?? ''}',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade700,
                  ),
                ),
                Text(
                  selectedAddress['country'] ?? 'PH',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
