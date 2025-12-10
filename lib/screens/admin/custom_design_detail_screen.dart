import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import '../../services/admin_custom_design_service.dart';
import '../../utils/model_url_helper.dart';
import '../../utils/date_time_utils.dart';
import '../../services/customer_materials_service.dart';
import '../../services/customer_finishes_service.dart';
import '../../services/customer_fabrics_service.dart';
import '../../services/customer_add_ons_service.dart';
import '../../services/furniture_service.dart';
import '../../services/storage_service.dart';

class AdminCustomDesignDetailScreen extends StatefulWidget {
  final String designId;

  const AdminCustomDesignDetailScreen({
    super.key,
    required this.designId,
  });

  @override
  State<AdminCustomDesignDetailScreen> createState() => _AdminCustomDesignDetailScreenState();
}

class _AdminCustomDesignDetailScreenState extends State<AdminCustomDesignDetailScreen> {
  final _adminCustomDesignService = AdminCustomDesignService();
  final _materialsService = CustomerMaterialsService();
  final _finishesService = CustomerFinishesService();
  final _fabricsService = CustomerFabricsService();
  final _addOnsService = CustomerAddOnsService();
  final _furnitureService = FurnitureService();
  final _storageService = StorageService();
  
  Map<String, dynamic>? _design;
  bool _isLoading = true;
  bool _isUpdating = false;
  
  final _statusController = TextEditingController();
  final _notesController = TextEditingController();
  final _estimatedPriceController = TextEditingController();
  final _counterPriceController = TextEditingController();
  final _negotiationNotesController = TextEditingController();
  bool _isRespondingToNegotiation = false;
  
  // Details for selected options
  Map<String, dynamic>? _selectedMaterial;
  Map<String, dynamic>? _selectedFinish;
  Map<String, dynamic>? _selectedFabric;
  List<Map<String, dynamic>> _selectedAddOns = [];
  String? _previewModelUrl;
  bool _isPreviewResolving = false;
  bool _isUploadingPreviewModel = false;

  @override
  void initState() {
    super.initState();
    _loadDesignDetails();
  }

  @override
  void dispose() {
    _statusController.dispose();
    _notesController.dispose();
    _estimatedPriceController.dispose();
    _counterPriceController.dispose();
    _negotiationNotesController.dispose();
    super.dispose();
  }

