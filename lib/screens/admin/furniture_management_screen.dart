import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import '../../services/admin_furniture_service.dart';
import '../../services/storage_service.dart';
import '../../utils/model_url_helper.dart';
import '../../services/admin_materials_service.dart';
import '../../services/admin_finishes_service.dart';
import '../../services/admin_fabrics_service.dart';
import '../../services/admin_add_ons_service.dart';

class FurnitureManagementScreen extends StatefulWidget {
  const FurnitureManagementScreen({super.key});

  @override
  State<FurnitureManagementScreen> createState() => _FurnitureManagementScreenState();
}

class _FurnitureManagementScreenState extends State<FurnitureManagementScreen> {
  final _adminFurnitureService = AdminFurnitureService();
  List<Map<String, dynamic>> _furniture = [];
  List<Map<String, dynamic>> _categories = [];
  Map<String, dynamic>? _stats;
  bool _isLoading = true;
  String? _selectedCategoryId;
  bool? _selectedStockStatus;
  final _searchController = TextEditingController();

  // Category names as specified
  static const List<String> _categoryNames = ['Table', 'Chair', 'Bench', 'Bed', 'Drawer'];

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
      // Load categories first
      final categories = await _adminFurnitureService.getCategories();
      
      // Ensure the 5 required categories exist
      await _ensureCategoriesExist(categories);
      
      // Reload categories after ensuring they exist
      final updatedCategories = await _adminFurnitureService.getCategories();
      
      // Load furniture
      final furniture = await _adminFurnitureService.getAllFurniture(
        categoryId: _selectedCategoryId,
        inStock: _selectedStockStatus,
        searchQuery: _searchController.text.isEmpty ? null : _searchController.text,
      );

      // Calculate stats
      final stats = {
        'total': furniture.length,
        'inStock': furniture.where((f) => (f['stock_quantity'] as int? ?? 0) > 0).length,
        'outOfStock': furniture.where((f) => (f['stock_quantity'] as int? ?? 0) == 0).length,
        'active': furniture.where((f) => f['is_active'] == true).length,
        'featured': furniture.where((f) => f['is_featured'] == true).length,
      };

