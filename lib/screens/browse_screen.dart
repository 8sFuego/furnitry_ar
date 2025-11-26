import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/furniture_service.dart';
import 'furniture_detail_screen.dart';

class BrowseScreen extends StatefulWidget {
  const BrowseScreen({super.key});

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  final _furnitureService = FurnitureService();
  final _searchController = TextEditingController();
  
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _furniture = [];
  List<Map<String, dynamic>> _featuredFurniture = [];
  
  bool _isLoading = true;
  bool _isLoadingMore = false;
  String? _selectedCategoryId;
  int _currentPage = 0;
  final int _itemsPerPage = 20;
  bool _hasMore = true;
  bool _showFilters = false;
  Timer? _searchDebounce;

  // Advanced filter state
  double? _minPrice;
  double? _maxPrice;
  String? _selectedMaterial;
  String? _selectedFinish;
  String? _selectedFabric;
  String? _selectedColor;
  String? _selectedBrand;
  bool? _inStock;
  
  // Available filter options
  List<String> _materials = [];
  List<String> _finishes = [];
  List<String> _fabrics = [];
  List<String> _colors = [];
  List<String> _brands = [];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {}); // Update UI when search text changes
    });
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    // Clear results immediately when search changes
    setState(() {
      _furniture = [];
      _currentPage = 0;
      _hasMore = true;
    });
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 500), () {
      _searchFurniture();
    });
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      // Reset filters on initial load
      _selectedCategoryId = null;
      _searchController.clear();
      _furniture = [];
      _resetAdvancedFilters();
    });

    try {
      final categories = await _furnitureService.getCategories();
      final featured = await _furnitureService.getFeaturedFurniture(limit: 6);
      final furniture = await _furnitureService.getFurniture(
        categoryId: null, // Explicitly set to null for initial load
        limit: _itemsPerPage,
      );

      // Extract unique filter options from furniture
      final materials = <String>{};
      final finishes = <String>{};
      final fabrics = <String>{};
      final colors = <String>{};
      final brands = <String>{};
      
      for (var item in furniture) {
        if (item['material'] != null && item['material'].toString().trim().isNotEmpty) {
          materials.add(item['material'].toString().trim());
        }
        // Extract finish from product_details or a finish field
        final productDetails = item['product_details'] as Map<String, dynamic>?;
        if (productDetails != null) {
          if (productDetails['finish'] != null && productDetails['finish'].toString().trim().isNotEmpty) {
            finishes.add(productDetails['finish'].toString().trim());
          }
          if (productDetails['fabric'] != null && productDetails['fabric'].toString().trim().isNotEmpty) {
            fabrics.add(productDetails['fabric'].toString().trim());
          }
        }
        if (item['color'] != null && item['color'].toString().trim().isNotEmpty) {
          colors.add(item['color'].toString().trim());
        }
        if (item['brand'] != null && item['brand'].toString().trim().isNotEmpty) {
          brands.add(item['brand'].toString().trim());
        }
      }

      if (mounted) {
        setState(() {
          _categories = categories;
          _featuredFurniture = featured;
          _furniture = furniture;
          _materials = materials.toList()..sort();
          _finishes = finishes.toList()..sort();
          _fabrics = fabrics.toList()..sort();
          _colors = colors.toList()..sort();
          _brands = brands.toList()..sort();
          _isLoading = false;
          _hasMore = furniture.length >= _itemsPerPage;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading furniture: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _resetAdvancedFilters() {
    setState(() {
      _minPrice = null;
      _maxPrice = null;
      _selectedMaterial = null;
      _selectedFinish = null;
      _selectedFabric = null;
      _selectedColor = null;
      _selectedBrand = null;
      _inStock = null;
    });
  }

  bool _hasActiveFilters() {
    return _selectedCategoryId != null ||
        _searchController.text.isNotEmpty ||
        (_minPrice != null && _minPrice! > 0) ||
        (_maxPrice != null && _maxPrice! > 0) ||
        _selectedMaterial != null ||
        _selectedFinish != null ||
        _selectedFabric != null ||
        _selectedColor != null ||
        _selectedBrand != null ||
        _inStock != null;
  }

  int _getActiveFilterCount() {
    int count = 0;
    if (_minPrice != null && _minPrice! > 0) count++;
    if (_maxPrice != null && _maxPrice! > 0) count++;
    if (_selectedMaterial != null) count++;
    if (_selectedFinish != null) count++;
    if (_selectedFabric != null) count++;
    if (_selectedColor != null) count++;
    if (_selectedBrand != null) count++;
    if (_inStock != null) count++;
    return count;
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore) return;

    setState(() {
      _isLoadingMore = true;
    });

    try {
      final offset = (_currentPage + 1) * _itemsPerPage;
      final moreFurniture = await _furnitureService.getFurniture(
        categoryId: _selectedCategoryId,
        searchQuery: _searchController.text.isEmpty ? null : _searchController.text,
        minPrice: _minPrice,
        maxPrice: _maxPrice,
        material: _selectedMaterial,
        finish: _selectedFinish,
        fabric: _selectedFabric,
        color: _selectedColor,
        brand: _selectedBrand,
        inStock: _inStock,
        limit: _itemsPerPage,
        offset: offset,
      );

      setState(() {
        _furniture.addAll(moreFurniture);
        _currentPage++;
        _isLoadingMore = false;
        _hasMore = moreFurniture.length >= _itemsPerPage;
      });
    } catch (e) {
      setState(() {
        _isLoadingMore = false;
      });
    }
  }

  Future<void> _searchFurniture() async {
    // Cancel any pending operations
    _searchDebounce?.cancel();
    
    setState(() {
      _isLoading = true;
      _currentPage = 0;
      _hasMore = true;
      // Clear furniture list before loading new results
      _furniture = [];
    });

    try {
      // Get the current filter values at the time of the call
      final categoryId = _selectedCategoryId;
      final searchQuery = _searchController.text.trim().isEmpty 
          ? null 
          : _searchController.text.trim();
      
      // Ensure categoryId is a string if not null, and trim it
      final String? categoryIdString = categoryId?.toString().trim();
      
      // Only pass categoryId if it's not null and not empty
      final furniture = await _furnitureService.getFurniture(
        categoryId: (categoryIdString != null && categoryIdString.isNotEmpty) 
            ? categoryIdString 
            : null,
        searchQuery: searchQuery,
        minPrice: _minPrice,
        maxPrice: _maxPrice,
        material: _selectedMaterial,
        finish: _selectedFinish,
        fabric: _selectedFabric,
        color: _selectedColor,
        brand: _selectedBrand,
        inStock: _inStock,
        limit: _itemsPerPage,
      );

      // Only update if the filters haven't changed during the async call
      if (mounted) {
        final currentCategoryId = _selectedCategoryId?.toString();
        final currentSearchQuery = _searchController.text.trim().isEmpty 
            ? null 
            : _searchController.text.trim();
        
        // Only update if filters match what we queried with
        if (currentCategoryId == categoryIdString && 
            currentSearchQuery == searchQuery) {
          setState(() {
            _furniture = furniture;
            _isLoading = false;
            _hasMore = furniture.length >= _itemsPerPage;
          });
        } else {
          // Filters changed, don't update but stop loading
          setState(() {
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _furniture = []; // Clear on error
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error searching: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _selectCategory(String? categoryId) {
    // Cancel any pending search
    _searchDebounce?.cancel();
    
    // Clear search when category changes
    if (_searchController.text.isNotEmpty) {
      _searchController.clear();
    }
    
    setState(() {
      _selectedCategoryId = categoryId;
      // Clear furniture list immediately when filter changes
      _furniture = [];
      _currentPage = 0;
      _hasMore = true;
      _isLoading = true; // Show loading state
    });
    
    // Call search immediately without debounce
    _searchFurniture();
  }

  Future<void> _showAdvancedFiltersDialog() async {
    // Local variables to hold filter values during dialog editing
    double? tempMinPrice = _minPrice;
    double? tempMaxPrice = _maxPrice;
    String? tempMaterial = _selectedMaterial;
    String? tempFinish = _selectedFinish;
    String? tempFabric = _selectedFabric;
    String? tempColor = _selectedColor;
    String? tempBrand = _selectedBrand;
    bool? tempInStock = _inStock;

    final minPriceController = TextEditingController(
      text: tempMinPrice != null ? tempMinPrice.toStringAsFixed(2) : '',
    );
    final maxPriceController = TextEditingController(
      text: tempMaxPrice != null ? tempMaxPrice.toStringAsFixed(2) : '',
    );

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Row(
              children: [
                const Text('Advanced Filters'),
                const Spacer(),
                if (_getActiveFilterCount() > 0)
                  TextButton(
                    onPressed: () {
                      tempMinPrice = null;
                      tempMaxPrice = null;
                      tempMaterial = null;
                      tempFinish = null;
                      tempFabric = null;
                      tempColor = null;
                      tempBrand = null;
                      tempInStock = null;
                      minPriceController.clear();
                      maxPriceController.clear();
                      setDialogState(() {});
                    },
                    child: const Text('Reset'),
                  ),
              ],
            ),
            content: SingleChildScrollView(
              child: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Price Range
                    Text(
                      'Price Range',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: minPriceController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                            ],
                            decoration: InputDecoration(
                              labelText: 'Min Price (₱)',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              errorText: tempMinPrice != null && tempMaxPrice != null && tempMinPrice! > tempMaxPrice!
                                  ? 'Must be less than max'
                                  : null,
                            ),
                            onChanged: (value) {
                              if (value.isEmpty) {
                                tempMinPrice = null;
                              } else {
                                final parsed = double.tryParse(value);
                                if (parsed != null && parsed >= 0) {
                                  tempMinPrice = parsed;
                                } else {
                                  tempMinPrice = null;
                                }
                              }
                              setDialogState(() {});
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: maxPriceController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                            ],
                            decoration: InputDecoration(
                              labelText: 'Max Price (₱)',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              errorText: tempMinPrice != null && tempMaxPrice != null && tempMinPrice! > tempMaxPrice!
                                  ? 'Must be greater than min'
                                  : null,
                            ),
                            onChanged: (value) {
                              if (value.isEmpty) {
                                tempMaxPrice = null;
                              } else {
                                final parsed = double.tryParse(value);
                                if (parsed != null && parsed >= 0) {
                                  tempMaxPrice = parsed;
                                } else {
                                  tempMaxPrice = null;
                                }
                              }
                              setDialogState(() {});
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Material
                    if (_materials.isNotEmpty) ...[
                      Text(
                        'Material',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildFilterChip(
                            'All',
                            tempMaterial == null,
                            () {
                              tempMaterial = null;
                              setDialogState(() {});
                            },
                          ),
                          ..._materials.map((material) => _buildFilterChip(
                                material,
                                tempMaterial == material,
                                () {
                                  tempMaterial = tempMaterial == material
                                      ? null
                                      : material;
                                  setDialogState(() {});
                                },
                              )),
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Finish
                    if (_finishes.isNotEmpty) ...[
                      Text(
                        'Finish',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildFilterChip(
                            'All',
                            tempFinish == null,
                            () {
                              tempFinish = null;
                              setDialogState(() {});
                            },
                          ),
                          ..._finishes.map((finish) => _buildFilterChip(
                                finish,
                                tempFinish == finish,
                                () {
                                  tempFinish = tempFinish == finish ? null : finish;
                                  setDialogState(() {});
                                },
                              )),
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Fabric
                    if (_fabrics.isNotEmpty) ...[
                      Text(
                        'Fabric',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildFilterChip(
                            'All',
                            tempFabric == null,
                            () {
                              tempFabric = null;
                              setDialogState(() {});
                            },
                          ),
                          ..._fabrics.map((fabric) => _buildFilterChip(
                                fabric,
                                tempFabric == fabric,
                                () {
                                  tempFabric = tempFabric == fabric ? null : fabric;
                                  setDialogState(() {});
                                },
                              )),
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Color
                    if (_colors.isNotEmpty) ...[
                      Text(
                        'Color',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildFilterChip(
                            'All',
                            tempColor == null,
                            () {
                              tempColor = null;
                              setDialogState(() {});
                            },
                          ),
                          ..._colors.map((color) => _buildFilterChip(
                                color,
                                tempColor == color,
                                () {
                                  tempColor = tempColor == color ? null : color;
                                  setDialogState(() {});
                                },
                              )),
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Brand
                    if (_brands.isNotEmpty) ...[
                      Text(
                        'Brand',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildFilterChip(
                            'All',
                            tempBrand == null,
                            () {
                              tempBrand = null;
                              setDialogState(() {});
                            },
                          ),
                          ..._brands.map((brand) => _buildFilterChip(
                                brand,
                                tempBrand == brand,
                                () {
                                  tempBrand = tempBrand == brand ? null : brand;
                                  setDialogState(() {});
                                },
                              )),
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Stock Availability
                    Text(
                      'Stock Availability',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildFilterChip(
                          'All',
                          tempInStock == null,
                          () {
                            tempInStock = null;
                            setDialogState(() {});
                          },
                        ),
                        _buildFilterChip(
                          'In Stock',
                          tempInStock == true,
                          () {
                            tempInStock = tempInStock == true ? null : true;
                            setDialogState(() {});
                          },
                        ),
                        _buildFilterChip(
                          'Out of Stock',
                          tempInStock == false,
                          () {
                            tempInStock = tempInStock == false ? null : false;
                            setDialogState(() {});
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  // Validate price range
                  if (tempMinPrice != null && tempMaxPrice != null && tempMinPrice! > tempMaxPrice!) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Min price must be less than max price'),
                        backgroundColor: Colors.red,
                      ),
                    );
                    return;
                  }
                  Navigator.of(context).pop({
                    'minPrice': tempMinPrice,
                    'maxPrice': tempMaxPrice,
                    'material': tempMaterial,
                    'finish': tempFinish,
                    'fabric': tempFabric,
                    'color': tempColor,
                    'brand': tempBrand,
                    'inStock': tempInStock,
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.brown.shade700,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Apply'),
              ),
            ],
          );
        },
      ),
    );

    // Dispose controllers after dialog animation completes
    // Delay disposal to ensure dialog is fully closed and widgets are unmounted
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        minPriceController.dispose();
        maxPriceController.dispose();
      }
    });

    if (result != null) {
      setState(() {
        _minPrice = result['minPrice'] as double?;
        _maxPrice = result['maxPrice'] as double?;
        _selectedMaterial = result['material'] as String?;
        _selectedFinish = result['finish'] as String?;
        _selectedFabric = result['fabric'] as String?;
        _selectedColor = result['color'] as String?;
        _selectedBrand = result['brand'] as String?;
        _inStock = result['inStock'] as bool?;
        _furniture = [];
        _currentPage = 0;
        _hasMore = true;
        _isLoading = true;
      });
      _searchFurniture();
    }
  }

  Widget _buildFilterChip(String label, bool isSelected, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? Colors.brown.shade700 : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? Colors.brown.shade700 : Colors.grey.shade300,
              width: 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected ? Colors.white : Colors.grey.shade700,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Browse Furniture'),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.brown.shade700,
      ),
      body: Column(
        children: [
          // Search and Filter Bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.grey.shade300,
                            width: 1,
                          ),
                        ),
                        child: TextField(
                          controller: _searchController,
                          onChanged: _onSearchChanged,
                          decoration: InputDecoration(
                            hintText: 'Search furniture...',
                            hintStyle: TextStyle(
                              color: Colors.grey.shade500,
                              fontSize: 15,
                            ),
                            prefixIcon: Icon(
                              Icons.search,
                              color: Colors.grey.shade600,
                              size: 22,
                            ),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: Icon(
                                      Icons.clear,
                                      color: Colors.grey.shade600,
                                      size: 20,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _searchController.clear();
                                        _furniture = [];
                                      });
                                      _searchFurniture();
                                    },
                                  )
                                : null,
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ),
                          style: const TextStyle(
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _showAdvancedFiltersDialog(),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: _getActiveFilterCount() > 0
                                    ? Colors.brown.shade700
                                    : Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _getActiveFilterCount() > 0
                                      ? Colors.brown.shade700
                                      : Colors.grey.shade300,
                                  width: 1,
                                ),
                              ),
                              child: Icon(
                                Icons.tune,
                                color: _getActiveFilterCount() > 0
                                    ? Colors.white
                                    : Colors.grey.shade700,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                        if (_getActiveFilterCount() > 0)
                          Positioned(
                            right: -4,
                            top: -4,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 18,
                                minHeight: 18,
                              ),
                              child: Text(
                                _getActiveFilterCount().toString(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  height: 1.0,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                // Category Filters
                if (_showFilters && _categories.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 40,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _categories.length + 1,
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          // "All" option
                          final isAllSelected = _selectedCategoryId == null;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () {
                                  _selectCategory(null);
                                },
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isAllSelected
                                        ? Colors.brown.shade700
                                        : Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: isAllSelected
                                          ? Colors.brown.shade700
                                          : Colors.grey.shade300,
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    'All',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight:
                                          isAllSelected ? FontWeight.w600 : FontWeight.w500,
                                      color: isAllSelected
                                          ? Colors.white
                                          : Colors.grey.shade700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }
                        final category = _categories[index - 1];
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _buildCategoryChip(category),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Content
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _loadData,
                    color: Colors.brown.shade700,
                    child: CustomScrollView(
                      slivers: [
                        // Featured Section (only show when no filters are active)
                        if (_featuredFurniture.isNotEmpty && !_hasActiveFilters())
                          SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: Colors.amber.shade50,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Icon(
                                          Icons.star,
                                          color: Colors.amber.shade700,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        'Featured',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.grey.shade800,
                                          letterSpacing: 0.2,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  height: 260,
                                  child: ListView.builder(
                                    scrollDirection: Axis.horizontal,
                                    padding: const EdgeInsets.symmetric(horizontal: 16),
                                    itemCount: _featuredFurniture.length,
                                    itemBuilder: (context, index) {
                                      final item = _featuredFurniture[index];
                                      return _buildFurnitureCard(item, isHorizontal: true);
                                    },
                                  ),
                                ),
                                const SizedBox(height: 24),
                              ],
                            ),
                          ),

                        // Results Header
                        if (_furniture.isNotEmpty ||
                            _selectedCategoryId != null ||
                            _searchController.text.isNotEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                              child: Row(
                                children: [
                                  Text(
                                    _searchController.text.isNotEmpty
                                        ? 'Search Results'
                                        : _selectedCategoryId != null
                                            ? 'Category Results'
                                            : 'All Furniture',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey.shade800,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '(${_furniture.length})',
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: Colors.grey.shade600,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                        // Furniture Grid
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          sliver: _furniture.isEmpty
                              ? SliverFillRemaining(
                                  child: Center(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.search_off,
                                          size: 64,
                                          color: Colors.grey.shade400,
                                        ),
                                        const SizedBox(height: 16),
                                        Text(
                                          'No furniture found',
                                          style: TextStyle(
                                            fontSize: 18,
                                            color: Colors.grey.shade600,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          'Try adjusting your search or filters',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: Colors.grey.shade500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : SliverGrid(
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    childAspectRatio: 0.72,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 12,
                                  ),
                                  delegate: SliverChildBuilderDelegate(
                                    (context, index) {
                                      if (index == _furniture.length) {
                                        if (_hasMore) {
                                          _loadMore();
                                          return const Center(
                                            child: Padding(
                                              padding: EdgeInsets.all(16.0),
                                              child: CircularProgressIndicator(),
                                            ),
                                          );
                                        }
                                        return const SizedBox.shrink();
                                      }
                                      return _buildFurnitureCard(_furniture[index]);
                                    },
                                    childCount:
                                        _furniture.length + (_hasMore ? 1 : 0),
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

  Widget _buildCategoryChip(Map<String, dynamic> category) {
    // Ensure category ID is converted to string
    final categoryId = category['id']?.toString();
    final isSelected = _selectedCategoryId == categoryId;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          // If clicking the selected category, deselect it (show all)
          // Otherwise, select the new category
          _selectCategory(isSelected ? null : categoryId);
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? Colors.brown.shade700
                : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? Colors.brown.shade700
                  : Colors.grey.shade300,
              width: 1,
            ),
          ),
          child: Text(
            category['name'] ?? 'All',
            style: TextStyle(
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected
                  ? Colors.white
                  : Colors.grey.shade700,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFurnitureCard(Map<String, dynamic> furniture, {bool isHorizontal = false}) {
    final imageUrls = furniture['image_urls'] as List?;
    final firstImage = imageUrls != null && imageUrls.isNotEmpty
        ? imageUrls[0]
        : null;
    final price = furniture['price'] as num?;
    final isFeatured = furniture['is_featured'] == true;

    if (isHorizontal) {
      // Horizontal layout for featured section
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    FurnitureDetailScreen(furnitureId: furniture['id']),
              ),
            );
          },
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 200,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.grey.shade200,
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                    spreadRadius: 0,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: AspectRatio(
                      aspectRatio: 1.0,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(12)),
                            child: firstImage != null
                                ? Image.network(
                                    firstImage,
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (context, error, stackTrace) =>
                                            Container(
                                      color: Colors.grey.shade100,
                                      child: Icon(
                                        Icons.chair,
                                        size: 50,
                                        color: Colors.grey.shade400,
                                      ),
                                    ),
                                  )
                                : Container(
                                    color: Colors.grey.shade100,
                                    child: Icon(
                                      Icons.chair,
                                      size: 50,
                                      color: Colors.grey.shade400,
                                    ),
                                  ),
                          ),
                          if (isFeatured)
                            Positioned(
                              top: 8,
                              right: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade700,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.2),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.star,
                                        size: 14, color: Colors.white),
                                    SizedBox(width: 4),
                                    Text(
                                      'Featured',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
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
                  Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          furniture['name'] ?? 'Unknown',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: Colors.grey.shade900,
                            height: 1.3,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          price != null
                              ? '₱${price.toStringAsFixed(2)}'
                              : 'Price not available',
                          style: TextStyle(
                            color: Colors.brown.shade700,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Vertical layout for grid
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  FurnitureDetailScreen(furnitureId: furniture['id']),
            ),
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.grey.shade200,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
                spreadRadius: 0,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: AspectRatio(
                  aspectRatio: 1.0,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius:
                            const BorderRadius.vertical(top: Radius.circular(12)),
                        child: firstImage != null
                            ? Image.network(
                                firstImage,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    Container(
                                  color: Colors.grey.shade100,
                                  child: Icon(
                                    Icons.chair,
                                    size: 50,
                                    color: Colors.grey.shade400,
                                  ),
                                ),
                              )
                            : Container(
                                color: Colors.grey.shade100,
                                child: Icon(
                                  Icons.chair,
                                  size: 50,
                                  color: Colors.grey.shade400,
                                ),
                              ),
                      ),
                      if (isFeatured)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade700,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.2),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.star, size: 14, color: Colors.white),
                                SizedBox(width: 4),
                                Text(
                                  'Featured',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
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
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      furniture['name'] ?? 'Unknown',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: Colors.grey.shade900,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      price != null
                          ? '₱${price.toStringAsFixed(2)}'
                          : 'Price not available',
                      style: TextStyle(
                        color: Colors.brown.shade700,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