  Future<void> _loadDesignDetails() async {
    setState(() => _isLoading = true);
    try {
      final design = await _adminCustomDesignService.getCustomDesignById(widget.designId);
      if (design != null) {
        setState(() {
          _design = design;
          _statusController.text = design['status'] ?? 'pending';
          _notesController.text = design['admin_notes'] ?? '';
          _estimatedPriceController.text = design['estimated_price']?.toString() ?? '';
          _previewModelUrl = design['preview_model_url'] as String?;
        });
        
        // Load selected materials, finishes, fabrics, add-ons details
        await _loadSelectedOptionsDetails(design['specifications']);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading design: $e')),
        );
      }
    } finally {
      setState(() => _isLoading = false);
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
          orElse: () => {},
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

  Future<void> _pickAndUploadPreviewModel() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['glb', 'gltf'],
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return;

      setState(() => _isUploadingPreviewModel = true);
      final file = result.files.single;
      String uploadedUrl;

      if (kIsWeb && file.bytes != null) {
        uploadedUrl = await _storageService.uploadCustomDesignModelBytes(
          bytes: file.bytes!,
          designId: widget.designId,
          fileName: file.name,
        );
      } else if (file.path != null) {
        uploadedUrl = await _storageService.uploadCustomDesignModel(
          modelFile: File(file.path!),
          designId: widget.designId,
          fileName: file.name,
        );
      } else {
        throw Exception('Unable to read selected model file.');
      }

      await _adminCustomDesignService.updatePreviewModel(
        designId: widget.designId,
        previewModelUrl: uploadedUrl,
      );

      if (!mounted) return;
      setState(() {
        _previewModelUrl = uploadedUrl;
        _isUploadingPreviewModel = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('3D preview updated successfully'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingPreviewModel = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error uploading model: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _removePreviewModel() async {
    try {
      await _adminCustomDesignService.updateCustomDesign(widget.designId, {
        'preview_model_url': null,
      });
      if (!mounted) return;
      setState(() {
        _previewModelUrl = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('3D preview removed'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error removing model: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _updateStatus() async {
    if (!_statusController.text.trim().isNotEmpty) return;

    setState(() => _isUpdating = true);
    try {
      // If approving, use approveDesignWithPrice instead
      if (_statusController.text.trim() == 'approved' && _estimatedPriceController.text.trim().isNotEmpty) {
        final price = double.tryParse(_estimatedPriceController.text.trim());
        if (price != null) {
          await _adminCustomDesignService.approveDesignWithPrice(
            widget.designId,
            price,
            _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
          );
        } else {
          await _adminCustomDesignService.updateDesignStatus(
            widget.designId,
            _statusController.text.trim(),
            adminNotes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
          );
        }
      } else {
        await _adminCustomDesignService.updateDesignStatus(
          widget.designId,
          _statusController.text.trim(),
          adminNotes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
          estimatedPrice: _estimatedPriceController.text.trim().isEmpty
              ? null
              : double.tryParse(_estimatedPriceController.text.trim()),
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Design status updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
      _loadDesignDetails();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating status: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() => _isUpdating = false);
    }
  }

  Future<void> _respondToNegotiation({bool acceptCustomerPrice = false, bool decline = false}) async {
    setState(() => _isRespondingToNegotiation = true);
    try {
      double? counterPrice;
      if (!acceptCustomerPrice && !decline) {
        final priceText = _counterPriceController.text.trim();
        if (priceText.isNotEmpty) {
          counterPrice = double.tryParse(priceText);
          if (counterPrice == null || counterPrice <= 0) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Please enter a valid counter offer price'),
                backgroundColor: Colors.red,
              ),
            );
            setState(() => _isRespondingToNegotiation = false);
            return;
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please enter a counter offer price or accept customer price'),
              backgroundColor: Colors.red,
            ),
          );
          setState(() => _isRespondingToNegotiation = false);
          return;
        }
      }

      await _adminCustomDesignService.respondToNegotiation(
        widget.designId,
        counterPrice,
        _negotiationNotesController.text.trim().isEmpty ? null : _negotiationNotesController.text.trim(),
        acceptCustomerPrice,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(acceptCustomerPrice
                ? 'Customer price accepted'
                : decline
                    ? 'Negotiation declined'
                    : 'Counter offer sent'),
            backgroundColor: Colors.green,
          ),
        );
      }

      // Clear fields
      _counterPriceController.clear();
      _negotiationNotesController.clear();

      _loadDesignDetails();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error responding to negotiation: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() => _isRespondingToNegotiation = false);
    }
  }

  String _formatDateTime(String? dateTimeString) {
    return DateTimeUtils.formatToPhilippineTime(dateTimeString);
  }

  Color _getStatusColor(String? status) {
    switch (status) {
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

    final specs = _design!['specifications'] as Map<String, dynamic>?;
    final designFiles = _design!['design_files'] as List?;
    final user = _design!['users'] as Map<String, dynamic>?;
    final paymentStatus = _design!['payment_status'] as String?;
    final negotiationHistory = _design!['negotiation_history'] as List?;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Design Details'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _design!['title'] ?? 'Untitled',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: _getStatusColor(_design!['status']).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _design!['status']?.toString().toUpperCase() ?? 'UNKNOWN',
                            style: TextStyle(
                              color: _getStatusColor(_design!['status']),
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (user != null) ...[
                      Text('Customer: ${user['full_name'] ?? 'Unknown'}'),
                      Text('Email: ${user['email'] ?? 'N/A'}'),
                      if (user['phone_number'] != null)
                        Text('Phone: ${user['phone_number']}'),
                    ],
                    Text('Submitted: ${_formatDateTime(_design!['created_at'])}'),
                    if (_design!['estimated_price'] != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Approved Price: ₱${_design!['estimated_price'].toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                    if (_design!['final_price'] != null && _design!['final_price'] != _design!['estimated_price']) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Final Price: ₱${_design!['final_price'].toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: Colors.blue.shade700,
                        ),
                      ),
                    ],
                    if (paymentStatus == 'negotiating') ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.orange.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.handshake, color: Colors.orange.shade700, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Customer Negotiating',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.orange.shade700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_design!['negotiation_price'] != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Customer Offer: ₱${_design!['negotiation_price'].toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.orange.shade700,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Description
            if (_design!['description'] != null) ...[
              const Text(
                'Description',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(_design!['description']),
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Specifications
            if (specs != null) ...[
              const Text(
                'Specifications',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Furniture Type
                      if (specs['furniture_type'] != null) ...[
                        _buildSpecRow('Furniture Type', specs['furniture_type'].toString().substring(0, 1).toUpperCase() + specs['furniture_type'].toString().substring(1)),
                        const Divider(),
                      ],

                      // Dimensions
                      if (specs['width'] != null || specs['height'] != null || specs['depth'] != null) ...[
                        _buildSpecRow(
                          'Dimensions',
                          '${specs['width'] ?? '-'} × ${specs['height'] ?? '-'} × ${specs['depth'] ?? '-'} ${specs['unit'] ?? 'cm'}',
                        ),
                        const Divider(),
                      ],

                      // Material
                      if (_selectedMaterial != null) ...[
                        _buildSpecRow(
                          'Material',
                          '${_selectedMaterial!['name']} (${_selectedMaterial!['type']})',
                        ),
                        const Divider(),
                      ],

                      // Finish
                      if (_selectedFinish != null) ...[
                        _buildSpecRow('Finish', _selectedFinish!['name'] ?? ''),
                        const Divider(),
                      ],

                      // Fabric
                      if (_selectedFabric != null) ...[
                        _buildSpecRow(
                          'Fabric',
                          '${_selectedFabric!['name']}${_selectedFabric!['color'] != null ? ' (${_selectedFabric!['color']})' : ''}',
                        ),
                        const Divider(),
                      ],

                      // Add-ons
                      if (_selectedAddOns.isNotEmpty) ...[
                        _buildSpecRow(
                          'Add-ons',
                          _selectedAddOns.map((a) => a['name']).join(', '),
                        ),
                        const Divider(),
                      ],

                      if (_isPreviewResolving) ...[
                        const SizedBox(height: 8),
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
                        const SizedBox(height: 8),
                        Text(
                          '3D Preview',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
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
                        const Divider(),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          ElevatedButton.icon(
                            onPressed: _isUploadingPreviewModel ? null : _pickAndUploadPreviewModel,
                            icon: _isUploadingPreviewModel
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : const Icon(Icons.model_training),
                            label: Text(_previewModelUrl == null ? 'Upload 3D Preview' : 'Replace 3D Preview'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.brown.shade700,
                              foregroundColor: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 12),
                          if (_previewModelUrl != null)
                            TextButton(
                              onPressed: _isUploadingPreviewModel ? null : _removePreviewModel,
                              style: TextButton.styleFrom(foregroundColor: Colors.red),
                              child: const Text('Remove Preview'),
                            ),
                        ],
                      ),

                      // Additional Notes
                      if (specs['notes'] != null && specs['notes'].toString().isNotEmpty) ...[
                        _buildSpecRow('Notes', specs['notes']),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Design Images
            if (designFiles != null && designFiles.isNotEmpty) ...[
              const Text(
                'Reference Images',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 200,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: designFiles.length,
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          designFiles[index],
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
              const SizedBox(height: 24),
            ],

            // Negotiation History
            if (negotiationHistory != null && negotiationHistory.isNotEmpty) ...[
              const Text(
                'Negotiation History',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: negotiationHistory.map<Widget>((entry) {
                      final by = entry['by'] as String?;
                      final price = entry['price'];
                      final notes = entry['notes'] as String?;
                      final timestamp = entry['timestamp'] as String?;
                      
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  by == 'admin' ? Icons.admin_panel_settings : Icons.person,
                                  size: 16,
                                  color: by == 'admin' ? Colors.blue : Colors.green,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  by == 'admin' ? 'Admin' : 'Customer',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: by == 'admin' ? Colors.blue : Colors.green,
                                  ),
                                ),
                                const Spacer(),
                                if (timestamp != null)
                                  Text(
                                    _formatDateTime(timestamp),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            if (price != null)
                              Text(
                                'Price: ₱${(price as num).toStringAsFixed(2)}',
                                style: const TextStyle(fontWeight: FontWeight.w500),
                              ),
                            if (notes != null && notes.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                notes,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            ],
                            if (negotiationHistory.indexOf(entry) < negotiationHistory.length - 1)
                              const Divider(),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Negotiation Response (if customer is negotiating)
            if (paymentStatus == 'negotiating') ...[
              const Text(
                'Respond to Negotiation',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Card(
                color: Colors.orange.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_design!['negotiation_price'] != null)
                        Text(
                          'Customer Offer: ₱${_design!['negotiation_price'].toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _counterPriceController,
                        decoration: const InputDecoration(
                          labelText: 'Counter Offer Price (₱)',
                          border: OutlineInputBorder(),
                          prefixText: '₱ ',
                          hintText: 'Leave empty to accept customer price',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _negotiationNotesController,
                        decoration: const InputDecoration(
                          labelText: 'Response Notes',
                          border: OutlineInputBorder(),
                        ),
                        maxLines: 3,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _isRespondingToNegotiation ? null : () => _respondToNegotiation(acceptCustomerPrice: true),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.green,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              child: const Text('Accept Customer Price'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _isRespondingToNegotiation ? null : () => _respondToNegotiation(acceptCustomerPrice: false),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              child: _isRespondingToNegotiation
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Text('Counter Offer'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _isRespondingToNegotiation ? null : () => _respondToNegotiation(decline: true),
                        style: TextButton.styleFrom(foregroundColor: Colors.red),
                        child: const Text('Decline Negotiation'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Admin Actions
            const Text(
              'Admin Actions',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Status Dropdown
                    DropdownButtonFormField<String>(
                      value: _statusController.text,
                      decoration: const InputDecoration(
                        labelText: 'Status',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'pending', child: Text('Pending')),
                        DropdownMenuItem(value: 'reviewing', child: Text('Reviewing')),
                        DropdownMenuItem(value: 'approved', child: Text('Approved')),
                        DropdownMenuItem(value: 'rejected', child: Text('Rejected')),
                        DropdownMenuItem(value: 'cancelled', child: Text('Cancelled')),
                        DropdownMenuItem(value: 'in_production', child: Text('In Production')),
                        DropdownMenuItem(value: 'completed', child: Text('Completed')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _statusController.text = value;
                          });
                        }
                      },
                    ),

                    const SizedBox(height: 16),

                    // Estimated Price
                    TextFormField(
                      controller: _estimatedPriceController,
                      decoration: const InputDecoration(
                        labelText: 'Estimated Price (₱)',
                        border: OutlineInputBorder(),
                        prefixText: '₱ ',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),

                    const SizedBox(height: 16),

                    // Admin Notes
                    TextFormField(
                      controller: _notesController,
                      decoration: const InputDecoration(
                        labelText: 'Admin Notes',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 3,
                    ),

                    const SizedBox(height: 16),

                    // Update Button
                    ElevatedButton(
                      onPressed: _isUpdating ? null : _updateStatus,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.brown.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: _isUpdating
                          ? const CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            )
                          : const Text('Update Status'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpecRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.grey,
              ),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }
}

