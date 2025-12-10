import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'dart:io';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import '../services/custom_design_service.dart';
import '../utils/model_url_helper.dart';
import '../services/customer_materials_service.dart';
import '../services/customer_finishes_service.dart';
import '../services/customer_fabrics_service.dart';
import '../services/customer_add_ons_service.dart';
import '../services/furniture_service.dart';
import '../services/storage_service.dart';
import '../utils/date_time_utils.dart';
import 'custom_design_form_screen.dart';
import 'custom_design_checkout_screen.dart';

class CustomDesignDetailScreen extends StatefulWidget {
  final String designId;

  const CustomDesignDetailScreen({
    super.key,
    required this.designId,
  });

  @override
  State<CustomDesignDetailScreen> createState() => _CustomDesignDetailScreenState();
}

class _CustomDesignDetailScreenState extends State<CustomDesignDetailScreen> {
  final _customDesignService = CustomDesignService();
  final _materialsService = CustomerMaterialsService();
  final _finishesService = CustomerFinishesService();
  final _fabricsService = CustomerFabricsService();
  final _addOnsService = CustomerAddOnsService();
  final _furnitureService = FurnitureService();
  final _storageService = StorageService();
  final _imagePicker = ImagePicker();
  
  Map<String, dynamic>? _design;
  bool _isLoading = true;
  final _negotiationPriceController = TextEditingController();
  final _negotiationNotesController = TextEditingController();
  bool _isNegotiating = false;
  bool _isProcessing = false;
  List<Map<String, dynamic>> _installments = [];
  
  // Details for selected options
  Map<String, dynamic>? _selectedMaterial;
  Map<String, dynamic>? _selectedFinish;
  Map<String, dynamic>? _selectedFabric;
  List<Map<String, dynamic>> _selectedAddOns = [];
  String? _previewModelUrl;
  bool _isPreviewResolving = false;

  @override
  void initState() {
    super.initState();
    _loadDesignDetails();
  }

  @override
  void dispose() {
    _negotiationPriceController.dispose();
    _negotiationNotesController.dispose();
    super.dispose();
  }

  Future<void> _loadDesignDetails() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final design = await _customDesignService.getCustomDesignById(widget.designId);
      if (design != null) {
        setState(() {
          _design = design;
          _previewModelUrl = design['preview_model_url'] as String?;
        });
        
        // Load selected materials, finishes, fabrics, add-ons details
        await _loadSelectedOptionsDetails(design['specifications']);
        
        // Load payment installments if payment exists
        if (design['payment_id'] != null) {
          try {
            final installments = await _customDesignService.getPaymentInstallments(widget.designId);
            setState(() {
              _installments = installments;
            });
          } catch (e) {
            // Installments might not exist, that's okay
            debugPrint('Error loading installments: $e');
          }
        }
      }
      
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading design details: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadSelectedOptionsDetails(Map<String, dynamic>? specs) async {
    if (specs == null) {
      await _resolvePreviewModel(null);
      return;
    }

    try {
      // Load material
      final materialId = specs['material_id'] as String?;
      if (materialId != null) {
        final materials = await _materialsService.getAllMaterials();
        _selectedMaterial = materials.firstWhere(
          (m) => m['id'] == materialId,
          orElse: () => <String, dynamic>{},
        );

        // Load finish (only if material exists)
        final finishId = specs['finish_id'] as String?;
        if (finishId != null) {
          final finishes = await _finishesService.getAllFinishes(materialId: materialId);
          _selectedFinish = finishes.firstWhere(
            (f) => f['id'] == finishId,
            orElse: () => <String, dynamic>{},
          );
        }
      }

      // Load fabric
      final fabricId = specs['fabric_id'] as String?;
      if (fabricId != null) {
        final fabrics = await _fabricsService.getAllFabrics();
        _selectedFabric = fabrics.firstWhere(
          (f) => f['id'] == fabricId,
          orElse: () => <String, dynamic>{},
        );
      }

      // Load add-ons
      final addOnIds = specs['add_on_ids'] as List?;
      if (addOnIds != null && addOnIds.isNotEmpty) {
        final furnitureType = specs['furniture_type'] as String?;
        if (furnitureType != null) {
          final addOns = await _addOnsService.getAddOnsByFurnitureType(furnitureType);
          _selectedAddOns = addOns.where((a) => addOnIds.contains(a['id'])).toList();
        }
      }

      if (mounted) {
        setState(() {});
      }
      await _resolvePreviewModel(specs);
    } catch (e) {
      // Silently fail, details will just not show
      debugPrint('Error loading specification details: $e');
    }
  }

