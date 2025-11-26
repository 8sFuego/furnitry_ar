import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import '../../services/admin_materials_service.dart';
import '../../services/storage_service.dart';

class MaterialsManagementScreen extends StatefulWidget {
  const MaterialsManagementScreen({super.key});

  @override
  State<MaterialsManagementScreen> createState() => _MaterialsManagementScreenState();
}

class _MaterialsManagementScreenState extends State<MaterialsManagementScreen> {
  final _adminMaterialsService = AdminMaterialsService();
  final _storageService = StorageService();
  List<Map<String, dynamic>> _materials = [];
  bool _isLoading = true;
  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  String? _selectedType;
  bool? _selectedActiveFilter;

  final List<String> _materialTypes = [
    'wood',
    'metal',
    'plastic',
    'glass',
    'other',
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final materials = await _adminMaterialsService.getAllMaterials(
        type: _selectedType,
        isActive: _selectedActiveFilter,
        searchQuery: _searchController.text.isEmpty ? null : _searchController.text,
      );
      setState(() {
        _materials = materials;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      _loadData();
    });
  }

  Future<void> _showAddEditDialog({Map<String, dynamic>? material}) async {
    final _formKey = GlobalKey<FormState>();
    final _nameController = TextEditingController(text: material?['name'] ?? '');
    final _descriptionController = TextEditingController(text: material?['description'] ?? '');
    final _imageUrlController = TextEditingController(text: material?['image_url'] ?? '');
    String _dialogSelectedType = material?['type'] ?? 'wood';
    bool _dialogIsActive = material?['is_active'] ?? true;
    File? _selectedImageFile;
    Uint8List? _selectedImageBytes; // For web
    bool _isUploadingImage = false;
    String? _uploadedImageUrl;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(material == null ? 'Add Material' : 'Edit Material'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Name *',
                      hintText: 'e.g., Oak Wood',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter material name';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: _dialogSelectedType,
                    decoration: const InputDecoration(
                      labelText: 'Type *',
                      border: OutlineInputBorder(),
                    ),
                    items: _materialTypes.map((type) {
                      return DropdownMenuItem(
                        value: type,
                        child: Text(type.substring(0, 1).toUpperCase() + type.substring(1)),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() {
                          _dialogSelectedType = value;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _descriptionController,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      hintText: 'Material description',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 16),
                  // Image Picker Section
                  const Text(
                    'Image',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Image Preview
                  if (_uploadedImageUrl != null || _imageUrlController.text.isNotEmpty || _selectedImageFile != null || _selectedImageBytes != null)
                    Container(
                      height: 150,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: _selectedImageBytes != null
                            ? Image.memory(
                                _selectedImageBytes!,
                                fit: BoxFit.cover,
                              )
                            : _selectedImageFile != null
                                ? Image.file(
                                    _selectedImageFile!,
                                    fit: BoxFit.cover,
                                  )
                                : Image.network(
                                    _uploadedImageUrl ?? _imageUrlController.text,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) => Container(
                                      width: 150,
                                      height: 150,
                                      color: Colors.grey.shade200,
                                      child: const Icon(Icons.image_not_supported),
                                    ),
                                  ),
                      ),
                    ),
                  // File Picker Button
                  OutlinedButton.icon(
                      onPressed: _isUploadingImage
                          ? null
                          : () async {
                              try {
                                final result = await FilePicker.platform.pickFiles(
                                  type: FileType.image,
                                  allowMultiple: false,
                                );

                                if (result != null && result.files.isNotEmpty) {
                                  final file = result.files.single;
                                  
                                  if (kIsWeb) {
                                    // For web, use bytes
                                    if (file.bytes != null) {
                                      setDialogState(() {
                                        _selectedImageBytes = file.bytes;
                                        _selectedImageFile = null;
                                        _imageUrlController.clear();
                                        _uploadedImageUrl = null;
                                      });
                                    }
                                  } else {
                                    // For mobile/desktop, use File path
                                    if (file.path != null) {
                                      setDialogState(() {
                                        _selectedImageFile = File(file.path!);
                                        _selectedImageBytes = null;
                                        _imageUrlController.clear();
                                        _uploadedImageUrl = null;
                                      });
                                    } else if (file.bytes != null) {
                                      // Fallback: use bytes if path is not available
                                      setDialogState(() {
                                        _selectedImageBytes = file.bytes;
                                        _selectedImageFile = null;
                                        _imageUrlController.clear();
                                        _uploadedImageUrl = null;
                                      });
                                    }
                                  }
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Error picking image: $e'),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                }
                              }
                            },
                      icon: const Icon(Icons.image),
                      label: const Text('Pick Image File'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  const SizedBox(height: 8),
                  // Remove Image Button
                  if (_selectedImageFile != null || _selectedImageBytes != null || _imageUrlController.text.isNotEmpty || _uploadedImageUrl != null)
                    OutlinedButton.icon(
                      onPressed: () {
                        setDialogState(() {
                          _selectedImageFile = null;
                          _selectedImageBytes = null;
                          _imageUrlController.clear();
                          _uploadedImageUrl = null;
                        });
                      },
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Remove Image'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  const SizedBox(height: 8),
                  // Or Manual URL Input
                  Row(
                    children: [
                      Expanded(
                        child: Divider(color: Colors.grey.shade300),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          'OR',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                        ),
                      ),
                      Expanded(
                        child: Divider(color: Colors.grey.shade300),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _imageUrlController,
                    decoration: InputDecoration(
                      labelText: 'Image URL (optional)',
                      hintText: 'https://example.com/image.jpg',
                      prefixIcon: const Icon(Icons.link),
                      border: const OutlineInputBorder(),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                    keyboardType: TextInputType.url,
                    onChanged: (value) {
                      if (value.isNotEmpty) {
                        setDialogState(() {
                          _selectedImageFile = null;
                          _uploadedImageUrl = null;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  CheckboxListTile(
                    title: const Text('Active'),
                    value: _dialogIsActive,
                    onChanged: (value) {
                      setDialogState(() {
                        _dialogIsActive = value ?? true;
                      });
                    },
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
            ElevatedButton(
              onPressed: _isUploadingImage
                  ? null
                  : () async {
                    if (_formKey.currentState!.validate()) {
                      setDialogState(() {
                        _isUploadingImage = true;
                      });

                      try {
                        String? finalImageUrl;

                        // Upload image if a file is selected
                        if (_selectedImageFile != null || _selectedImageBytes != null) {
                          try {
                            if (kIsWeb && _selectedImageBytes != null) {
                              // For web, upload bytes directly
                              final fileName = '${DateTime.now().millisecondsSinceEpoch}_material.jpg';
                              final filePath = 'images/$fileName';
                              
                              finalImageUrl = await _storageService.uploadMaterialImageBytes(
                                _selectedImageBytes!,
                                filePath,
                              );
                            } else if (_selectedImageFile != null) {
                              // For mobile/desktop, use File
                              finalImageUrl = await _storageService.uploadMaterialImage(_selectedImageFile!);
                            }
                            
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Image uploaded successfully'),
                                  backgroundColor: Colors.green,
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            }
                          } catch (e) {
                            setDialogState(() {
                              _isUploadingImage = false;
                            });
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Error uploading image: $e'),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                            return;
                          }
                        } else if (_imageUrlController.text.trim().isNotEmpty) {
                          // Use manual URL if provided
                          finalImageUrl = _imageUrlController.text.trim();
                        } else if (material != null && material['image_url'] != null) {
                          // Keep existing image if editing and no new image provided
                          finalImageUrl = material['image_url'];
                        }

                        final data = {
                          'name': _nameController.text.trim(),
                          'type': _dialogSelectedType,
                          'description': _descriptionController.text.trim().isEmpty
                              ? null
                              : _descriptionController.text.trim(),
                          'image_url': finalImageUrl,
                          'is_active': _dialogIsActive,
                        };

                        if (material == null) {
                          await _adminMaterialsService.createMaterial(data);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Material added successfully'),
                                backgroundColor: Colors.green,
                              ),
                            );
                          }
                        } else {
                          await _adminMaterialsService.updateMaterial(material['id'], data);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Material updated successfully'),
                                backgroundColor: Colors.green,
                              ),
                            );
                          }
                        }
                        if (context.mounted) {
                          Navigator.of(context).pop();
                        }
                        _loadData();
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Error: $e'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      } finally {
                        if (context.mounted) {
                          setDialogState(() {
                            _isUploadingImage = false;
                          });
                        }
                      }
                    }
                  },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.brown.shade700,
                foregroundColor: Colors.white,
              ),
              child: _isUploadingImage
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Text(material == null ? 'Add' : 'Update'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleDelete(String materialId, String materialName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Material'),
        content: Text('Are you sure you want to delete "$materialName"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _adminMaterialsService.deleteMaterial(materialId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Material deleted successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
        _loadData();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: $e'),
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
        title: const Text('Materials Management'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Container(
        color: const Color(0xFFF8FAFC),
        child: Column(
          children: [
            // Header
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
                children: [
                  Row(
                    children: [
                      const Text(
                        'Materials Management',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      SizedBox(
                        width: 300,
                        child: TextField(
                          controller: _searchController,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: 'Search materials...',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _searchController.text.isEmpty
                                ? null
                                : IconButton(
                                    icon: const Icon(Icons.close),
                                    onPressed: () {
                                      setState(() {
                                        _searchController.clear();
                                      });
                                      _loadData();
                                    },
                                  ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                          ),
                          onChanged: (value) {
                            setState(() {});
                            _onSearchChanged(value);
                          },
                          onSubmitted: (_) => _loadData(),
                        ),
                      ),
                      const SizedBox(width: 16),
                      ElevatedButton.icon(
                        onPressed: () => _showAddEditDialog(),
                        icon: const Icon(Icons.add),
                        label: const Text('Add Material'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.brown.shade700,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Filters
                  Row(
                    children: [
                      SizedBox(
                        width: 200,
                        child: DropdownButtonFormField<String>(
                          value: _selectedType,
                          decoration: InputDecoration(
                            labelText: 'Filter by Type',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                          ),
                          items: [
                            const DropdownMenuItem<String>(
                              value: null,
                              child: Text('All Types'),
                            ),
                            ..._materialTypes.map((type) {
                              return DropdownMenuItem<String>(
                                value: type,
                                child: Text(type.substring(0, 1).toUpperCase() + type.substring(1)),
                              );
                            }),
                          ],
                          onChanged: (value) {
                            setState(() {
                              _selectedType = value;
                            });
                            _loadData();
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      SizedBox(
                        width: 200,
                        child: DropdownButtonFormField<bool?>(
                          value: _selectedActiveFilter,
                          decoration: InputDecoration(
                            labelText: 'Filter by Status',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                          ),
                          items: const [
                            DropdownMenuItem<bool?>(
                              value: null,
                              child: Text('All'),
                            ),
                            DropdownMenuItem<bool?>(
                              value: true,
                              child: Text('Active'),
                            ),
                            DropdownMenuItem<bool?>(
                              value: false,
                              child: Text('Inactive'),
                            ),
                          ],
                          onChanged: (value) {
                            setState(() {
                              _selectedActiveFilter = value;
                            });
                            _loadData();
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _materials.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.construction_outlined, size: 64, color: Colors.grey.shade400),
                              const SizedBox(height: 16),
                              Text('No materials found', style: TextStyle(color: Colors.grey.shade600)),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(24),
                          itemCount: _materials.length,
                          itemBuilder: (context, index) {
                            final material = _materials[index];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: ListTile(
                                leading: material['image_url'] != null
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(
                                          material['image_url'],
                                          width: 60,
                                          height: 60,
                                          fit: BoxFit.cover,
                                          errorBuilder: (context, error, stackTrace) {
                                            return Container(
                                              width: 60,
                                              height: 60,
                                              decoration: BoxDecoration(
                                                color: Colors.grey.shade200,
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Icon(Icons.construction, color: Colors.grey.shade400),
                                            );
                                          },
                                        ),
                                      )
                                    : Container(
                                        width: 60,
                                        height: 60,
                                        decoration: BoxDecoration(
                                          color: Colors.grey.shade200,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Icon(Icons.construction, color: Colors.grey.shade400),
                                      ),
                                title: Row(
                                  children: [
                                    Text(
                                      material['name'] ?? 'Unknown',
                                      style: const TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: _getTypeColor(material['type']).withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        material['type']?.toString().toUpperCase() ?? '',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: _getTypeColor(material['type']),
                                        ),
                                      ),
                                    ),
                                    if (material['is_active'] == false) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.red.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: const Text(
                                          'INACTIVE',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.red,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                subtitle: material['description'] != null
                                    ? Text(
                                        material['description'],
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      )
                                    : null,
                                trailing: PopupMenuButton(
                                  itemBuilder: (context) => [
                                    const PopupMenuItem(
                                      value: 'edit',
                                      child: Row(
                                        children: [
                                          Icon(Icons.edit, size: 20),
                                          SizedBox(width: 8),
                                          Text('Edit'),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: const Row(
                                        children: [
                                          Icon(Icons.delete, size: 20, color: Colors.red),
                                          SizedBox(width: 8),
                                          Text('Delete', style: TextStyle(color: Colors.red)),
                                        ],
                                      ),
                                    ),
                                  ],
                                  onSelected: (value) {
                                    if (value == 'edit') {
                                      _showAddEditDialog(material: material);
                                    } else if (value == 'delete') {
                                      _handleDelete(material['id'], material['name']);
                                    }
                                  },
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getTypeColor(String? type) {
    switch (type) {
      case 'wood':
        return Colors.brown;
      case 'metal':
        return Colors.blueGrey;
      case 'plastic':
        return Colors.grey;
      case 'glass':
        return Colors.blue;
      default:
        return Colors.orange;
    }
  }
}

