import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import '../../services/admin_add_ons_service.dart';
import '../../services/storage_service.dart';

class AddOnsManagementScreen extends StatefulWidget {
  const AddOnsManagementScreen({super.key});

  @override
  State<AddOnsManagementScreen> createState() => _AddOnsManagementScreenState();
}

class _AddOnsManagementScreenState extends State<AddOnsManagementScreen> {
  final _adminAddOnsService = AdminAddOnsService();
  final _storageService = StorageService();
  List<Map<String, dynamic>> _addOns = [];
  bool _isLoading = true;
  final _searchController = TextEditingController();
  String? _selectedFurnitureType;
  bool? _selectedActiveFilter;

  final List<String> _furnitureTypes = [
    'chair',
    'table',
    'bed',
    'bench',
    'drawer',
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final addOns = await _adminAddOnsService.getAllAddOns(
        furnitureTypes: _selectedFurnitureType != null ? [_selectedFurnitureType!] : null,
        isActive: _selectedActiveFilter,
        searchQuery: _searchController.text.isEmpty ? null : _searchController.text,
      );
      setState(() {
        _addOns = addOns;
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

  Future<void> _showAddEditDialog({Map<String, dynamic>? addOn}) async {
    final _formKey = GlobalKey<FormState>();
    final _nameController = TextEditingController(text: addOn?['name'] ?? '');
    final _descriptionController = TextEditingController(text: addOn?['description'] ?? '');
    final _imageUrlController = TextEditingController(text: addOn?['image_url'] ?? '');
    final _priceController = TextEditingController(
      text: addOn?['price'] != null ? addOn!['price'].toString() : '',
    );
    
    // Initialize selected furniture types from add-on data
    List<String> _selectedFurnitureTypes = [];
    if (addOn?['furniture_types'] != null) {
      if (addOn!['furniture_types'] is List) {
        _selectedFurnitureTypes = List<String>.from(addOn['furniture_types'].map((e) => e.toString()));
      }
    }
    
    bool _dialogIsActive = addOn?['is_active'] ?? true;
    File? _selectedImageFile;
    Uint8List? _selectedImageBytes; // For web
    bool _isUploadingImage = false;
    String? _uploadedImageUrl;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(addOn == null ? 'Add Add-on' : 'Edit Add-on'),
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
                        labelText: 'Add-on Name *',
                        hintText: 'e.g., Cushion Set, Drawer Organizer',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter add-on name';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    // Multi-select for Furniture Types
                    const Text(
                      'Furniture Types *',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Column(
                        children: _furnitureTypes.map((type) {
                          final isSelected = _selectedFurnitureTypes.contains(type);
                          return CheckboxListTile(
                            title: Text(_formatFurnitureType(type)),
                            value: isSelected,
                            onChanged: (value) {
                              setDialogState(() {
                                if (value == true) {
                                  if (!_selectedFurnitureTypes.contains(type)) {
                                    _selectedFurnitureTypes.add(type);
                                  }
                                } else {
                                  _selectedFurnitureTypes.remove(type);
                                }
                              });
                            },
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                          );
                        }).toList(),
                      ),
                    ),
                    if (_selectedFurnitureTypes.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, left: 8),
                        child: Text(
                          'Please select at least one furniture type',
                          style: TextStyle(color: Colors.red.shade700, fontSize: 12),
                        ),
                      ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _priceController,
                      decoration: const InputDecoration(
                        labelText: 'Price (optional)',
                        hintText: '0.00',
                        prefixText: '₱ ',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (value) {
                        if (value != null && value.trim().isNotEmpty) {
                          final price = double.tryParse(value);
                          if (price == null || price < 0) {
                            return 'Please enter a valid price';
                          }
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _descriptionController,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        hintText: 'Add-on description',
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
                            _selectedImageBytes = null;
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
                      // Validate furniture types selection
                      if (_selectedFurnitureTypes.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please select at least one furniture type'),
                            backgroundColor: Colors.red,
                          ),
                        );
                        return;
                      }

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
                                final fileName = '${DateTime.now().millisecondsSinceEpoch}_addon.jpg';
                                final filePath = 'images/$fileName';
                                
                                finalImageUrl = await _storageService.uploadAddOnImageBytes(
                                  _selectedImageBytes!,
                                  filePath,
                                );
                              } else if (_selectedImageFile != null) {
                                // For mobile/desktop, use File
                                finalImageUrl = await _storageService.uploadAddOnImage(_selectedImageFile!);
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
                          } else if (addOn != null && addOn['image_url'] != null) {
                            // Keep existing image if editing and no new image provided
                            finalImageUrl = addOn['image_url'];
                          }

                          final data = {
                            'name': _nameController.text.trim(),
                            'furniture_types': _selectedFurnitureTypes,
                            'description': _descriptionController.text.trim().isEmpty
                                ? null
                                : _descriptionController.text.trim(),
                            'price': _priceController.text.trim().isEmpty
                                ? null
                                : double.parse(_priceController.text.trim()),
                            'image_url': finalImageUrl,
                            'is_active': _dialogIsActive,
                          };

                          if (addOn == null) {
                            await _adminAddOnsService.createAddOn(data);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Add-on added successfully'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                          } else {
                            await _adminAddOnsService.updateAddOn(addOn['id'], data);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Add-on updated successfully'),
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
                  : Text(addOn == null ? 'Add' : 'Update'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleDelete(String addOnId, String addOnName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Add-on'),
        content: Text('Are you sure you want to delete "$addOnName"?'),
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
        await _adminAddOnsService.deleteAddOn(addOnId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Add-on deleted successfully'),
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

  String _formatFurnitureType(String type) {
    return type.substring(0, 1).toUpperCase() + type.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Add-ons Management'),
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
                        'Add-ons Management',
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
                          decoration: InputDecoration(
                            hintText: 'Search add-ons...',
                            prefixIcon: const Icon(Icons.search),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                          ),
                          onSubmitted: (_) => _loadData(),
                        ),
                      ),
                      const SizedBox(width: 16),
                      ElevatedButton.icon(
                        onPressed: () => _showAddEditDialog(),
                        icon: const Icon(Icons.add),
                        label: const Text('Add Add-on'),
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
                          value: _selectedFurnitureType,
                          decoration: InputDecoration(
                            labelText: 'Filter by Furniture Type',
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
                            ..._furnitureTypes.map((type) {
                              return DropdownMenuItem<String>(
                                value: type,
                                child: Text(_formatFurnitureType(type)),
                              );
                            }),
                          ],
                          onChanged: (value) {
                            setState(() {
                              _selectedFurnitureType = value;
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
                  : _addOns.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_circle_outline, size: 64, color: Colors.grey.shade400),
                              const SizedBox(height: 16),
                              Text('No add-ons found', style: TextStyle(color: Colors.grey.shade600)),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(24),
                          itemCount: _addOns.length,
                          itemBuilder: (context, index) {
                            final addOn = _addOns[index];
                            final furnitureTypes = addOn['furniture_types'] is List
                                ? List<String>.from(addOn['furniture_types'].map((e) => e.toString()))
                                : <String>[];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: ListTile(
                                leading: addOn['image_url'] != null
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(
                                          addOn['image_url'],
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
                                              child: Icon(Icons.add_circle, color: Colors.grey.shade400),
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
                                        child: Icon(Icons.add_circle, color: Colors.grey.shade400),
                                      ),
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        addOn['name'] ?? 'Unknown',
                                        style: const TextStyle(fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                    if (addOn['price'] != null) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.green.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          '₱${addOn['price'].toStringAsFixed(2)}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.green.shade700,
                                          ),
                                        ),
                                      ),
                                    ],
                                    if (addOn['is_active'] == false) ...[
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
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (furnitureTypes.isNotEmpty)
                                      Wrap(
                                        spacing: 4,
                                        runSpacing: 4,
                                        children: furnitureTypes.map((type) {
                                          return Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.blue.withOpacity(0.1),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              _formatFurnitureType(type),
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.blue.shade700,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    if (addOn['description'] != null && (addOn['description'] as String).isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        addOn['description'],
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                      ),
                                    ],
                                  ],
                                ),
                                isThreeLine: true,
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
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Row(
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
                                      _showAddEditDialog(addOn: addOn);
                                    } else if (value == 'delete') {
                                      _handleDelete(addOn['id'], addOn['name']);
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
}

