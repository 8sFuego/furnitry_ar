import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../services/delivery_service.dart';
import '../../services/storage_service.dart';

class DeliveryProofScreen extends StatefulWidget {
  const DeliveryProofScreen({super.key});

  @override
  State<DeliveryProofScreen> createState() => _DeliveryProofScreenState();
}

class _DeliveryProofScreenState extends State<DeliveryProofScreen> {
  final _deliveryService = DeliveryService();
  final _storageService = StorageService();
  final ImagePicker _picker = ImagePicker();

  List<Map<String, dynamic>> _assignments = [];
  String? _selectedAssignmentId;
  final TextEditingController _signatureController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  String? _selectedProofType = 'photo';
  File? _selectedPhotoFile;
  Uint8List? _selectedPhotoBytes;
  String? _selectedPhotoName;
  bool _isLoading = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadAssignments();
  }

  @override
  void dispose() {
    _signatureController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Map<String, dynamic>? get _selectedAssignment {
    if (_selectedAssignmentId == null) return null;
    return _assignments
        .firstWhere((assignment) => assignment['id'] == _selectedAssignmentId, orElse: () => <String, dynamic>{});
  }

  Future<void> _loadAssignments() async {
    setState(() {
      _isLoading = true;
    });
    try {
      final assignments = await _deliveryService.getAssignmentsPendingProof();
      if (!mounted) return;
      setState(() {
        _assignments = assignments;
        if (!_assignments.any((assignment) => assignment['id'] == _selectedAssignmentId)) {
          _selectedAssignmentId = null;
        }
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load assignments: $e')),
      );
    }
  }

  Future<void> _pickPhoto() async {
    final result = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (result == null) return;

    if (kIsWeb) {
      final bytes = await result.readAsBytes();
      setState(() {
        _selectedPhotoBytes = bytes;
        _selectedPhotoFile = null;
        _selectedPhotoName = result.name;
      });
    } else {
      setState(() {
        _selectedPhotoFile = File(result.path);
        _selectedPhotoBytes = null;
        _selectedPhotoName = result.name;
      });
    }
  }

  void _clearPhoto() {
    setState(() {
      _selectedPhotoFile = null;
      _selectedPhotoBytes = null;
      _selectedPhotoName = null;
    });
  }

  Future<void> _submitProof() async {
    if (_selectedAssignmentId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a delivery assignment')),
      );
      return;
    }

    final assignment = _selectedAssignment;
    if (assignment == null || assignment.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to load selected assignment')),
      );
      return;
    }

    if (_selectedProofType == 'photo') {
      if (!kIsWeb && _selectedPhotoFile == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a proof photo')),
        );
        return;
      }
      if (kIsWeb && _selectedPhotoBytes == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a proof photo')),
        );
        return;
      }
    } else if (_selectedProofType == 'signature' &&
        _signatureController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter the customer signature or name')),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final order = assignment['orders'] as Map<String, dynamic>?;
      final orderId = order?['id'] as String? ?? assignment['order_id'] as String?;

      String? photoUrl;
      if (_selectedProofType == 'photo' && orderId != null) {
        final fileName = _selectedPhotoName ??
            '${DateTime.now().millisecondsSinceEpoch}.jpg';
        if (kIsWeb && _selectedPhotoBytes != null) {
          photoUrl = await _storageService.uploadImageBytes(
            bytes: _selectedPhotoBytes!,
            bucketName: 'delivery-proofs',
            filePath: 'orders/$orderId/$fileName',
          );
        } else if (_selectedPhotoFile != null) {
          photoUrl = await _storageService.uploadDeliveryProof(
            imageFile: _selectedPhotoFile!,
            orderId: orderId,
          );
        }
      }

      await _deliveryService.submitProofOfDelivery(
        assignmentId: _selectedAssignmentId!,
        photoUrl: photoUrl,
        signature: _selectedProofType == 'signature'
            ? _signatureController.text.trim()
            : null,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Proof of delivery submitted')),
      );

      setState(() {
        _selectedAssignmentId = null;
        _selectedProofType = 'photo';
        _signatureController.clear();
        _notesController.clear();
        _selectedPhotoBytes = null;
        _selectedPhotoFile = null;
        _selectedPhotoName = null;
      });
      await _loadAssignments();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to submit proof: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Widget _buildAssignmentSummary() {
    final assignment = _selectedAssignment;
    if (assignment == null || assignment.isEmpty) {
      return const SizedBox.shrink();
    }

    final order = assignment['orders'] as Map<String, dynamic>?;
    final customer = order?['users']?['full_name'] ?? 'Customer';
    final orderNumber = order?['order_number'] ?? 'N/A';
    final address = order?['shipping_address'] as Map<String, dynamic>? ?? {};
    final addressText = [
      address['street'],
      address['barangay'],
      address['city'],
      address['province'],
      address['postal_code'],
    ].whereType<String>().where((part) => part.trim().isNotEmpty).join(', ');

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.grey.shade50,
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Order $orderNumber',
              style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('Customer: $customer',
              style: TextStyle(color: Colors.grey.shade700)),
          const SizedBox(height: 4),
          Text(
            addressText.isEmpty ? 'Address not available' : addressText,
            style: TextStyle(color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoPreview() {
    if (_selectedPhotoFile == null && _selectedPhotoBytes == null) {
      return Container(
        height: 200,
        width: double.infinity,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(8),
          color: Colors.grey.shade50,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.camera_alt_outlined, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 8),
            Text(
              'No photo selected',
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _pickPhoto,
              icon: const Icon(Icons.photo_library),
              label: const Text('Choose Photo'),
            ),
          ],
        ),
      );
    }

    Widget imageWidget;
    if (_selectedPhotoBytes != null) {
      imageWidget = Image.memory(
        _selectedPhotoBytes!,
        fit: BoxFit.cover,
        width: double.infinity,
      );
    } else {
      imageWidget = Image.file(
        _selectedPhotoFile!,
        fit: BoxFit.cover,
        width: double.infinity,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 200,
            width: double.infinity,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: imageWidget,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            ElevatedButton.icon(
              onPressed: _pickPhoto,
              icon: const Icon(Icons.photo_camera_back),
              label: const Text('Replace Photo'),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: _clearPhoto,
              icon: const Icon(Icons.delete_forever, color: Colors.red),
              label: const Text(
                'Remove',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Submit Proof of Delivery'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Container(
        color: const Color(0xFFF8FAFC),
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Submit Proof of Delivery',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Upload a photo or capture the customer signature to complete deliveries.',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 24),
                    if (_assignments.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.inventory_2_outlined,
                                size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              'No deliveries are waiting for proof.',
                              style: TextStyle(color: Colors.grey.shade600),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            ElevatedButton.icon(
                              onPressed: _loadAssignments,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Refresh'),
                            ),
                          ],
                        ),
                      )
                    else
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Select Delivery Assignment',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade900,
                                ),
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<String>(
                                value: _selectedAssignmentId,
                                decoration: const InputDecoration(
                                  border: OutlineInputBorder(),
                                  hintText: 'Choose a delivery',
                                ),
                                items: _assignments
                                    .map(
                                      (assignment) => DropdownMenuItem<String>(
                                        value: assignment['id'] as String,
                                        child: Text(
                                          '${assignment['orders']?['order_number'] ?? assignment['order_id']} • ${assignment['orders']?['users']?['full_name'] ?? 'Customer'}',
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (value) {
                                  setState(() {
                                    _selectedAssignmentId = value;
                                  });
                                },
                              ),
                              const SizedBox(height: 16),
                              _buildAssignmentSummary(),
                              const SizedBox(height: 8),
                              Text(
                                'Proof Type',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade900,
                                ),
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<String>(
                                value: _selectedProofType,
                                decoration: const InputDecoration(
                                  border: OutlineInputBorder(),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'photo',
                                    child: Text('Photo Proof'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'signature',
                                    child: Text('Customer Signature'),
                                  ),
                                ],
                                onChanged: (value) {
                                  setState(() {
                                    _selectedProofType = value;
                                  });
                                },
                              ),
                              const SizedBox(height: 16),
                              if (_selectedProofType == 'photo') _buildPhotoPreview(),
                              if (_selectedProofType == 'signature') ...[
                                Text(
                                  'Customer Signature / Name',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey.shade900,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                TextField(
                                  controller: _signatureController,
                                  decoration: const InputDecoration(
                                    border: OutlineInputBorder(),
                                    hintText: 'Enter customer name or signature',
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],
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
                                maxLines: 3,
                                decoration: const InputDecoration(
                                  border: OutlineInputBorder(),
                                  hintText:
                                      'Add delivery notes or indicate who received the package.',
                                ),
                              ),
                              const SizedBox(height: 24),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: _isSubmitting ? null : _submitProof,
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 16),
                                    backgroundColor: Colors.green.shade600,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: Text(
                                    _isSubmitting
                                        ? 'Submitting...'
                                        : 'Submit Proof of Delivery',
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
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

