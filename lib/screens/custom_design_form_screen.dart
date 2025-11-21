import 'package:flutter/material.dart';
import '../services/custom_design_service.dart';
import '../services/storage_service.dart';
import '../services/customer_materials_service.dart';
import '../services/customer_finishes_service.dart';
import '../services/customer_fabrics_service.dart';
import '../services/customer_add_ons_service.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

class CustomDesignFormScreen extends StatefulWidget {
  final Map<String, dynamic>? existingDesign;

  const CustomDesignFormScreen({
    super.key,
    this.existingDesign,
  });

  @override
  State<CustomDesignFormScreen> createState() => _CustomDesignFormScreenState();
}

class _CustomDesignFormScreenState extends State<CustomDesignFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _customDesignService = CustomDesignService();
  final _storageService = StorageService();
  final _materialsService = CustomerMaterialsService();
  final _finishesService = CustomerFinishesService();
  final _fabricsService = CustomerFabricsService();
  final _addOnsService = CustomerAddOnsService();
  final _imagePicker = ImagePicker();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _widthController = TextEditingController();
  final _heightController = TextEditingController();
  final _depthController = TextEditingController();
  final _notesController = TextEditingController();

  // Furniture type selection
  String? _selectedFurnitureType;
  
  // Dimension unit
  String _selectedUnit = 'cm';
  final List<String> _units = ['cm', 'm', 'mm', 'inch', 'ft'];
  
  // Selected options
  String? _selectedMaterialId;
  String? _selectedFinishId;
  String? _selectedFabricId;
  List<String> _selectedAddOnIds = [];

  // Data lists
  List<Map<String, dynamic>> _materials = [];
  List<Map<String, dynamic>> _finishes = [];
  List<Map<String, dynamic>> _fabrics = [];
  List<Map<String, dynamic>> _addOns = [];

  // Loading states
  bool _isLoadingOptions = false;
  bool _isSubmitting = false;
  
  // Images
  List<File> _selectedImages = [];
  List<String> _uploadedImageUrls = [];

  final List<String> _furnitureTypes = [
    'chair',
    'table',
    'bed',
    'bench',
    'drawer',
  ];

  // Determine if furniture type needs fabrics (upholstered furniture)
  bool get _needsFabrics {
    if (_selectedFurnitureType == null) return false;
    return ['chair', 'bed', 'bench'].contains(_selectedFurnitureType);
  }

  @override
  void initState() {
    super.initState();
    _loadOptions();
    if (widget.existingDesign != null) {
      _loadExistingDesign();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _depthController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    setState(() {
      _isLoadingOptions = true;
    });

    try {
      final materials = await _materialsService.getAllMaterials();
      final fabrics = await _fabricsService.getAllFabrics();
      
      setState(() {
        _materials = materials;
        _fabrics = fabrics;
        _isLoadingOptions = false;
      });
    } catch (e) {
      setState(() {
        _isLoadingOptions = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading options: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadFinishesForMaterial(String? materialId) async {
    if (materialId == null) {
      setState(() {
        _finishes = [];
        _selectedFinishId = null;
      });
      return;
    }

    try {
      final finishes = await _finishesService.getAllFinishes(materialId: materialId);
      setState(() {
        _finishes = finishes;
        _selectedFinishId = null; // Reset finish selection when material changes
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading finishes: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadAddOnsForFurnitureType(String? furnitureType) async {
    if (furnitureType == null) {
      setState(() {
        _addOns = [];
        _selectedAddOnIds = [];
      });
      return;
    }

    try {
      final addOns = await _addOnsService.getAddOnsByFurnitureType(furnitureType);
      setState(() {
        _addOns = addOns;
        _selectedAddOnIds = []; // Reset add-on selection when furniture type changes
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading add-ons: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _loadExistingDesign() {
    final design = widget.existingDesign!;
    _titleController.text = design['title'] as String? ?? '';
    _descriptionController.text = design['description'] as String? ?? '';
    
    final specs = design['specifications'] as Map<String, dynamic>?;
    if (specs != null) {
      // Load dimensions
      final width = specs['width'];
      final height = specs['height'];
      final depth = specs['depth'];
      final unit = specs['unit'] as String?;
      
      if (width != null) _widthController.text = width.toString();
      if (height != null) _heightController.text = height.toString();
      if (depth != null) _depthController.text = depth.toString();
      if (unit != null) {
        setState(() {
          _selectedUnit = unit;
        });
      }
      
      _notesController.text = specs['notes'] as String? ?? '';
      
      // Load furniture type and selections
      final furnitureType = specs['furniture_type'] as String?;
      if (furnitureType != null) {
        setState(() {
          _selectedFurnitureType = furnitureType;
        });
        _loadAddOnsForFurnitureType(furnitureType);
      }
      
      final materialId = specs['material_id'] as String?;
      if (materialId != null) {
        setState(() {
          _selectedMaterialId = materialId;
        });
        _loadFinishesForMaterial(materialId);
      }
      
      final finishId = specs['finish_id'] as String?;
      if (finishId != null) {
        setState(() {
          _selectedFinishId = finishId;
        });
      }
      
      final fabricId = specs['fabric_id'] as String?;
      if (fabricId != null) {
        setState(() {
          _selectedFabricId = fabricId;
        });
      }
      
      final addOnIds = specs['add_on_ids'] as List?;
      if (addOnIds != null) {
        setState(() {
          _selectedAddOnIds = addOnIds.cast<String>();
        });
      }
    }

    final designFiles = design['design_files'] as List?;
    if (designFiles != null) {
      _uploadedImageUrls = designFiles.cast<String>();
    }
  }

  Future<void> _pickImages() async {
    try {
      final images = await _imagePicker.pickMultiImage();
      if (images.isNotEmpty) {
        setState(() {
          _selectedImages = images.map((image) => File(image.path)).toList();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error picking images: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _removeImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
    });
  }

  void _removeUploadedImage(int index) {
    setState(() {
      _uploadedImageUrls.removeAt(index);
    });
  }

  Future<void> _uploadImages() async {
    if (_selectedImages.isEmpty) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      final uploadedUrls = <String>[];

      for (var imageFile in _selectedImages) {
        final url = await _storageService.uploadImage(
          imageFile: imageFile,
          bucketName: 'custom-designs',
          folder: 'designs',
        );
        uploadedUrls.add(url);
      }

      setState(() {
        _uploadedImageUrls.addAll(uploadedUrls);
        _selectedImages.clear();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error uploading images: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() {
        _isSubmitting = false;
      });
    }
  }

  Future<void> _submitDesign() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // Images are now optional, so we don't require them

    setState(() {
      _isSubmitting = true;
    });

    try {
      // Upload new images first
      if (_selectedImages.isNotEmpty) {
        await _uploadImages();
      }

      // Prepare specifications
      final specifications = <String, dynamic>{};
      if (_selectedFurnitureType != null) {
        specifications['furniture_type'] = _selectedFurnitureType;
      }
      
      // Store individual dimensions with unit
      final width = _widthController.text.trim();
      final height = _heightController.text.trim();
      final depth = _depthController.text.trim();
      
      if (width.isNotEmpty) {
        final widthValue = double.tryParse(width);
        if (widthValue != null) {
          specifications['width'] = widthValue;
        }
      }
      if (height.isNotEmpty) {
        final heightValue = double.tryParse(height);
        if (heightValue != null) {
          specifications['height'] = heightValue;
        }
      }
      if (depth.isNotEmpty) {
        final depthValue = double.tryParse(depth);
        if (depthValue != null) {
          specifications['depth'] = depthValue;
        }
      }
      if (width.isNotEmpty || height.isNotEmpty || depth.isNotEmpty) {
        specifications['unit'] = _selectedUnit;
      }
      if (_selectedMaterialId != null) {
        specifications['material_id'] = _selectedMaterialId;
      }
      if (_selectedFinishId != null) {
        specifications['finish_id'] = _selectedFinishId;
      }
      if (_selectedFabricId != null && _needsFabrics) {
        specifications['fabric_id'] = _selectedFabricId;
      }
      if (_selectedAddOnIds.isNotEmpty) {
        specifications['add_on_ids'] = _selectedAddOnIds;
      }
      if (_notesController.text.trim().isNotEmpty) {
        specifications['notes'] = _notesController.text.trim();
      }

      if (widget.existingDesign != null) {
        // Update existing design
        await _customDesignService.updateCustomDesign(
          designId: widget.existingDesign!['id'] as String,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          designFileUrls: _uploadedImageUrls.isEmpty ? null : _uploadedImageUrls,
          specifications: specifications.isEmpty ? null : specifications,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Custom design updated successfully!'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.of(context).pop(true);
        }
      } else {
        // Create new design
        await _customDesignService.submitCustomDesign(
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          designFileUrls: _uploadedImageUrls.isEmpty ? null : _uploadedImageUrls,
          specifications: specifications.isEmpty ? null : specifications,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Custom design submitted successfully! Our team will review it and get back to you.'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 4),
            ),
          );
          Navigator.of(context).pop(true);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error submitting design: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() {
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingDesign != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Custom Design' : 'Submit Custom Design'),
      ),
      body: _isLoadingOptions
          ? const Center(child: CircularProgressIndicator())
          : Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Info Message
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
                        isEditing
                            ? 'Update your design details. Our team will review the changes.'
                            : 'Submit your custom furniture design. Our team will review it and provide an estimated price.',
                        style: TextStyle(
                          color: Colors.blue.shade900,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Title
              const Text(
                'Design Title *',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleController,
                decoration: InputDecoration(
                  hintText: 'e.g., Modern Minimalist Coffee Table',
                  prefixIcon: const Icon(Icons.title),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter a design title';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 24),

              // Description
              const Text(
                'Description',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                decoration: InputDecoration(
                  hintText: 'Describe your custom design in detail...',
                  prefixIcon: const Icon(Icons.description),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                ),
                maxLines: 5,
              ),

              const SizedBox(height: 24),

              // Specifications Section
              const Text(
                'Specifications',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),

              // Furniture Type Selection
              DropdownButtonFormField<String>(
                value: _selectedFurnitureType,
                decoration: InputDecoration(
                  labelText: 'Furniture Type *',
                  hintText: 'Select furniture type',
                  prefixIcon: const Icon(Icons.chair),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                ),
                items: _furnitureTypes.map((type) {
                  return DropdownMenuItem(
                    value: type,
                    child: Text(type.substring(0, 1).toUpperCase() + type.substring(1)),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedFurnitureType = value;
                    // Reset selections when furniture type changes
                    _selectedMaterialId = null;
                    _selectedFinishId = null;
                    _selectedFabricId = null;
                    _selectedAddOnIds = [];
                    _finishes = [];
                  });
                  if (value != null) {
                    _loadAddOnsForFurnitureType(value);
                  }
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select a furniture type';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              // Dimensions Section
              const Text(
                'Dimensions (optional)',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              
              // Unit Selection
              DropdownButtonFormField<String>(
                value: _selectedUnit,
                decoration: InputDecoration(
                  labelText: 'Unit',
                  prefixIcon: const Icon(Icons.straighten),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                ),
                items: _units.map((unit) {
                  return DropdownMenuItem(
                    value: unit,
                    child: Text(unit.toUpperCase()),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _selectedUnit = value;
                    });
                  }
                },
              ),
              
              const SizedBox(height: 12),
              
              // Width, Height, Depth fields
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _widthController,
                      decoration: InputDecoration(
                        labelText: 'Width',
                        hintText: '0.00',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        filled: true,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (value) {
                        if (value != null && value.trim().isNotEmpty) {
                          final num = double.tryParse(value);
                          if (num == null || num < 0) {
                            return 'Invalid';
                          }
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _heightController,
                      decoration: InputDecoration(
                        labelText: 'Height',
                        hintText: '0.00',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        filled: true,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (value) {
                        if (value != null && value.trim().isNotEmpty) {
                          final num = double.tryParse(value);
                          if (num == null || num < 0) {
                            return 'Invalid';
                          }
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _depthController,
                      decoration: InputDecoration(
                        labelText: 'Depth',
                        hintText: '0.00',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        filled: true,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (value) {
                        if (value != null && value.trim().isNotEmpty) {
                          final num = double.tryParse(value);
                          if (num == null || num < 0) {
                            return 'Invalid';
                          }
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Material Selection
              if (_materials.isNotEmpty)
                DropdownButtonFormField<String>(
                  value: _selectedMaterialId,
                  decoration: InputDecoration(
                    labelText: 'Material (optional)',
                    hintText: 'Select material',
                    prefixIcon: const Icon(Icons.construction),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                  ),
                  items: [
                    const DropdownMenuItem<String>(
                      value: null,
                      child: Text('None selected'),
                    ),
                    ..._materials.map((material) {
                      return DropdownMenuItem(
                        value: material['id'],
                        child: Text('${material['name']} (${material['type']})'),
                      );
                    }),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedMaterialId = value;
                      _selectedFinishId = null; // Reset finish when material changes
                    });
                    _loadFinishesForMaterial(value);
                  },
                ),

              // Finish Selection (only if material is selected)
              if (_selectedMaterialId != null && _finishes.isNotEmpty) ...[
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _selectedFinishId,
                  decoration: InputDecoration(
                    labelText: 'Finish (optional)',
                    hintText: 'Select finish',
                    prefixIcon: const Icon(Icons.format_paint),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                  ),
                  items: [
                    const DropdownMenuItem<String>(
                      value: null,
                      child: Text('None selected'),
                    ),
                    ..._finishes.map((finish) {
                      final material = finish['materials'] as Map<String, dynamic>?;
                      final materialName = material?['name'] ?? '';
                      return DropdownMenuItem(
                        value: finish['id'],
                        child: Text('${finish['name']}${materialName.isNotEmpty ? ' ($materialName)' : ''}'),
                      );
                    }),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedFinishId = value;
                    });
                  },
                ),
              ],

              // Fabric Selection (only for upholstered furniture)
              if (_needsFabrics && _fabrics.isNotEmpty) ...[
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _selectedFabricId,
                  decoration: InputDecoration(
                    labelText: 'Fabric (optional)',
                    hintText: 'Select fabric',
                    prefixIcon: const Icon(Icons.checkroom),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                  ),
                  items: [
                    const DropdownMenuItem<String>(
                      value: null,
                      child: Text('None selected'),
                    ),
                    ..._fabrics.map((fabric) {
                      return DropdownMenuItem(
                        value: fabric['id'],
                        child: Text('${fabric['name']}${fabric['color'] != null ? ' (${fabric['color']})' : ''}'),
                      );
                    }),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedFabricId = value;
                    });
                  },
                ),
              ],

              // Add-ons Selection (only if furniture type is selected)
              if (_selectedFurnitureType != null && _addOns.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text(
                  'Add-ons (optional)',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(12),
                    color: Colors.grey.shade50,
                  ),
                  child: Column(
                    children: _addOns.map((addOn) {
                      final isSelected = _selectedAddOnIds.contains(addOn['id']);
                      return CheckboxListTile(
                        title: Text(addOn['name'] ?? ''),
                        subtitle: addOn['price'] != null
                            ? Text('₱${addOn['price'].toStringAsFixed(2)}')
                            : null,
                        value: isSelected,
                        onChanged: (value) {
                          setState(() {
                            if (value == true) {
                              if (!_selectedAddOnIds.contains(addOn['id'])) {
                                _selectedAddOnIds.add(addOn['id']);
                              }
                            } else {
                              _selectedAddOnIds.remove(addOn['id']);
                            }
                          });
                        },
                        dense: true,
                      );
                    }).toList(),
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Additional Notes
              TextFormField(
                controller: _notesController,
                decoration: InputDecoration(
                  labelText: 'Additional Notes (optional)',
                  hintText: 'Any other specifications or requirements...',
                  prefixIcon: const Icon(Icons.note),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                ),
                maxLines: 3,
              ),

              const SizedBox(height: 24),

              // Design Images (optional)
              const Text(
                'Reference Images (optional)',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Upload images to help us understand your design better',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _pickImages,
                icon: const Icon(Icons.add_photo_alternate),
                label: const Text('Add Images'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.brown.shade100,
                  foregroundColor: Colors.brown.shade700,
                ),
              ),

              // Uploaded Images Preview
              if (_uploadedImageUrls.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Uploaded Images:',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 100,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _uploadedImageUrls.length,
                    itemBuilder: (context, index) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                _uploadedImageUrls[index],
                                width: 100,
                                height: 100,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) => Container(
                                  width: 100,
                                  height: 100,
                                  color: Colors.grey.shade200,
                                  child: const Icon(Icons.image_not_supported),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: CircleAvatar(
                                radius: 12,
                                backgroundColor: Colors.red,
                                child: IconButton(
                                  padding: EdgeInsets.zero,
                                  iconSize: 16,
                                  icon: const Icon(Icons.close, color: Colors.white),
                                  onPressed: () => _removeUploadedImage(index),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],

              // Selected Images Preview
              if (_selectedImages.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'New Images to Upload:',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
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
                              child: CircleAvatar(
                                radius: 12,
                                backgroundColor: Colors.red,
                                child: IconButton(
                                  padding: EdgeInsets.zero,
                                  iconSize: 16,
                                  icon: const Icon(Icons.close, color: Colors.white),
                                  onPressed: () => _removeImage(index),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],

              const SizedBox(height: 32),

              // Submit Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitDesign,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.brown.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isSubmitting
                      ? const CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        )
                      : Text(
                          isEditing ? 'Update Design' : 'Submit Design',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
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