  Future<void> _resolvePreviewModel(Map<String, dynamic>? specs) async {
    if (_previewModelUrl != null) {
      if (mounted) {
        setState(() => _isPreviewResolving = false);
      }
      return;
    }

    if (!mounted) return;

    setState(() => _isPreviewResolving = true);
    try {
      String? modelUrl = _extract3DModelUrlFromFiles(_design?['design_files'] as List?);

      if (modelUrl == null && specs != null) {
        final materialId = specs['material_id'] as String?;
        final finishId = specs['finish_id'] as String?;
        final fabricId = specs['fabric_id'] as String?;

        if (materialId != null || finishId != null || fabricId != null) {
          final variant = await _furnitureService.findFurnitureVariant(
            materialId: materialId,
            finishId: finishId,
            fabricId: fabricId,
          );
          modelUrl = variant?['ar_model_url'] as String?;
        }
      }

      if (!mounted) return;
      setState(() {
        _previewModelUrl = modelUrl ?? _previewModelUrl;
        _isPreviewResolving = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _previewModelUrl = null;
        _isPreviewResolving = false;
      });
    }
  }

  String? _extract3DModelUrlFromFiles(List? files) {
    if (files == null) return null;
    for (final file in files) {
      final url = _normalizeFileUrl(file);
      if (_is3DModelUrl(url)) {
        return url;
      }
    }
    return null;
  }

  String? _normalizeFileUrl(dynamic file) {
    if (file == null) return null;
    if (file is String) return file;
    if (file is Map<String, dynamic>) {
      return file['url']?.toString() ??
          file['path']?.toString() ??
          file['file_url']?.toString();
    }
    return null;
  }

  bool _is3DModelUrl(String? url) {
    if (url == null) return false;
    final lower = url.toLowerCase();
    return lower.endsWith('.glb') || lower.endsWith('.gltf');
  }