      setState(() {
        _categories = updatedCategories;
        _furniture = furniture;
        _stats = stats;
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

  Future<void> _ensureCategoriesExist(List<Map<String, dynamic>> existingCategories) async {
    final existingNames = existingCategories.map((c) => c['name'] as String).toSet();
    
    for (final categoryName in _categoryNames) {
      if (!existingNames.contains(categoryName)) {
        try {
          await _adminFurnitureService.createCategory({
            'name': categoryName,
            'description': '$categoryName furniture',
          });
        } catch (e) {
          // Category might already exist or RLS policy might be blocking
          // This is okay - we'll just continue and the category will be available
          // if it was created, or it already exists
          final errorMessage = e.toString();
          if (errorMessage.contains('row-level security') || 
              errorMessage.contains('RLS') ||
              errorMessage.contains('42501')) {
            // RLS policy issue - user needs to run the SQL migration
            debugPrint('Warning: Cannot create category "$categoryName" due to RLS policy. '
                'Please run the supabase_admin_categories_furniture_policies.sql migration.');
          } else if (errorMessage.contains('unique') || errorMessage.contains('duplicate')) {
            // Category already exists, which is fine
            debugPrint('Category "$categoryName" already exists');
          } else {
            // Other error
            debugPrint('Error creating category "$categoryName": $e');
          }
        }
      }
    }
  }

  Future<void> _deleteFurniture(String furnitureId, String furnitureName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Furniture'),
        content: Text('Are you sure you want to delete "$furnitureName"? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _adminFurnitureService.deleteFurniture(furnitureId);
        _loadData();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Furniture deleted successfully')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error deleting furniture: $e')),
          );
        }
      }
    }
  }

  void _showFurnitureDialog({Map<String, dynamic>? furniture}) {
    showDialog(
      context: context,
      builder: (context) => _FurnitureDialog(
        furniture: furniture,
        categories: _categories,
        onSaved: () {
          _loadData();
        },
      ),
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
        title: const Text('Furniture Management'),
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
                        'Furniture Management',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      ElevatedButton.icon(
                        onPressed: () => _showFurnitureDialog(),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add Furniture'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.brown.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      // Search
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'Search furniture...',
                            prefixIcon: const Icon(Icons.search),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                          onSubmitted: (_) => _loadData(),
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Category Filter
                      SizedBox(
                        width: 200,
                        child: DropdownButtonFormField<String>(
                          value: _selectedCategoryId,
                          decoration: InputDecoration(
                            labelText: 'Category',
                            hintText: 'All Categories',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                          items: [
                            const DropdownMenuItem<String>(
                              value: null,
                              child: Text('All Categories'),
                            ),
                            ..._categories.map((category) => DropdownMenuItem<String>(
                                  value: category['id'] as String,
                                  child: Text(category['name'] as String),
                                )),
                          ],
                          onChanged: (value) {
                            setState(() => _selectedCategoryId = value);
                            _loadData();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Stock Status Filter
                      SizedBox(
                        width: 150,
                        child: DropdownButtonFormField<bool>(
                          value: _selectedStockStatus,
                          decoration: InputDecoration(
                            labelText: 'Stock',
                            hintText: 'All',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                          items: const [
                            DropdownMenuItem<bool>(value: null, child: Text('All')),
                            DropdownMenuItem<bool>(value: true, child: Text('In Stock')),
                            DropdownMenuItem<bool>(value: false, child: Text('Out of Stock')),
                          ],
                          onChanged: (value) {
                            setState(() => _selectedStockStatus = value);
                            _loadData();
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Stats Cards
            if (_stats != null)
              Container(
                padding: const EdgeInsets.all(24),
                child: Row(
                  children: [
                    _buildStatCard('Total', '${_stats!['total']}', Colors.blue),
                    const SizedBox(width: 16),
                    _buildStatCard('In Stock', '${_stats!['inStock']}', Colors.green),
                    const SizedBox(width: 16),
                    _buildStatCard('Out of Stock', '${_stats!['outOfStock']}', Colors.red),
                    const SizedBox(width: 16),
                    _buildStatCard('Featured', '${_stats!['featured']}', Colors.orange),
                  ],
                ),
              ),

            // Furniture List
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _furniture.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.inventory_2_outlined, size: 64, color: Colors.grey.shade400),
                              const SizedBox(height: 16),
                              Text(
                                'No furniture found',
                                style: TextStyle(color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(24),
                          itemCount: _furniture.length,
                          itemBuilder: (context, index) {
                            final item = _furniture[index];
                            return _buildFurnitureCard(item);
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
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
              value,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFurnitureCard(Map<String, dynamic> furniture) {
    final imageUrls = furniture['image_urls'] as List<dynamic>? ?? [];
    final firstImage = imageUrls.isNotEmpty ? imageUrls[0] as String? : null;
    final category = furniture['categories'] as Map<String, dynamic>?;
    final stockQuantity = furniture['stock_quantity'] as int? ?? 0;
    final isActive = furniture['is_active'] as bool? ?? true;
    final isFeatured = furniture['is_featured'] as bool? ?? false;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () => _showFurnitureDialog(furniture: furniture),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Image
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: firstImage != null
                    ? Image.network(
                        firstImage,
                        width: 100,
                        height: 100,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          width: 100,
                          height: 100,
                          color: Colors.grey.shade200,
                          child: Icon(Icons.image_not_supported, color: Colors.grey.shade400),
                        ),
                      )
                    : Container(
                        width: 100,
                        height: 100,
                        color: Colors.grey.shade200,
                        child: Icon(Icons.chair, size: 40, color: Colors.grey.shade400),
                      ),
              ),
              const SizedBox(width: 16),
              // Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            furniture['name'] ?? 'Unknown',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (isFeatured)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade100,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'FEATURED',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.orange.shade800,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (category != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.brown.shade100,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          category['name'] as String? ?? 'Uncategorized',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.brown.shade800,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      '₱${(furniture['price'] as num?)?.toStringAsFixed(2) ?? '0.00'}',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.brown.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          stockQuantity > 0 ? Icons.check_circle : Icons.cancel,
                          size: 16,
                          color: stockQuantity > 0 ? Colors.green : Colors.red,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Stock: $stockQuantity',
                          style: TextStyle(
                            fontSize: 14,
                            color: stockQuantity > 0 ? Colors.green.shade700 : Colors.red.shade700,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: isActive ? Colors.green.shade50 : Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            isActive ? 'ACTIVE' : 'INACTIVE',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: isActive ? Colors.green.shade700 : Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Actions
              PopupMenuButton(
                itemBuilder: (context) => [
                  PopupMenuItem(
                    child: const Row(
                      children: [
                        Icon(Icons.edit, size: 20),
                        SizedBox(width: 8),
                        Text('Edit'),
                      ],
                    ),
                    onTap: () {
                      Future.delayed(Duration.zero, () {
                        _showFurnitureDialog(furniture: furniture);
                      });
                    },
                  ),
                  PopupMenuItem(
                    child: Row(
                      children: [
                        Icon(Icons.delete, size: 20, color: Colors.red),
                        const SizedBox(width: 8),
                        const Text('Delete', style: TextStyle(color: Colors.red)),
                      ],
                    ),
                    onTap: () {
                      Future.delayed(Duration.zero, () {
                        _deleteFurniture(
                          furniture['id'] as String,
                          furniture['name'] as String? ?? 'Unknown',
                        );
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Furniture Add/Edit Dialog
class _FurnitureDialog extends StatefulWidget {
  final Map<String, dynamic>? furniture;
  final List<Map<String, dynamic>> categories;
  final VoidCallback onSaved;

  const _FurnitureDialog({
    this.furniture,
    required this.categories,
    required this.onSaved,
  });

  @override
  State<_FurnitureDialog> createState() => _FurnitureDialogState();
}

class _FurnitureDialogState extends State<_FurnitureDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _stockController = TextEditingController();
  final _skuController = TextEditingController();
  final _colorController = TextEditingController();
  final _weightController = TextEditingController();
  final _arScaleXController = TextEditingController(text: '1.0');
  final _arScaleYController = TextEditingController(text: '1.0');
  final _arScaleZController = TextEditingController(text: '1.0');
  final _arOffsetXController = TextEditingController(text: '0.0');
  final _arOffsetYController = TextEditingController(text: '0.0');
  final _arOffsetZController = TextEditingController(text: '0.0');

  final _adminFurnitureService = AdminFurnitureService();
  final _storageService = StorageService();
  final _imagePicker = ImagePicker();
  final _materialsService = AdminMaterialsService();
  final _finishesService = AdminFinishesService();
  final _fabricsService = AdminFabricsService();
  final _addOnsService = AdminAddOnsService();

  // Image and 3D model management
  List<String> _imageUrls = [];
  List<File> _selectedImageFiles = [];
  List<Uint8List> _selectedImageBytes = [];
  File? _selected3DModelFile;
  Uint8List? _selected3DModelBytes;
  String? _uploaded3DModelUrl;
  bool _isUploadingImages = false;
  bool _isUploading3DModel = false;

  // Dimensions
  final _widthController = TextEditingController();
  final _heightController = TextEditingController();
  final _depthController = TextEditingController();
  String _selectedUnit = 'cm';
  final List<String> _units = ['cm', 'm', 'mm', 'inch', 'ft'];

  // Product details
  List<Map<String, dynamic>> _materials = [];
  List<Map<String, dynamic>> _finishes = [];
  List<Map<String, dynamic>> _fabrics = [];
  List<Map<String, dynamic>> _addOns = [];
  String? _selectedMaterialId;
  String? _selectedFinishId;
  String? _selectedFabricId;
  List<String> _selectedAddOnIds = [];
  bool _isLoadingOptions = false;

  // Helper to check if category needs fabrics (upholstered furniture)
  bool get _needsFabrics {
    if (_selectedCategoryId == null) return false;
    final category = widget.categories.firstWhere(
      (c) => c['id'] == _selectedCategoryId,
      orElse: () => {},
    );
    final categoryName = (category['name'] as String? ?? '').toLowerCase();
    return ['chair', 'bed', 'bench'].contains(categoryName);
  }

  // Calculate total price including add-ons
  double get _basePrice {
    final priceText = _priceController.text.trim();
    if (priceText.isEmpty) return 0.0;
    return double.tryParse(priceText) ?? 0.0;
  }

  double get _addOnsTotalPrice {
    double total = 0.0;
    for (final addOnId in _selectedAddOnIds) {
      final addOn = _addOns.firstWhere(
        (a) => a['id'] == addOnId,
        orElse: () => {},
      );
      final price = addOn['price'] as num?;
      if (price != null) {
        total += price.toDouble();
      }
    }
    return total;
  }

  double get _totalPrice {
    return _basePrice + _addOnsTotalPrice;
  }

  // Update price display to show total (base + add-ons)
  void _updatePriceDisplay() {
    // This will trigger a rebuild to show the updated total
    setState(() {});
  }

  String? _selectedCategoryId;
  bool _isActive = true;
  bool _isFeatured = false;
  bool _isLoading = false;

  List<Map<String, dynamic>> _dedupeById(List<Map<String, dynamic>> items) {
    final seen = <String>{};
    final result = <Map<String, dynamic>>[];
    for (final item in items) {
      final id = item['id'] as String?;
      if (id == null || seen.contains(id)) continue;
      seen.add(id);
      result.add(item);
    }
    return result;
  }

  void _ensureSelectionsStillValid() {
    final hasMaterial = _selectedMaterialId != null &&
        _materials.any((m) => m['id'] == _selectedMaterialId);
    if (!hasMaterial) {
      _selectedMaterialId = null;
      _selectedFinishId = null;
      _finishes = [];
    }

    final hasFinish = _selectedFinishId != null &&
        _finishes.any((f) => f['id'] == _selectedFinishId);
    if (!hasFinish) {
      _selectedFinishId = null;
    }

    final hasFabric = _selectedFabricId != null &&
        _fabrics.any((f) => f['id'] == _selectedFabricId);
    if (!hasFabric) {
      _selectedFabricId = null;
    }
  }

  @override
  void initState() {
    super.initState();
    _initializeDialog();
  }

  Future<void> _initializeDialog() async {
    await _loadOptions();
    if (widget.furniture != null) {
      _loadFurnitureData();
    }
  }

  Future<void> _loadOptions() async {
    setState(() => _isLoadingOptions = true);
    try {
      final materials = await _materialsService.getAllMaterials(isActive: true);
      final fabrics = await _fabricsService.getAllFabrics(isActive: true);
      
      setState(() {
        _materials = _dedupeById(materials);
        _fabrics = _dedupeById(fabrics);
        _ensureSelectionsStillValid();
        _isLoadingOptions = false;
      });
    } catch (e) {
      setState(() => _isLoadingOptions = false);
      debugPrint('Error loading options: $e');
    }
  }

  Future<void> _loadFinishesForMaterial(String? materialId, {bool resetSelection = true}) async {
    if (materialId == null) {
      setState(() {
        _finishes = [];
        _selectedFinishId = null;
      });
      return;
    }

    try {
      final finishes = await _finishesService.getAllFinishes(materialId: materialId, isActive: true);
      setState(() {
        _finishes = _dedupeById(finishes);
        if (resetSelection || !_finishes.any((finish) => finish['id'] == _selectedFinishId)) {
          _selectedFinishId = null;
        }
      });
    } catch (e) {
      debugPrint('Error loading finishes: $e');
    }
  }

  Future<void> _loadAddOnsForCategory(String? categoryId, {bool resetSelection = true}) async {
    if (categoryId == null) {
      setState(() {
        _addOns = [];
        _selectedAddOnIds = [];
      });
      return;
    }

    try {
      final category = widget.categories.firstWhere(
        (c) => c['id'] == categoryId,
        orElse: () => {},
      );
      final categoryName = (category['name'] as String? ?? '').toLowerCase();
      
      final addOns = await _addOnsService.getAllAddOns(
        furnitureTypes: [categoryName],
        isActive: true,
      );
      setState(() {
        _addOns = _dedupeById(addOns);
        if (resetSelection) {
          _selectedAddOnIds = [];
        } else {
          _selectedAddOnIds = _selectedAddOnIds
              .where((id) => _addOns.any((addOn) => addOn['id'] == id))
              .toList();
        }
      });
    } catch (e) {
      debugPrint('Error loading add-ons: $e');
    }
  }

  void _loadFurnitureData() {
    final furniture = widget.furniture!;
    _nameController.text = furniture['name'] as String? ?? '';
    _descriptionController.text = furniture['description'] as String? ?? '';

    // Store the saved total price (base + add-ons)
    final savedTotalPrice = (furniture['price'] as num?)?.toDouble() ?? 0.0;

    _stockController.text = (furniture['stock_quantity'] as int?)?.toString() ?? '0';
    _skuController.text = furniture['sku'] as String? ?? '';
    _colorController.text = furniture['color'] as String? ?? '';
    _weightController.text = (furniture['weight'] as num?)?.toString() ?? '';

    final category = furniture['categories'] as Map<String, dynamic>?;

    // Load dimensions (width, height, depth)
    // Note: For backward compatibility, "length" is treated as "width"
    final dimensions = furniture['dimensions'] as Map<String, dynamic>?;
    if (dimensions != null) {
      // Support both old "length" and new "width" field
      _widthController.text = (dimensions['width'] as num? ?? dimensions['length'] as num?)?.toString() ?? '';
      _heightController.text = (dimensions['height'] as num?)?.toString() ?? '';
      _depthController.text = (dimensions['depth'] as num?)?.toString() ?? '';
      _selectedUnit = dimensions['unit'] as String? ?? 'cm';
    }

    // Load product details
    final productDetails = furniture['product_details'] as Map<String, dynamic>? ?? {};
    final addOnIds = productDetails['add_on_ids'] as List<dynamic>?;
    final imageUrls = furniture['image_urls'] as List<dynamic>? ?? [];

    if (!mounted) return;
    setState(() {
      _selectedCategoryId = category?['id']?.toString();
      _isActive = furniture['is_active'] as bool? ?? true;
      _isFeatured = furniture['is_featured'] as bool? ?? false;
      _selectedMaterialId = productDetails['material_id']?.toString();
      _selectedFinishId = productDetails['finish_id']?.toString();
      _selectedFabricId = productDetails['fabric_id']?.toString();
      _selectedAddOnIds = addOnIds?.map((id) => id.toString()).toList().cast<String>() ?? [];
      _imageUrls = imageUrls.map((url) => url.toString()).toList().cast<String>();
      _uploaded3DModelUrl = furniture['ar_model_url'] as String?;
    });

    // Load finishes if material is selected
    if (_selectedMaterialId != null) {
      _loadFinishesForMaterial(_selectedMaterialId, resetSelection: false);
    }

    // Load add-ons for the category, then calculate base price
    if (_selectedCategoryId != null) {
      _loadAddOnsForCategory(_selectedCategoryId, resetSelection: false).then((_) {
        double calculatedPrice = savedTotalPrice;
        if (_selectedAddOnIds.isNotEmpty && _addOns.isNotEmpty) {
          double addOnsTotal = 0.0;
          for (final addOnId in _selectedAddOnIds) {
            final addOn = _addOns.firstWhere(
              (a) => a['id'] == addOnId,
              orElse: () => {},
            );
            final price = addOn['price'] as num?;
            if (price != null) {
              addOnsTotal += price.toDouble();
            }
          }
          // Base price = total price - add-ons total
          calculatedPrice = savedTotalPrice - addOnsTotal;
        }
        _priceController.text =
            calculatedPrice > 0 ? calculatedPrice.toStringAsFixed(2) : savedTotalPrice.toStringAsFixed(2);
        if (mounted) setState(() {});
      });
    } else {
      // No category, so saved price is the base price
      _priceController.text = savedTotalPrice.toStringAsFixed(2);
      if (mounted) setState(() {});
    }

    // Load AR scale
    final arScale = furniture['ar_scale'] as Map<String, dynamic>?;
    if (arScale != null) {
      _arScaleXController.text = (arScale['x'] as num?)?.toString() ?? '1.0';
      _arScaleYController.text = (arScale['y'] as num?)?.toString() ?? '1.0';
      _arScaleZController.text = (arScale['z'] as num?)?.toString() ?? '1.0';
    }

    // Load AR offset
    final arOffset = furniture['ar_position_offset'] as Map<String, dynamic>?;
    if (arOffset != null) {
      _arOffsetXController.text = (arOffset['x'] as num?)?.toString() ?? '0.0';
      _arOffsetYController.text = (arOffset['y'] as num?)?.toString() ?? '0.0';
      _arOffsetZController.text = (arOffset['z'] as num?)?.toString() ?? '0.0';
    }
  }

  Map<String, dynamic>? _findItemById(List<Map<String, dynamic>> source, String? id) {
    if (id == null) return null;
    try {
      return source.firstWhere((item) => item['id'] == id);
    } catch (_) {
      return null;
    }
  }

  Widget _buildPreviewImage(String? imageUrl, IconData fallbackIcon) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 64,
        height: 64,
        color: Colors.grey.shade200,
        child: imageUrl != null && imageUrl.isNotEmpty
            ? Image.network(
                imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Icon(fallbackIcon, color: Colors.grey.shade600),
              )
            : Icon(fallbackIcon, color: Colors.grey.shade600),
      ),
    );
  }

  Widget _buildResourcePreview({
    required String title,
    required Map<String, dynamic>? data,
    required IconData icon,
    List<String> meta = const [],
  }) {
    if (data == null) return const SizedBox.shrink();
    final description = data['description']?.toString();
    final imageUrl = data['image_url']?.toString();
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        color: Colors.white,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildPreviewImage(imageUrl, icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                ),
                Text(
                  data['name']?.toString() ?? 'Unknown',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                for (final metaEntry in meta)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      metaEntry,
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ),
                if (description != null && description.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      description,
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _build3DModelPreview(String modelUrl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '3D Model Preview',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        AspectRatio(
          aspectRatio: 1,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade200),
                color: Colors.white,
              ),
              child: ModelViewer(
                src: ModelUrlHelper.getModelUrl(modelUrl),
                autoRotate: true,
                cameraControls: true,
                backgroundColor: Colors.white,
                ar: false,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    _skuController.dispose();
    _colorController.dispose();
    _weightController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _depthController.dispose();
    _arScaleXController.dispose();
    _arScaleYController.dispose();
    _arScaleZController.dispose();
    _arOffsetXController.dispose();
    _arOffsetYController.dispose();
    _arOffsetZController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Upload images if any are selected
      List<String> finalImageUrls = List.from(_imageUrls); // Keep existing URLs
      
      if (_selectedImageFiles.isNotEmpty || _selectedImageBytes.isNotEmpty) {
        setState(() => _isUploadingImages = true);
        try {
          // Upload new images
          if (kIsWeb && _selectedImageBytes.isNotEmpty) {
            for (var bytes in _selectedImageBytes) {
              final fileName = '${DateTime.now().millisecondsSinceEpoch}_${_selectedImageBytes.indexOf(bytes)}.jpg';
              final filePath = 'images/$fileName';
              final url = await _storageService.uploadFurnitureImageBytes(bytes, filePath);
              finalImageUrls.add(url);
            }
          } else if (_selectedImageFiles.isNotEmpty) {
            for (var file in _selectedImageFiles) {
              final url = await _storageService.uploadFurnitureImage(file);
              finalImageUrls.add(url);
            }
          }
        } catch (e) {
          setState(() {
            _isLoading = false;
            _isUploadingImages = false;
          });
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Error uploading images: $e'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }
        setState(() => _isUploadingImages = false);
      }

      // Upload 3D model if selected
      String? final3DModelUrl = _uploaded3DModelUrl;
      if (_selected3DModelFile != null || _selected3DModelBytes != null) {
        setState(() => _isUploading3DModel = true);
        try {
          if (kIsWeb && _selected3DModelBytes != null) {
            final fileName = '${DateTime.now().millisecondsSinceEpoch}_model.glb';
            final3DModelUrl = await _storageService.upload3DModelBytes(
              bytes: _selected3DModelBytes!,
              fileName: fileName,
            );
          } else if (_selected3DModelFile != null) {
            final fileName = '${DateTime.now().millisecondsSinceEpoch}_${_selected3DModelFile!.path.split('/').last}';
            final3DModelUrl = await _storageService.upload3DModel(
              modelFile: _selected3DModelFile!,
              fileName: fileName,
            );
          }
        } catch (e) {
          setState(() {
            _isLoading = false;
            _isUploading3DModel = false;
          });
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Error uploading 3D model: $e'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }
        setState(() => _isUploading3DModel = false);
      }

      // Build dimensions JSON (width, height, depth)
      Map<String, dynamic>? dimensions;
      if (_widthController.text.isNotEmpty ||
          _heightController.text.isNotEmpty ||
          _depthController.text.isNotEmpty) {
        dimensions = {
          if (_widthController.text.isNotEmpty)
            'width': double.tryParse(_widthController.text),
          if (_heightController.text.isNotEmpty)
            'height': double.tryParse(_heightController.text),
          if (_depthController.text.isNotEmpty)
            'depth': double.tryParse(_depthController.text),
          'unit': _selectedUnit,
        };
      }

      // Build product details JSON
      Map<String, dynamic>? productDetails;
      if (_selectedMaterialId != null ||
          _selectedFinishId != null ||
          _selectedFabricId != null ||
          _selectedAddOnIds.isNotEmpty) {
        productDetails = {
          if (_selectedMaterialId != null) 'material_id': _selectedMaterialId,
          if (_selectedFinishId != null) 'finish_id': _selectedFinishId,
          if (_selectedFabricId != null) 'fabric_id': _selectedFabricId,
          if (_selectedAddOnIds.isNotEmpty) 'add_on_ids': _selectedAddOnIds,
        };
      }

      // Build AR scale JSON
      Map<String, dynamic>? arScale;
      if (_arScaleXController.text.isNotEmpty ||
          _arScaleYController.text.isNotEmpty ||
          _arScaleZController.text.isNotEmpty) {
        arScale = {
          'x': double.tryParse(_arScaleXController.text) ?? 1.0,
          'y': double.tryParse(_arScaleYController.text) ?? 1.0,
          'z': double.tryParse(_arScaleZController.text) ?? 1.0,
        };
      }

      // Build AR offset JSON
      Map<String, dynamic>? arOffset;
      if (_arOffsetXController.text.isNotEmpty ||
          _arOffsetYController.text.isNotEmpty ||
          _arOffsetZController.text.isNotEmpty) {
        arOffset = {
          'x': double.tryParse(_arOffsetXController.text) ?? 0.0,
          'y': double.tryParse(_arOffsetYController.text) ?? 0.0,
          'z': double.tryParse(_arOffsetZController.text) ?? 0.0,
        };
      }

      final data = {
        'name': _nameController.text.trim(),
        'description': _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        'category_id': _selectedCategoryId,
        'price': _totalPrice, // Save total price including add-ons
        'stock_quantity': int.parse(_stockController.text),
        'sku': _skuController.text.trim().isEmpty ? null : _skuController.text.trim(),
        'color': _colorController.text.trim().isEmpty ? null : _colorController.text.trim(),
        'product_details': productDetails,
        'weight': _weightController.text.trim().isEmpty
            ? null
            : double.tryParse(_weightController.text),
        'dimensions': dimensions,
        'image_urls': finalImageUrls,
        'ar_model_url': final3DModelUrl,
        'ar_scale': arScale,
        'ar_position_offset': arOffset,
        'is_active': _isActive,
        'is_featured': _isFeatured,
      };

      if (widget.furniture != null) {
        await _adminFurnitureService.updateFurniture(
          widget.furniture!['id'] as String,
          data,
        );
      } else {
        await _adminFurnitureService.createFurniture(data);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.furniture != null
                ? 'Furniture updated successfully!'
                : 'Furniture created successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        widget.onSaved();
        Navigator.of(context).pop();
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
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.furniture != null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 800,
        height: MediaQuery.of(context).size.height * 0.9,
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              // Header
              Row(
                children: [
                  Icon(
                    isEdit ? Icons.edit : Icons.add,
                    color: Colors.brown.shade700,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    isEdit ? 'Edit Furniture' : 'Add Furniture',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 16),

              // Form Content
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Basic Information
                      _buildSectionTitle('Basic Information'),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _nameController,
                              decoration: const InputDecoration(
                                labelText: 'Name *',
                                border: OutlineInputBorder(),
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Please enter furniture name';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _selectedCategoryId,
                              decoration: const InputDecoration(
                                labelText: 'Category *',
                                border: OutlineInputBorder(),
                              ),
                              items: [
                                const DropdownMenuItem<String>(
                                  value: null,
                                  child: Text('Select Category'),
                                ),
                                ...widget.categories.map((category) => DropdownMenuItem<String>(
                                      value: category['id'] as String,
                                      child: Text(category['name'] as String),
                                    )),
                              ],
                              onChanged: (value) {
                                setState(() {
                                  _selectedCategoryId = value;
                                  _selectedAddOnIds = []; // Reset add-ons when category changes
                                });
                                _loadAddOnsForCategory(value);
                              },
                              validator: (value) {
                                if (value == null) {
                                  return 'Please select a category';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _descriptionController,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                          border: OutlineInputBorder(),
                        ),
                        maxLines: 3,
                      ),
                      const SizedBox(height: 16),

                      // Pricing & Stock
                      _buildSectionTitle('Pricing & Stock'),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _priceController,
                              decoration: const InputDecoration(
                                labelText: 'Base Price (₱) *',
                                border: OutlineInputBorder(),
                                prefixText: '₱',
                                helperText: 'Base price without add-ons',
                              ),
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}), // Trigger rebuild to update total
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Please enter price';
                                }
                                if (double.tryParse(value) == null) {
                                  return 'Please enter a valid number';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _stockController,
                              decoration: const InputDecoration(
                                labelText: 'Stock Quantity *',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.number,
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Please enter stock quantity';
                                }
                                if (int.tryParse(value) == null) {
                                  return 'Please enter a valid number';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      // Display price breakdown
                      if (_addOnsTotalPrice > 0) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.blue.shade200),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Base Price:', style: TextStyle(fontSize: 14)),
                                  Text('₱${_basePrice.toStringAsFixed(2)}', style: const TextStyle(fontSize: 14)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('Add-ons (${_selectedAddOnIds.length}):', style: const TextStyle(fontSize: 14)),
                                  Text('₱${_addOnsTotalPrice.toStringAsFixed(2)}', style: const TextStyle(fontSize: 14)),
                                ],
                              ),
                              const Divider(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Total Price:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                  Text(
                                    '₱${_totalPrice.toStringAsFixed(2)}',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.brown.shade700,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ] else if (_basePrice > 0) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Total Price:', style: TextStyle(fontSize: 14)),
                              Text(
                                '₱${_basePrice.toStringAsFixed(2)}',
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _skuController,
                              decoration: const InputDecoration(
                                labelText: 'SKU',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Dimensions
                      _buildSectionTitle('Dimensions'),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _widthController,
                              decoration: const InputDecoration(
                                labelText: 'Width',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.number,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _heightController,
                              decoration: const InputDecoration(
                                labelText: 'Height',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.number,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _depthController,
                              decoration: const InputDecoration(
                                labelText: 'Depth',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.number,
                            ),
                          ),
                          const SizedBox(width: 16),
                          SizedBox(
                            width: 120,
                            child: DropdownButtonFormField<String>(
                              value: _selectedUnit,
                              decoration: const InputDecoration(
                                labelText: 'Unit',
                                border: OutlineInputBorder(),
                              ),
                              items: _units.map((unit) {
                                return DropdownMenuItem<String>(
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
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Product Details
                      _buildSectionTitle('Product Details'),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _colorController,
                              decoration: const InputDecoration(
                                labelText: 'Color',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _weightController,
                              decoration: const InputDecoration(
                                labelText: 'Weight (kg)',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.number,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Material Selection
                      if (_isLoadingOptions)
                        const Center(child: CircularProgressIndicator())
                      else if (_materials.isNotEmpty) ...[
                        DropdownButtonFormField<String>(
                          value: _selectedMaterialId,
                              decoration: const InputDecoration(
                            labelText: 'Material (optional)',
                                border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.construction),
                          ),
                          items: [
                            const DropdownMenuItem<String>(
                              value: null,
                              child: Text('None selected'),
                            ),
                            ..._materials.map((material) {
                              return DropdownMenuItem<String>(
                                value: material['id'] as String,
                                child: Text('${material['name']}${material['type'] != null ? ' (${material['type']})' : ''}'),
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
                        const SizedBox(height: 16),
                        Builder(
                          builder: (_) {
                            final selectedMaterial = _findItemById(_materials, _selectedMaterialId);
                            if (selectedMaterial == null) {
                              return const SizedBox.shrink();
                            }
                            return Column(
                              children: [
                                _buildResourcePreview(
                                  title: 'Selected Material',
                                  data: selectedMaterial,
                                  icon: Icons.construction,
                                  meta: [
                                    if ((selectedMaterial['type'] as String?)?.isNotEmpty ?? false)
                                      'Type: ${selectedMaterial['type']}',
                                  ],
                                ),
                                const SizedBox(height: 16),
                              ],
                            );
                          },
                        ),
                      ],

                      // Finish Selection (only if material is selected)
                      if (_selectedMaterialId != null && _finishes.isNotEmpty) ...[
                        DropdownButtonFormField<String>(
                          value: _selectedFinishId,
                              decoration: const InputDecoration(
                            labelText: 'Finish (optional)',
                                border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.format_paint),
                            ),
                          items: [
                            const DropdownMenuItem<String>(
                              value: null,
                              child: Text('None selected'),
                            ),
                            ..._finishes.map((finish) {
                              final material = finish['materials'] as Map<String, dynamic>?;
                              final materialName = material?['name'] ?? '';
                              return DropdownMenuItem<String>(
                                value: finish['id'] as String,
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
                        const SizedBox(height: 16),
                        Builder(
                          builder: (_) {
                            final selectedFinish = _findItemById(_finishes, _selectedFinishId);
                            if (selectedFinish == null) {
                              return const SizedBox.shrink();
                            }
                            final parentMaterial = selectedFinish['materials'] as Map<String, dynamic>?;
                            return Column(
                              children: [
                                _buildResourcePreview(
                                  title: 'Selected Finish',
                                  data: selectedFinish,
                                  icon: Icons.format_paint,
                                  meta: [
                                    if ((selectedFinish['finish_type'] as String?)?.isNotEmpty ?? false)
                                      'Type: ${selectedFinish['finish_type']}',
                                    if ((parentMaterial?['name'] as String?)?.isNotEmpty ?? false)
                                      'Material: ${parentMaterial!['name']}',
                                  ],
                                ),
                                const SizedBox(height: 16),
                              ],
                            );
                          },
                        ),
                      ],

                      // Fabric Selection (only for upholstered furniture)
                      if (_needsFabrics && _fabrics.isNotEmpty) ...[
                        DropdownButtonFormField<String>(
                          value: _selectedFabricId,
                          decoration: const InputDecoration(
                            labelText: 'Fabric (optional)',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.checkroom),
                          ),
                          items: [
                            const DropdownMenuItem<String>(
                              value: null,
                              child: Text('None selected'),
                            ),
                            ..._fabrics.map((fabric) {
                              return DropdownMenuItem<String>(
                                value: fabric['id'] as String,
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
                      const SizedBox(height: 16),
                        Builder(
                          builder: (_) {
                            final selectedFabric = _findItemById(_fabrics, _selectedFabricId);
                            if (selectedFabric == null) {
                              return const SizedBox.shrink();
                            }
                            return Column(
                              children: [
                                _buildResourcePreview(
                                  title: 'Selected Fabric',
                                  data: selectedFabric,
                                  icon: Icons.checkroom,
                                  meta: [
                                    if ((selectedFabric['color'] as String?)?.isNotEmpty ?? false)
                                      'Color: ${selectedFabric['color']}',
                                    if ((selectedFabric['type'] as String?)?.isNotEmpty ?? false)
                                      'Type: ${selectedFabric['type']}',
                                  ],
                                ),
                                const SizedBox(height: 16),
                              ],
                            );
                          },
                        ),
                      ],

                      // Add-ons Selection (only if category is selected)
                      if (_selectedCategoryId != null && _addOns.isNotEmpty) ...[
                        const Text(
                          'Add-ons (optional)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          constraints: const BoxConstraints(maxHeight: 200),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(8),
                            color: Colors.grey.shade50,
                          ),
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemCount: _addOns.length,
                            itemBuilder: (context, index) {
                              final addOn = _addOns[index];
                              final isSelected = _selectedAddOnIds.contains(addOn['id'] as String);
                              return CheckboxListTile(
                                title: Text(addOn['name'] ?? ''),
                                subtitle: addOn['price'] != null
                                    ? Text('₱${(addOn['price'] as num).toStringAsFixed(2)}')
                                    : null,
                                value: isSelected,
                                onChanged: (value) {
                                  setState(() {
                                    if (value == true) {
                                      if (!_selectedAddOnIds.contains(addOn['id'] as String)) {
                                        _selectedAddOnIds.add(addOn['id'] as String);
                                      }
                                    } else {
                                      _selectedAddOnIds.remove(addOn['id'] as String);
                                    }
                                  });
                                  // Update price controller to show total
                                  _updatePriceDisplay();
                                },
                                dense: true,
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Images
                      _buildSectionTitle('Images'),
                      // Display existing images
                      if (_imageUrls.isNotEmpty) ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _imageUrls.map((url) {
                            return Stack(
                              children: [
                                Container(
                                  width: 100,
                                  height: 100,
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.grey.shade300),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.network(
                                      url,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) => const Icon(Icons.broken_image),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: IconButton(
                                    icon: const Icon(Icons.close, size: 18, color: Colors.white),
                                    style: IconButton.styleFrom(
                                      backgroundColor: Colors.red,
                                      padding: const EdgeInsets.all(4),
                                      minimumSize: const Size(24, 24),
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _imageUrls.remove(url);
                                      });
                                    },
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                      ],
                      // Display selected images (not yet uploaded)
                      if (_selectedImageFiles.isNotEmpty || _selectedImageBytes.isNotEmpty) ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ...List.generate(
                              kIsWeb ? _selectedImageBytes.length : _selectedImageFiles.length,
                              (index) => Stack(
                                children: [
                                  Container(
                                    width: 100,
                                    height: 100,
                                    decoration: BoxDecoration(
                                      border: Border.all(color: Colors.blue.shade300),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: kIsWeb && _selectedImageBytes.isNotEmpty
                                          ? Image.memory(_selectedImageBytes[index], fit: BoxFit.cover)
                                          : _selectedImageFiles.isNotEmpty
                                              ? Image.file(_selectedImageFiles[index], fit: BoxFit.cover)
                                              : const Icon(Icons.image),
                                    ),
                                  ),
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: IconButton(
                                      icon: const Icon(Icons.close, size: 18, color: Colors.white),
                                      style: IconButton.styleFrom(
                                        backgroundColor: Colors.red,
                                        padding: const EdgeInsets.all(4),
                                        minimumSize: const Size(24, 24),
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          if (kIsWeb) {
                                            _selectedImageBytes.removeAt(index);
                                          } else {
                                            _selectedImageFiles.removeAt(index);
                                          }
                                        });
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                      // Image picker buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _isUploadingImages
                                  ? null
                                  : () async {
                                      try {
                                        if (kIsWeb) {
                                          // For web, use file picker
                                          final result = await FilePicker.platform.pickFiles(
                                            type: FileType.image,
                                            allowMultiple: true,
                                          );
                                          if (result != null && result.files.isNotEmpty) {
                                            setState(() {
                                              for (var file in result.files) {
                                                if (file.bytes != null) {
                                                  _selectedImageBytes.add(file.bytes!);
                                                }
                                              }
                                            });
                                          }
                                        } else {
                                          // For mobile, use image picker
                                          final images = await _imagePicker.pickMultiImage();
                                          if (images.isNotEmpty) {
                                            setState(() {
                                              _selectedImageFiles.addAll(images.map((x) => File(x.path)));
                                            });
                                          }
                                        }
                                      } catch (e) {
                                        if (mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('Error picking images: $e')),
                                          );
                                        }
                                      }
                                    },
                              icon: const Icon(Icons.add_photo_alternate),
                              label: const Text('Add Images'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // AR Settings
                      _buildSectionTitle('AR Settings'),
                      // Display current 3D model
                      if (_uploaded3DModelUrl != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.model_training, color: Colors.brown),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _uploaded3DModelUrl!,
                                  style: const TextStyle(fontSize: 12),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () {
                                  setState(() {
                                    _uploaded3DModelUrl = null;
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        _build3DModelPreview(_uploaded3DModelUrl!),
                        const SizedBox(height: 12),
                      ],
                      // Display selected 3D model (not yet uploaded)
                      if (_selected3DModelFile != null || _selected3DModelBytes != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.blue.shade300),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.model_training, color: Colors.blue),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  kIsWeb && _selected3DModelBytes != null
                                      ? '3D Model selected (${(_selected3DModelBytes!.length / 1024 / 1024).toStringAsFixed(2)} MB)'
                                      : _selected3DModelFile?.path.split('/').last ?? '3D Model selected',
                                  style: const TextStyle(fontSize: 12),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () {
                                  setState(() {
                                    _selected3DModelFile = null;
                                    _selected3DModelBytes = null;
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      // 3D model picker button
                      OutlinedButton.icon(
                        onPressed: _isUploading3DModel
                            ? null
                            : () async {
                                try {
                                  final result = await FilePicker.platform.pickFiles(
                                    type: FileType.custom,
                                    allowedExtensions: ['glb', 'gltf'],
                                    allowMultiple: false,
                                  );
                                  if (result != null && result.files.isNotEmpty) {
                                    final file = result.files.single;
                                    setState(() {
                                      if (kIsWeb && file.bytes != null) {
                                        _selected3DModelBytes = file.bytes;
                                        _selected3DModelFile = null;
                                      } else if (file.path != null) {
                                        _selected3DModelFile = File(file.path!);
                                        _selected3DModelBytes = null;
                                      }
                                      _uploaded3DModelUrl = null;
                                    });
                                  }
                                } catch (e) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Error picking 3D model: $e')),
                                    );
                                  }
                                }
                              },
                        icon: const Icon(Icons.model_training),
                        label: const Text('Select 3D Model (GLB/GLTF)'),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _arScaleXController,
                              decoration: const InputDecoration(
                                labelText: 'AR Scale X',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.number,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _arScaleYController,
                              decoration: const InputDecoration(
                                labelText: 'AR Scale Y',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.number,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _arScaleZController,
                              decoration: const InputDecoration(
                                labelText: 'AR Scale Z',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.number,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _arOffsetXController,
                              decoration: const InputDecoration(
                                labelText: 'AR Offset X',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.number,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _arOffsetYController,
                              decoration: const InputDecoration(
                                labelText: 'AR Offset Y',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.number,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _arOffsetZController,
                              decoration: const InputDecoration(
                                labelText: 'AR Offset Z',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.number,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Status
                      _buildSectionTitle('Status'),
                      Row(
                        children: [
                          Checkbox(
                            value: _isActive,
                            onChanged: (value) {
                              setState(() => _isActive = value ?? true);
                            },
                          ),
                          const Text('Active'),
                          const SizedBox(width: 32),
                          Checkbox(
                            value: _isFeatured,
                            onChanged: (value) {
                              setState(() => _isFeatured = value ?? false);
                            },
                          ),
                          const Text('Featured'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Buttons
              const Divider(),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _handleSave,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.brown.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : Text(isEdit ? 'Update' : 'Create'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: Colors.brown.shade700,
        ),
      ),
    );
  }
}
