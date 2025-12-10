import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../services/warranty_service.dart';
import '../services/storage_service.dart';
import 'warranty_claim_detail_screen.dart';

class WarrantyClaimFormScreen extends StatefulWidget {
  final String warrantyId;
  final String orderId;
  final String orderItemId;

  const WarrantyClaimFormScreen({
    super.key,
    required this.warrantyId,
    required this.orderId,
    required this.orderItemId,
  });

  @override
  State<WarrantyClaimFormScreen> createState() => _WarrantyClaimFormScreenState();
}

class _WarrantyClaimFormScreenState extends State<WarrantyClaimFormScreen> {
  final _warrantyService = WarrantyService();
  final _storageService = StorageService();
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  
  String? _selectedClaimType;
  List<File> _selectedImages = [];
  bool _isSubmitting = false;
  bool _isCheckingClaim = true;
  Map<String, dynamic>? _existingClaim;

  final List<String> _claimTypes = [
    'damage',
    'defect',
    'delivery_issue',
    'other',
  ];

  @override
  void initState() {
    super.initState();
    _checkExistingClaim();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _checkExistingClaim() async {
    try {
      final warranty = await _warrantyService.getWarrantyById(widget.warrantyId);
      if (warranty != null) {
        // Check if warranty is expired
        final status = warranty['status'] as String?;
        final warrantyEndDate = warranty['warranty_end_date'] as String?;
        final isExpired = status == 'expired' || 
                         (warrantyEndDate != null && 
                          DateTime.parse(warrantyEndDate).isBefore(DateTime.now()));
        
        if (isExpired) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('This warranty has expired. You cannot file a claim.'),
                backgroundColor: Colors.red,
                duration: Duration(seconds: 3),
              ),
            );
            Navigator.pop(context);
          }
          return;
        }
        
        final claimsRaw = warranty['warranty_claims'] as List<dynamic>? ?? [];
        if (claimsRaw.isNotEmpty) {
          final existingClaimId = (claimsRaw.first as Map<String, dynamic>?)?['id'] as String?;
          if (existingClaimId != null && mounted) {
            // Navigate to claim detail screen instead of showing form
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => WarrantyClaimDetailScreen(
                  claimId: existingClaimId,
                ),
              ),
            );
            return;
          }
        }
      }
      setState(() {
        _isCheckingClaim = false;
      });
    } catch (e) {
      setState(() {
        _isCheckingClaim = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error checking existing claim: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _pickImages() async {
    try {
      final ImagePicker picker = ImagePicker();
      final List<XFile> images = await picker.pickMultiImage();
      
      if (images.isNotEmpty) {
        setState(() {
          _selectedImages = images.map((xFile) => File(xFile.path)).toList();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking images: $e')),
        );
      }
    }
  }

  Future<void> _submitClaim() async {
    // Check if claim already exists
    if (_existingClaim != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('A claim already exists for this warranty. You cannot submit another claim.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedClaimType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a claim type')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // Upload images if any
      List<String> imageUrls = [];
      if (_selectedImages.isNotEmpty) {
        for (var image in _selectedImages) {
          final url = await _storageService.uploadWarrantyClaimImage(image);
          imageUrls.add(url);
        }
      }

      // Create warranty claim
      await _warrantyService.createWarrantyClaim(
        warrantyId: widget.warrantyId,
        orderId: widget.orderId,
        orderItemId: widget.orderItemId,
        claimType: _selectedClaimType!,
        description: _descriptionController.text.trim(),
        imageUrls: imageUrls.isNotEmpty ? imageUrls : null,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Warranty claim submitted successfully'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error submitting claim: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingClaim) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('File Warranty Claim'),
          backgroundColor: Colors.brown.shade700,
          foregroundColor: Colors.white,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    // This should not be reached if existing claim is found (will navigate to detail screen)
    // But keeping as fallback
    if (_existingClaim != null) {
      final existingClaimId = _existingClaim!['id'] as String?;
      if (existingClaimId != null) {
        // Navigate to claim detail screen
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => WarrantyClaimDetailScreen(
                  claimId: existingClaimId,
                ),
              ),
            );
          }
        });
        return Scaffold(
          appBar: AppBar(
            title: const Text('Warranty Claim'),
            backgroundColor: Colors.brown.shade700,
            foregroundColor: Colors.white,
          ),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('File Warranty Claim'),
        backgroundColor: Colors.brown.shade700,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Claim Type
              DropdownButtonFormField<String>(
                value: _selectedClaimType,
                decoration: const InputDecoration(
                  labelText: 'Claim Type *',
                  border: OutlineInputBorder(),
                ),
                items: _claimTypes.map((type) {
                  return DropdownMenuItem(
                    value: type,
                    child: Text(_getClaimTypeLabel(type)),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() => _selectedClaimType = value);
                },
                validator: (value) {
                  if (value == null) {
                    return 'Please select a claim type';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Description
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description *',
                  hintText: 'Describe the issue in detail...',
                  border: OutlineInputBorder(),
                ),
                maxLines: 5,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please provide a description';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Images
              const Text(
                'Upload Images (Optional)',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _pickImages,
                icon: const Icon(Icons.add_photo_alternate),
                label: const Text('Select Images'),
              ),
              if (_selectedImages.isNotEmpty) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 100,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _selectedImages.length,
                    itemBuilder: (context, index) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                _selectedImages[index],
                                width: 100,
                                height: 100,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: IconButton(
                                icon: const Icon(Icons.close, size: 20),
                                color: Colors.red,
                                onPressed: () {
                                  setState(() {
                                    _selectedImages.removeAt(index);
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 24),

              // Submit Button
              ElevatedButton(
                onPressed: _isSubmitting ? null : _submitClaim,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isSubmitting
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Submit Claim'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getClaimTypeLabel(String type) {
    switch (type) {
      case 'damage':
        return 'Damage';
      case 'defect':
        return 'Defect';
      case 'delivery_issue':
        return 'Delivery Issue';
      case 'other':
        return 'Other';
      default:
        return type;
    }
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

  String _getResolutionTypeLabel(String? type) {
    switch (type) {
      case 'repair':
        return 'Repair';
      case 'replacement':
        return 'Replacement';
      case 'refund':
        return 'Refund';
      case 'partial_refund':
        return 'Partial Refund';
      case 'denied':
        return 'Denied';
      default:
        return type ?? 'Unknown';
    }
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateString;
    }
  }

  Widget _buildDetailRow(String label, String value, {bool isMultiline = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: isMultiline ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}