  Future<void> _cancelDesign() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Design'),
        content: const Text('Are you sure you want to cancel this design? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _customDesignService.cancelCustomDesign(widget.designId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Design cancelled successfully'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.of(context).pop();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error cancelling design: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Design Details')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_design == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Design Details')),
        body: const Center(child: Text('Design not found')),
      );
    }

    final title = _design!['title'] as String? ?? 'Untitled Design';
    final description = _design!['description'] as String?;
    final status = _design!['status'] as String? ?? 'pending';
    final createdAt = _design!['created_at'] as String?;
    final updatedAt = _design!['updated_at'] as String?;
    final estimatedPrice = _design!['estimated_price'] as num?;
    final finalPrice = _design!['final_price'] as num?;
    final negotiationPrice = _design!['negotiation_price'] as num?;
    final paymentStatus = _design!['payment_status'] as String? ?? 'pending';
    final paymentPlan = _design!['payment_plan'] as String?;
    final adminNotes = _design!['admin_notes'] as String?;
    final designFiles = _design!['design_files'] as List?;
    final specifications = _design!['specifications'] as Map<String, dynamic>?;
    final canEdit = status == 'pending' || status == 'rejected';
    final canCancel = status == 'pending' || status == 'rejected';
    final displayPrice = finalPrice ?? estimatedPrice;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Design Details'),
        actions: [
          if (canEdit)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CustomDesignFormScreen(existingDesign: _design),
                  ),
                );
                if (result == true) {
                  _loadDesignDetails();
                }
              },
              tooltip: 'Edit Design',
            ),
          if (canCancel)
            IconButton(
              icon: const Icon(Icons.cancel),
              onPressed: _cancelDesign,
              tooltip: 'Cancel Design',
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status Card
            Card(
              color: _getStatusColor(status).withOpacity(0.1),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      _getStatusIcon(status),
                      color: _getStatusColor(status),
                      size: 32,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Status: ${status.toUpperCase()}',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: _getStatusColor(status),
                            ),
                          ),
                          if (createdAt != null)
                            Text(
                              'Submitted: ${_formatDate(createdAt)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Title
            _buildSectionHeader('Design Information', Icons.design_services),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (displayPrice != null && status != 'approved') ...[
                      const SizedBox(height: 8),
                      Text(
                        'Estimated Price: ₱${displayPrice.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          color: Colors.brown.shade700,
                        ),
                      ),
                    ],
                    if (description != null && description.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Divider(),
                      const SizedBox(height: 12),
                      Text(
                        description,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Specifications
            if (specifications != null && specifications.isNotEmpty) ...[
              const SizedBox(height: 24),
              _buildSectionHeader('Specifications', Icons.info),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Furniture Type
                      if (specifications['furniture_type'] != null) ...[
                        _buildInfoRow(
                          'Furniture Type',
                          specifications['furniture_type']
                              .toString()
                              .split('_')
                              .map((word) => word[0].toUpperCase() + word.substring(1))
                              .join(' '),
                        ),
                        if (_hasMoreSpecs(specifications, 'furniture_type')) const Divider(),
                      ],

                      // Dimensions
                      if (specifications['width'] != null ||
                          specifications['height'] != null ||
                          specifications['depth'] != null) ...[
                        _buildInfoRow(
                          'Dimensions',
                          '${specifications['width'] ?? '-'} × ${specifications['height'] ?? '-'} × ${specifications['depth'] ?? '-'} ${specifications['unit'] ?? 'cm'}',
                        ),
                        if (_hasMoreSpecs(specifications, 'width', 'height', 'depth', 'unit'))
                          const Divider(),
                      ],

                      // Material
                      if (_selectedMaterial != null && _selectedMaterial!.isNotEmpty) ...[
                        _buildInfoRow(
                          'Material',
                          '${_selectedMaterial!['name'] ?? 'Unknown'}${_selectedMaterial!['type'] != null ? ' (${_selectedMaterial!['type']})' : ''}',
                        ),
                        if (_hasMoreSpecs(specifications, 'material_id')) const Divider(),
                      ],

                      // Finish
                      if (_selectedFinish != null && _selectedFinish!.isNotEmpty) ...[
                        _buildInfoRow('Finish', _selectedFinish!['name'] ?? 'Unknown'),
                        if (_hasMoreSpecs(specifications, 'finish_id')) const Divider(),
                      ],

                      // Fabric
                      if (_selectedFabric != null && _selectedFabric!.isNotEmpty) ...[
                        _buildInfoRow(
                          'Fabric',
                          '${_selectedFabric!['name'] ?? 'Unknown'}${_selectedFabric!['color'] != null ? ' (${_selectedFabric!['color']})' : ''}',
                        ),
                        if (_hasMoreSpecs(specifications, 'fabric_id')) const Divider(),
                      ],

                      // Add-ons
                      if (_selectedAddOns.isNotEmpty) ...[
                        _buildInfoRow(
                          'Add-ons',
                          _selectedAddOns.map((a) => a['name'] ?? 'Unknown').join(', '),
                        ),
                        if (_hasMoreSpecs(specifications, 'add_on_ids')) const Divider(),
                      ],

                      if (_isPreviewResolving) ...[
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Loading 3D preview...',
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ] else if (_previewModelUrl != null) ...[
                        const SizedBox(height: 16),
                        const Divider(),
                        const SizedBox(height: 12),
                        Text(
                          '3D Preview',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Colors.grey.shade800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        AspectRatio(
                          aspectRatio: 1,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.shade200),
                                color: Colors.white,
                              ),
                              child: ModelViewer(
                                src: ModelUrlHelper.getModelUrl(_previewModelUrl!),
                                autoRotate: true,
                                cameraControls: true,
                                backgroundColor: Colors.white,
                                ar: false,
                              ),
                            ),
                          ),
                        ),
                      ],

                      // Additional Notes
                      if (specifications['notes'] != null &&
                          specifications['notes'].toString().isNotEmpty) ...[
                        _buildInfoRow('Notes', specifications['notes'].toString()),
                      ],
                    ],
                  ),
                ),
              ),
            ],

            // Design Images
            if (designFiles != null && designFiles.isNotEmpty) ...[
              const SizedBox(height: 24),
              _buildSectionHeader('Design Images', Icons.photo_library),
              const SizedBox(height: 12),
              SizedBox(
                height: 200,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: designFiles.length,
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          designFiles[index] as String,
                          width: 200,
                          height: 200,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            width: 200,
                            height: 200,
                            color: Colors.grey.shade200,
                            child: const Icon(Icons.image_not_supported),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],

            // Price and Admin Notes (if approved)
            if (status == 'approved') ...[
              const SizedBox(height: 24),
              _buildSectionHeader('Pricing & Review', Icons.attach_money),
              const SizedBox(height: 12),
              Card(
                color: Colors.green.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (displayPrice != null)
                        Text(
                          'Approved Price: ₱${displayPrice.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade700,
                          ),
                        ),
                      if (negotiationPrice != null && paymentStatus == 'negotiating')
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'Your Offer: ₱${negotiationPrice.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.orange.shade700,
                            ),
                          ),
                        ),
                      if (paymentPlan != null && paymentStatus == 'accepted')
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'Payment Plan: ${paymentPlan == 'full' ? 'Full Payment' : '3-Month Installment'}',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                      if (adminNotes != null && adminNotes.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        const Divider(),
                        const SizedBox(height: 12),
                        const Text(
                          'Admin Notes:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(adminNotes),
                      ],
                    ],
                  ),
                ),
              ),
            ] else if (adminNotes != null && adminNotes.isNotEmpty) ...[
              const SizedBox(height: 24),
              _buildSectionHeader('Admin Notes', Icons.note),
              const SizedBox(height: 12),
              Card(
                color: Colors.blue.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(adminNotes),
                ),
              ),
            ],

            // Negotiation and Payment Actions (if approved)
            if (status == 'approved') ...[
              const SizedBox(height: 24),
              _buildPriceActionSection(),
            ],

            // Timeline
            const SizedBox(height: 24),
            _buildSectionHeader('Timeline', Icons.timeline),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    if (createdAt != null)
                      _buildInfoRow('Submitted On', _formatDateTime(createdAt)),
                    if (updatedAt != null && updatedAt != createdAt)
                      _buildInfoRow('Last Updated', _formatDateTime(updatedAt)),
                  ],
                ),
              ),
            ),
          ],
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

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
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
              style: const TextStyle(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _hasMoreSpecs(Map<String, dynamic> specs, [String? exclude1, String? exclude2, String? exclude3, String? exclude4]) {
    final excludeKeys = {exclude1, exclude2, exclude3, exclude4}.whereType<String>().toSet();
    return specs.keys.any((key) => 
      !excludeKeys.contains(key) && 
      key != 'notes' && 
      specs[key] != null && 
      (specs[key] is! List || (specs[key] as List).isNotEmpty)
    );
  }

  String _formatDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) return 'N/A';
    return DateTimeUtils.formatToPhilippineTime(dateString, format: 'MMM dd, yyyy');
  }

  String _formatDateTime(String? dateString) {
    if (dateString == null || dateString.isEmpty) return 'N/A';
    return DateTimeUtils.formatToPhilippineTime(dateString);
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'reviewing':
        return Colors.blue;
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'cancelled':
        return Colors.grey;
      case 'in_production':
        return Colors.purple;
      case 'completed':
        return Colors.teal;
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Icons.pending;
      case 'reviewing':
        return Icons.rate_review;
      case 'approved':
        return Icons.check_circle;
      case 'rejected':
        return Icons.cancel;
      case 'cancelled':
        return Icons.cancel_outlined;
      case 'in_production':
        return Icons.build;
      case 'completed':
        return Icons.check_circle_outline;
      default:
        return Icons.info;
    }
  }

  Widget _buildPriceActionSection() {
    final status = _design!['status'] as String?;
    final paymentStatus = _design!['payment_status'] as String? ?? 'pending';
    final finalPrice = _design!['final_price'] as num? ?? _design!['estimated_price'] as num?;

    if (status == 'price_accepted' || paymentStatus == 'accepted' || paymentStatus == 'payment_pending' || paymentStatus == 'paid') {
      // Show payment status or proceed to payment
      return Card(
        color: Colors.blue.shade50,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                paymentStatus == 'paid' 
                    ? 'Payment Completed' 
                    : paymentStatus == 'payment_pending'
                        ? 'Payment Pending'
                        : 'Price Accepted',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (status == 'price_accepted' || paymentStatus == 'accepted') ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _isProcessing ? null : () => _showPaymentOptions(),
                  icon: const Icon(Icons.payment),
                  label: const Text('Proceed to Payment'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ],
              // Show installments and early payment option if payment is pending and installment
              if (paymentStatus == 'payment_pending' && _installments.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 8),
                Text(
                  'Installment Schedule',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 12),
                ..._installments.map((inst) {
                  final instNum = inst['installment_number'] as int? ?? 0;
                  final amount = (inst['amount'] as num?)?.toDouble() ?? 0.0;
                  final status = inst['status'] as String? ?? 'pending';
                  final dueDate = inst['due_date'] as String?;
                  final isPaid = status == 'paid' || status == 'completed';
                  
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isPaid ? Colors.green.shade50 : Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isPaid ? Colors.green.shade300 : Colors.grey.shade300,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: isPaid ? Colors.green.shade100 : Colors.blue.shade100,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              '$instNum',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isPaid ? Colors.green.shade700 : Colors.blue.shade700,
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
                                'Month $instNum',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              if (dueDate != null)
                                Text(
                                  DateFormat('MMM dd, yyyy').format(DateTime.parse(dueDate)),
                                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                ),
                            ],
                          ),
                        ),
                        Text(
                          '₱${amount.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isPaid ? Colors.green.shade700 : Colors.blue.shade700,
                          ),
                        ),
                        if (isPaid) ...[
                          const SizedBox(width: 8),
                          Icon(Icons.check_circle, color: Colors.green.shade700, size: 20),
                        ],
                      ],
                    ),
                  );
                }).toList(),
                const SizedBox(height: 12),
                // Early payment option
                if (_installments.any((inst) {
                  final status = inst['status'] as String? ?? 'pending';
                  return status != 'paid' && status != 'completed';
                })) ...[
                  Builder(
                    builder: (context) {
                      final unpaidInstallments = _installments.where((inst) {
                        final status = inst['status'] as String? ?? 'pending';
                        return status != 'paid' && status != 'completed';
                      }).toList();
                      final remainingBalance = unpaidInstallments.fold<double>(
                        0.0,
                        (sum, inst) => sum + ((inst['amount'] as num?)?.toDouble() ?? 0.0),
                      );
                      
                      return OutlinedButton.icon(
                        onPressed: _isProcessing ? null : () => _showEarlyPaymentDialog(remainingBalance),
                        icon: const Icon(Icons.payment),
                        label: Text('Pay Remaining Balance: ₱${remainingBalance.toStringAsFixed(2)}'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.blue.shade700,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ],
          ),
        ),
      );
    } else if (paymentStatus == 'negotiating') {
      // Show negotiation in progress
      return Card(
        color: Colors.orange.shade50,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Negotiation in Progress',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Your price negotiation is being reviewed by our team. We will get back to you soon.',
                style: TextStyle(fontSize: 14),
              ),
            ],
          ),
        ),
      );
    } else if (paymentStatus == 'declined') {
      // Show declined message
      return Card(
        color: Colors.red.shade50,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Price Declined',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.red,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'The price negotiation has been declined. Please contact support for more information.',
                style: TextStyle(fontSize: 14),
              ),
            ],
          ),
        ),
      );
    } else {
      // Show negotiate/accept/decline options
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_isNegotiating) ...[
                Text(
                  'Price: ₱${finalPrice?.toStringAsFixed(2) ?? '0.00'}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => setState(() => _isNegotiating = true),
                        icon: const Icon(Icons.handshake),
                        label: const Text('Negotiate'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _isProcessing ? null : () => _acceptPrice(),
                        icon: const Icon(Icons.check),
                        label: const Text('Accept'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _isProcessing ? null : () => _declinePrice(),
                  child: const Text('Decline'),
                ),
              ] else ...[
                const Text(
                  'Negotiate Price',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _negotiationPriceController,
                  decoration: const InputDecoration(
                    labelText: 'Your Proposed Price (₱)',
                    border: OutlineInputBorder(),
                    prefixText: '₱ ',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _negotiationNotesController,
                  decoration: const InputDecoration(
                    labelText: 'Notes (Optional)',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 3,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setState(() {
                          _isNegotiating = false;
                          _negotiationPriceController.clear();
                          _negotiationNotesController.clear();
                        }),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isProcessing ? null : () => _submitNegotiation(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white,
                        ),
                        child: _isProcessing
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Submit'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      );
    }
  }

  Future<void> _submitNegotiation() async {
    final priceText = _negotiationPriceController.text.trim();
    final price = double.tryParse(priceText);
    
    if (price == null || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid price'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isProcessing = true);
    try {
      await _customDesignService.negotiatePrice(
        widget.designId,
        price,
        _negotiationNotesController.text.trim().isEmpty 
            ? null 
            : _negotiationNotesController.text.trim(),
      );
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Price negotiation submitted successfully'),
            backgroundColor: Colors.green,
          ),
        );
        setState(() {
          _isNegotiating = false;
          _negotiationPriceController.clear();
          _negotiationNotesController.clear();
        });
        _loadDesignDetails();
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
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _acceptPrice() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Accept Price'),
        content: const Text('Do you want to accept this price and proceed to payment?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Accept'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    // Show payment plan selection
    final selectedPaymentPlan = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Select Payment Plan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('Full Payment'),
              subtitle: const Text('Pay the full amount now'),
              leading: const Icon(Icons.payment),
              onTap: () => Navigator.of(context).pop('full'),
            ),
            ListTile(
              title: const Text('3-Month Installment'),
              subtitle: const Text('Pay in 3 monthly installments'),
              leading: const Icon(Icons.calendar_month),
              onTap: () => Navigator.of(context).pop('installment_3months'),
            ),
          ],
        ),
      ),
    );

    if (selectedPaymentPlan == null) return;

    setState(() => _isProcessing = true);
    try {
      await _customDesignService.acceptPrice(widget.designId, selectedPaymentPlan);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Price accepted successfully'),
            backgroundColor: Colors.green,
          ),
        );
        _loadDesignDetails();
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
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _declinePrice() async {
    final reasonController = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Decline Price'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Are you sure you want to decline this price?'),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Reason (Optional)',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Decline'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isProcessing = true);
    try {
      await _customDesignService.declinePrice(
        widget.designId,
        reasonController.text.trim().isEmpty ? null : reasonController.text.trim(),
      );
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Price declined'),
            backgroundColor: Colors.orange,
          ),
        );
        _loadDesignDetails();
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
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _showPaymentOptions() async {
    // Navigate to checkout screen
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CustomDesignCheckoutScreen(designId: widget.designId),
      ),
    );
    
    if (result == true) {
      _loadDesignDetails();
    }
  }

  Future<void> _showEarlyPaymentDialog(double remainingBalance) async {
    final referenceNumberController = TextEditingController();
    String selectedPaymentMethod = 'gcash';
    File? proofImage;
    Uint8List? proofImageBytes; // For web
    bool isUploading = false;
    bool isProcessing = false;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Pay Remaining Balance'),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        const Text('Remaining Balance'),
                        Text(
                          '₱${remainingBalance.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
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
                        selectedPaymentMethod = value!;
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: referenceNumberController,
                    decoration: const InputDecoration(
                      labelText: 'Reference Number *',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Payment Proof *', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (proofImage != null || proofImageBytes != null)
                    Container(
                      height: 150,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: kIsWeb && proofImageBytes != null
                            ? Image.memory(proofImageBytes!, fit: BoxFit.cover)
                            : proofImage != null
                                ? Image.file(proofImage!, fit: BoxFit.cover)
                                : const SizedBox(),
                      ),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        final pickedFile = await _imagePicker.pickImage(
                          source: ImageSource.gallery,
                          maxWidth: 1920,
                          maxHeight: 1920,
                          imageQuality: 85,
                        );
                        if (pickedFile != null) {
                          if (kIsWeb) {
                            final bytes = await pickedFile.readAsBytes();
                            setDialogState(() {
                              proofImageBytes = bytes;
                              proofImage = null;
                            });
                          } else {
                            setDialogState(() {
                              proofImage = File(pickedFile.path);
                              proofImageBytes = null;
                            });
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
                    icon: const Icon(Icons.upload_file),
                    label: Text((proofImage != null || proofImageBytes != null) ? 'Change Image' : 'Upload Proof'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isProcessing ? null : () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: isProcessing || isUploading
                  ? null
                  : () async {
                      if (referenceNumberController.text.trim().isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please enter reference number'),
                            backgroundColor: Colors.red,
                          ),
                        );
                        return;
                      }
                      if (proofImage == null && proofImageBytes == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please upload payment proof'),
                            backgroundColor: Colors.red,
                          ),
                        );
                        return;
                      }

                      setDialogState(() => isProcessing = true);
                      try {
                        setDialogState(() => isUploading = true);
                        String proofUrl;
                        if (kIsWeb && proofImageBytes != null) {
                          final fileName = '${DateTime.now().millisecondsSinceEpoch}_proof.jpg';
                          final filePath = 'proofs/$fileName';
                          proofUrl = await _storageService.uploadImageBytes(
                            bytes: proofImageBytes!,
                            bucketName: 'payment-proofs',
                            filePath: filePath,
                          );
                        } else if (proofImage != null) {
                          proofUrl = await _storageService.uploadPaymentProof(proofImage!);
                        } else {
                          throw Exception('No proof image available');
                        }
                        setDialogState(() => isUploading = false);

                        await _customDesignService.payRemainingBalance(
                          designId: widget.designId,
                          paymentMethod: selectedPaymentMethod,
                          referenceNumber: referenceNumberController.text.trim(),
                          proofImageUrl: proofUrl,
                        );

                        if (mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Early payment submitted successfully!'),
                              backgroundColor: Colors.green,
                            ),
                          );
                          _loadDesignDetails();
                        }
                      } catch (e) {
                        setDialogState(() {
                          isProcessing = false;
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
              child: isProcessing || isUploading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Submit Payment'),
            ),
          ],
        ),
      ),
    );
  }
}

