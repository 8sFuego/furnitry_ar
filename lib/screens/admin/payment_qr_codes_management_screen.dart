import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/admin_payment_qr_service.dart';
import '../../services/storage_service.dart';

class PaymentQRCodesManagementScreen extends StatefulWidget {
  const PaymentQRCodesManagementScreen({super.key});

  @override
  State<PaymentQRCodesManagementScreen> createState() => _PaymentQRCodesManagementScreenState();
}

class _PaymentQRCodesManagementScreenState extends State<PaymentQRCodesManagementScreen> {
  final _adminPaymentQRService = AdminPaymentQRService();
  final _storageService = StorageService();
  final _imagePicker = ImagePicker();

  List<Map<String, dynamic>> _qrCodes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadQRCodes();
  }

  Future<void> _loadQRCodes() async {
    setState(() => _isLoading = true);
    try {
      final qrCodes = await _adminPaymentQRService.getAllPaymentQRCodes();
      setState(() {
        _qrCodes = qrCodes;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading QR codes: $e')),
        );
      }
    }
  }

  Future<void> _showAddEditDialog({Map<String, dynamic>? existingQR}) async {
    final isEditing = existingQR != null;
    final accountNameController = TextEditingController(
      text: existingQR?['account_name'] ?? '',
    );
    final accountNumberController = TextEditingController(
      text: existingQR?['account_number'] ?? '',
    );

    String? selectedPaymentMethod = existingQR?['payment_method'] ?? 'gcash';
    File? qrCodeImage;
    Uint8List? qrCodeImageBytes; // For web platform
    String? qrCodeImageUrl = existingQR?['qr_code_image_url'];
    bool isActive = existingQR?['is_active'] ?? true;
    bool isUploading = false;
    bool isSaving = false;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isEditing ? 'Edit QR Code' : 'Add QR Code'),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 500,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Payment Method
                  DropdownButtonFormField<String>(
                    value: selectedPaymentMethod,
                    decoration: const InputDecoration(
                      labelText: 'Payment Method *',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'gcash', child: Text('GCash')),
                      DropdownMenuItem(value: 'maya', child: Text('Maya')),
                    ],
                    onChanged: (value) {
                      setDialogState(() {
                        selectedPaymentMethod = value;
                      });
                    },
                  ),

                  const SizedBox(height: 16),

                  // QR Code Image
                  const Text(
                    'QR Code Image *',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (qrCodeImageUrl != null && qrCodeImage == null)
                    Container(
                      height: 200,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          qrCodeImageUrl!,
                          fit: BoxFit.contain,
                        ),
                      ),
                    )
                  else if (qrCodeImage != null || qrCodeImageBytes != null)
                    Container(
                      height: 200,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: kIsWeb && qrCodeImageBytes != null
                            ? Image.memory(
                                qrCodeImageBytes!,
                                fit: BoxFit.contain,
                              )
                            : qrCodeImage != null
                                ? Image.file(
                                    qrCodeImage!,
                                    fit: BoxFit.contain,
                                  )
                                : const SizedBox(),
                      ),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: isUploading
                        ? null
                        : () async {
                            try {
                              final pickedFile = await _imagePicker.pickImage(
                                source: ImageSource.gallery,
                                maxWidth: 1920,
                                maxHeight: 1920,
                                imageQuality: 90,
                              );

                              if (pickedFile != null) {
                                if (kIsWeb) {
                                  // On web, read bytes instead of File
                                  final bytes = await pickedFile.readAsBytes();
                                  setDialogState(() {
                                    qrCodeImageBytes = bytes;
                                    qrCodeImage = null;
                                    qrCodeImageUrl = null; // Clear old URL if new image selected
                                  });
                                } else {
                                  setDialogState(() {
                                    qrCodeImage = File(pickedFile.path);
                                    qrCodeImageBytes = null;
                                    qrCodeImageUrl = null; // Clear old URL if new image selected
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
                          },
                    icon: const Icon(Icons.upload_file),
                    label: Text(qrCodeImageUrl != null ? 'Change Image' : 'Upload QR Code'),
                  ),

                  const SizedBox(height: 16),

                  // Account Name
                  TextFormField(
                    controller: accountNameController,
                    decoration: const InputDecoration(
                      labelText: 'Account Name',
                      hintText: 'e.g., FurniTry AR',
                      border: OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Account Number
                  TextFormField(
                    controller: accountNumberController,
                    decoration: const InputDecoration(
                      labelText: 'Account Number',
                      hintText: 'e.g., 09123456789',
                      border: OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Active Status
                  CheckboxListTile(
                    title: const Text('Active'),
                    subtitle: const Text('Only one QR code per payment method can be active'),
                    value: isActive,
                    onChanged: (value) {
                      setDialogState(() {
                        isActive = value ?? true;
                      });
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: isSaving || isUploading
                  ? null
                  : () async {
                      if (selectedPaymentMethod == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please select a payment method'),
                            backgroundColor: Colors.red,
                          ),
                        );
                        return;
                      }

                      if (qrCodeImage == null && qrCodeImageBytes == null && qrCodeImageUrl == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please upload a QR code image'),
                            backgroundColor: Colors.red,
                          ),
                        );
                        return;
                      }

                      setDialogState(() => isSaving = true);

                      try {
                        String? finalImageUrl = qrCodeImageUrl;

                        // Upload new image if selected
                        if (qrCodeImage != null || qrCodeImageBytes != null) {
                          setDialogState(() => isUploading = true);
                          // Upload to a payment-qr-codes bucket or use existing bucket
                          if (kIsWeb && qrCodeImageBytes != null) {
                            // On web, use uploadImageBytes
                            final fileName = '${DateTime.now().millisecondsSinceEpoch}_qr_code.jpg';
                            final filePath = 'qr-codes/$fileName';
                            finalImageUrl = await _storageService.uploadImageBytes(
                              bytes: qrCodeImageBytes!,
                              bucketName: 'payment-qr-codes',
                              filePath: filePath,
                            );
                          } else if (qrCodeImage != null) {
                            // On mobile, use uploadImage
                            finalImageUrl = await _storageService.uploadImage(
                              imageFile: qrCodeImage!,
                              bucketName: 'payment-qr-codes',
                              folder: 'qr-codes',
                            );
                          }
                          setDialogState(() => isUploading = false);
                        }
                        
                        if (finalImageUrl == null) {
                          throw Exception('QR code image URL is required');
                        }

                        if (isEditing) {
                          await _adminPaymentQRService.updatePaymentQRCode(
                            qrCodeId: existingQR['id'] as String,
                            paymentMethod: selectedPaymentMethod,
                            qrCodeImageUrl: finalImageUrl,
                            accountName: accountNameController.text.trim().isEmpty
                                ? null
                                : accountNameController.text.trim(),
                            accountNumber: accountNumberController.text.trim().isEmpty
                                ? null
                                : accountNumberController.text.trim(),
                            isActive: isActive,
                          );
                        } else {
                          await _adminPaymentQRService.addPaymentQRCode(
                            paymentMethod: selectedPaymentMethod!,
                            qrCodeImageUrl: finalImageUrl,
                            accountName: accountNameController.text.trim().isEmpty
                                ? null
                                : accountNameController.text.trim(),
                            accountNumber: accountNumberController.text.trim().isEmpty
                                ? null
                                : accountNumberController.text.trim(),
                            isActive: isActive,
                          );
                        }

                        if (mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isEditing
                                    ? 'QR code updated successfully'
                                    : 'QR code added successfully',
                              ),
                              backgroundColor: Colors.green,
                            ),
                          );
                          _loadQRCodes();
                        }
                      } catch (e) {
                        setDialogState(() {
                          isSaving = false;
                          isUploading = false;
                        });
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Error: ${e.toString()}'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      }
                    },
              child: isSaving || isUploading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(isEditing ? 'Update' : 'Add'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteQRCode(String qrCodeId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete QR Code'),
        content: const Text('Are you sure you want to delete this QR code?'),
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
        await _adminPaymentQRService.deletePaymentQRCode(qrCodeId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('QR code deleted successfully'),
              backgroundColor: Colors.green,
            ),
          );
          _loadQRCodes();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error deleting QR code: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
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
        title: const Text('Payment QR Codes Management'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showAddEditDialog(),
            tooltip: 'Add QR Code',
          ),
        ],
      ),
      body: Container(
        color: const Color(0xFFF8FAFC),
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _qrCodes.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.qr_code, size: 64, color: Colors.grey.shade400),
                        const SizedBox(height: 16),
                        Text(
                          'No QR codes yet',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                        const SizedBox(height: 8),
                        ElevatedButton.icon(
                          onPressed: () => _showAddEditDialog(),
                          icon: const Icon(Icons.add),
                          label: const Text('Add QR Code'),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(24),
                    itemCount: _qrCodes.length,
                    itemBuilder: (context, index) {
                      final qrCode = _qrCodes[index];
                      final paymentMethod = qrCode['payment_method'] as String? ?? '';
                      final isActive = qrCode['is_active'] == true;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          leading: Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey.shade300),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: qrCode['qr_code_image_url'] != null
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.network(
                                      qrCode['qr_code_image_url'],
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) =>
                                          const Icon(Icons.qr_code),
                                    ),
                                  )
                                : const Icon(Icons.qr_code),
                          ),
                          title: Text(
                            paymentMethod.toUpperCase(),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (qrCode['account_name'] != null)
                                Text('Account: ${qrCode['account_name']}'),
                              if (qrCode['account_number'] != null)
                                Text('Number: ${qrCode['account_number']}'),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: isActive
                                      ? Colors.green.shade100
                                      : Colors.grey.shade200,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  isActive ? 'ACTIVE' : 'INACTIVE',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: isActive
                                        ? Colors.green.shade700
                                        : Colors.grey.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit),
                                onPressed: () => _showAddEditDialog(existingQR: qrCode),
                                tooltip: 'Edit',
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete),
                                color: Colors.red,
                                onPressed: () => _deleteQRCode(qrCode['id']),
                                tooltip: 'Delete',
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}

