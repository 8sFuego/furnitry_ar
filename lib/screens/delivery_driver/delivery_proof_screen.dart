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
    debugPrint('[DeliveryProofScreen] Initializing proof of delivery screen');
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

  Map<String, dynamic>? get _submittedProof {
    final assignment = _selectedAssignment;
    if (assignment == null) return null;
    final proof = assignment['proof_of_delivery'];
    if (proof == null) return null;
    if (proof is Map<String, dynamic>) return proof;
    return null;
  }

  bool get _hasSubmittedProof => _submittedProof != null;

  Future<void> _loadAssignments() async {
    debugPrint('[DeliveryProofScreen] Loading delivered assignments for proof submission');
    setState(() {
      _isLoading = true;
    });
    try {
      final assignments = await _deliveryService.getAssignmentsPendingProof();
      debugPrint('[DeliveryProofScreen] Loaded ${assignments.length} delivered assignments');
      if (!mounted) return;
      setState(() {
        _assignments = assignments;
        if (!_assignments.any((assignment) => assignment['id'] == _selectedAssignmentId)) {
          _selectedAssignmentId = null;
        }
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('[DeliveryProofScreen] Error loading assignments: $e');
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
        const SnackBar(
          content: Text('Proof of delivery submitted successfully'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );

      // Reload assignments to get updated proof data
      await _loadAssignments();

      // Keep the assignment selected so user can see the submitted proof
      // The UI will automatically switch to view mode since proof now exists
      setState(() {
        _selectedProofType = 'photo';
        _signatureController.clear();
        _notesController.clear();
        _selectedPhotoBytes = null;
        _selectedPhotoFile = null;
        _selectedPhotoName = null;
      });
    } catch (e) {
      if (!mounted) return;
      final errorMessage = e.toString().contains('already been submitted')
          ? 'Proof of delivery has already been submitted for this order. Only one proof per order is allowed.'
          : 'Failed to submit proof: $e';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: Colors.red.shade600,
          duration: const Duration(seconds: 4),
        ),
      );
      // Reload assignments to show updated proof status
      await _loadAssignments();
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
    debugPrint('[DeliveryProofScreen] Building proof screen UI');
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            debugPrint('[DeliveryProofScreen] Back button pressed');
            Navigator.of(context).pop();
          },
        ),
        title: const Text('Submit Proof of Delivery'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              debugPrint('[DeliveryProofScreen] Refresh button pressed');
              _loadAssignments();
            },
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Container(
        color: const Color(0xFFF8FAFC),
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _selectedAssignmentId == null
                ? _buildAssignmentsList()
                : _buildProofSubmissionForm(),
      ),
    );
  }

  Widget _buildAssignmentsList() {
    if (_assignments.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.check_circle_outline,
                size: 80,
                color: Colors.grey.shade400,
              ),
              const SizedBox(height: 24),
              Text(
                'No Deliveries Ready for Proof',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  'Only deliveries with "delivered" status can have proof submitted.\n\nPlease update delivery status to "delivered" first.',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _loadAssignments,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        // Distinct header banner to make it clear this is the proof screen
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.green.shade50,
            border: Border(
              bottom: BorderSide(color: Colors.green.shade200, width: 2),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade600,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.camera_alt,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Submit Proof of Delivery',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Only deliveries with "delivered" status are shown',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.green.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Delivered Assignments',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade900,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.info_outline, size: 16, color: Colors.green.shade700),
                    const SizedBox(width: 8),
                    Text(
                      '${_assignments.length} delivered assignment${_assignments.length != 1 ? 's' : ''} ready for proof',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.green.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _assignments.length,
            itemBuilder: (context, index) {
              final assignment = _assignments[index];
              return _buildAssignmentCard(assignment);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAssignmentCard(Map<String, dynamic> assignment) {
    final order = assignment['orders'] as Map<String, dynamic>?;
    final orderNumber = order?['order_number']?.toString() ?? 'N/A';
    final customer = order?['users'] as Map<String, dynamic>?;
    final customerName = customer?['full_name']?.toString() ?? 'Customer';
    final customerPhone = customer?['phone_number']?.toString() ?? '—';
    final address = order?['shipping_address'] as Map<String, dynamic>? ?? {};
    final addressText = [
      address['street'],
      address['barangay'],
      address['city'],
      address['province'],
      address['postal_code'],
    ].whereType<String>().where((part) => part.trim().isNotEmpty).join(', ');
    
    final deliveredAt = assignment['delivered_at'] as String?;
    final hasProof = assignment['proof_of_delivery'] != null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedAssignmentId = assignment['id'] as String;
            // Load existing proof if available
            final proof = assignment['proof_of_delivery'] as Map<String, dynamic>?;
            if (proof != null) {
              _selectedProofType = proof['type'] as String? ?? 'photo';
              if (proof['signature'] != null) {
                _signatureController.text = proof['signature'] as String;
              }
              if (proof['notes'] != null) {
                _notesController.text = proof['notes'] as String;
              }
            } else {
              // Reset form when selecting new assignment without proof
              _selectedProofType = 'photo';
              _signatureController.clear();
              _notesController.clear();
            }
            _selectedPhotoFile = null;
            _selectedPhotoBytes = null;
            _selectedPhotoName = null;
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle, size: 16, color: Colors.green.shade700),
                        const SizedBox(width: 4),
                        Text(
                          'Delivered',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.green.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (hasProof) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified, size: 16, color: Colors.blue.shade700),
                          const SizedBox(width: 4),
                          Text(
                            'Proof Submitted',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.blue.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const Spacer(),
                  Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                    color: Colors.grey.shade400,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Order #$orderNumber',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.person_outline, size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      customerName,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.phone_outlined, size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 8),
                  Text(
                    customerPhone,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.location_on_outlined, size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      addressText.isEmpty ? 'Address not available' : addressText,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (deliveredAt != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.access_time, size: 16, color: Colors.grey.shade600),
                    const SizedBox(width: 8),
                    Text(
                      'Delivered: ${_formatDateTime(deliveredAt)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatDateTime(String? dateTimeString) {
    if (dateTimeString == null) return '—';
    try {
      final dateTime = DateTime.parse(dateTimeString);
      return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateTimeString;
    }
  }

  Widget _buildProofSubmissionForm() {
    final assignment = _selectedAssignment;
    if (assignment == null || assignment.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Assignment not found'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _selectedAssignmentId = null;
                });
              },
              child: const Text('Go Back'),
            ),
          ],
        ),
      );
    }

    // If proof already submitted, show view-only mode
    if (_hasSubmittedProof) {
      return _buildSubmittedProofView();
    }

    // Otherwise, show submission form
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Back button
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  setState(() {
                    _selectedAssignmentId = null;
                    _selectedProofType = 'photo';
                    _signatureController.clear();
                    _notesController.clear();
                    _selectedPhotoFile = null;
                    _selectedPhotoBytes = null;
                    _selectedPhotoName = null;
                  });
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Submit Proof',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildAssignmentSummary(),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
    );
  }

  Widget _buildSubmittedProofView() {
    final proof = _submittedProof!;
    final proofType = proof['type'] as String? ?? 'photo';
    final photoUrl = proof['photo_url'] as String?;
    final signature = proof['signature'] as String?;
    final notes = proof['notes'] as String?;
    final submittedAt = proof['submitted_at'] as String?;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Back button
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  setState(() {
                    _selectedAssignmentId = null;
                  });
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.verified, color: Colors.blue.shade600, size: 28),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Proof Already Submitted',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Info banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.shade200),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: Colors.blue.shade700),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Only one proof of delivery can be submitted per order. This proof has already been submitted.',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.blue.shade900,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildAssignmentSummary(),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.check_circle, color: Colors.green.shade600, size: 24),
                      const SizedBox(width: 8),
                      Text(
                        'Submitted Proof Details',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  // Proof Type
                  _buildProofDetailRow(
                    'Proof Type',
                    proofType == 'photo' ? 'Photo Proof' : 'Customer Signature',
                    Icons.category,
                  ),
                  const SizedBox(height: 16),
                  // Photo or Signature
                  if (proofType == 'photo' && photoUrl != null) ...[
                    Text(
                      'Proof Photo',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        constraints: const BoxConstraints(maxHeight: 400),
                        child: Image.network(
                          photoUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              height: 200,
                              decoration: BoxDecoration(
                                color: Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.broken_image, size: 48, color: Colors.grey.shade400),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Failed to load image',
                                    style: TextStyle(color: Colors.grey.shade600),
                                  ),
                                ],
                              ),
                            );
                          },
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Container(
                              height: 200,
                              decoration: BoxDecoration(
                                color: Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: CircularProgressIndicator(
                                  value: loadingProgress.expectedTotalBytes != null
                                      ? loadingProgress.cumulativeBytesLoaded /
                                          loadingProgress.expectedTotalBytes!
                                      : null,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ] else if (proofType == 'signature' && signature != null) ...[
                    _buildProofDetailRow(
                      'Customer Signature / Name',
                      signature,
                      Icons.edit,
                    ),
                    const SizedBox(height: 16),
                  ],
                  // Notes
                  if (notes != null && notes.isNotEmpty) ...[
                    Text(
                      'Delivery Notes',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Text(
                        notes,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  // Submitted At
                  if (submittedAt != null)
                    _buildProofDetailRow(
                      'Submitted At',
                      _formatDateTime(submittedAt),
                      Icons.access_time,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProofDetailRow(String label, String value, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Colors.grey.shade600),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey.shade900,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

