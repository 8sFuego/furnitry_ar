import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/furniture_service.dart';
import '../services/cart_service.dart';
import '../services/stock_request_service.dart';
import '../services/customer_finishes_service.dart';
import '../services/customer_fabrics_service.dart';
import '../services/customer_add_ons_service.dart';
import '../widgets/reviews_section.dart';
import 'stock_request_screen.dart';
import 'furniture_3d_viewer_screen.dart';

class FurnitureDetailScreen extends StatefulWidget {
  final String furnitureId;

  const FurnitureDetailScreen({
    super.key,
    required this.furnitureId,
  });

  @override
  State<FurnitureDetailScreen> createState() => _FurnitureDetailScreenState();
}

class _FurnitureDetailScreenState extends State<FurnitureDetailScreen> {
  final _furnitureService = FurnitureService();
  final _cartService = CartService();
  final _stockRequestService = StockRequestService();
  final _finishesService = CustomerFinishesService();
  final _fabricsService = CustomerFabricsService();
  final _addOnsService = CustomerAddOnsService();
  Map<String, dynamic>? _furniture;
  bool _isLoading = true;
  bool _isAddingToCart = false;
  bool _hasPendingStockRequest = false;
  int _selectedImageIndex = 0;
  Map<String, String> _resolvedNames = {}; // Cache for resolved IDs (key: field_name, value: display_name)

  @override
  void initState() {
    super.initState();
    // Ensure status bar is visible
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
      ),
    );
    _loadFurniture();
    _checkPendingStockRequest();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Restore status bar when screen regains focus (e.g., returning from 3D viewer)
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
      ),
    );
  }

  Future<void> _checkPendingStockRequest() async {
    try {
      final hasPending = await _stockRequestService.hasPendingRequest(widget.furnitureId);
      setState(() {
        _hasPendingStockRequest = hasPending;
      });
    } catch (e) {
      // Ignore error
    }
  }

  Future<void> _loadFurniture() async {
    try {
      final furniture = await _furnitureService.getFurnitureById(widget.furnitureId);
      
      // Resolve material, finish, fabric, and add-on IDs if they exist in product_details
      if (furniture != null && furniture['product_details'] != null) {
        await _resolveProductDetailIds(furniture['product_details']);
        // Trigger setState after resolving to update UI with names
        if (mounted) {
          setState(() {});
        }
      }
      
      if (mounted) {
        setState(() {
          _furniture = furniture;
          _isLoading = false;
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

  Future<void> _resolveProductDetailIds(dynamic productDetails) async {
    try {
      final Map<String, dynamic>? details = _parseJsonB(productDetails);
      if (details == null) return;

      // Resolve material_id
      if (details['material_id'] != null) {
        final materialId = details['material_id'].toString();
        if (_isUuid(materialId)) {
          try {
            final material = await _furnitureService.getMaterialById(materialId);
            if (material != null && material['name'] != null) {
              _resolvedNames['material_id'] = material['name'].toString();
            }
          } catch (e) {
            debugPrint('Error resolving material_id: $e');
          }
        }
      }

      // Resolve finish_id
      if (details['finish_id'] != null) {
        final finishId = details['finish_id'].toString();
        if (_isUuid(finishId)) {
          try {
            final finish = await _finishesService.getFinishById(finishId);
            if (finish != null && finish['name'] != null) {
              _resolvedNames['finish_id'] = finish['name'].toString();
            }
          } catch (e) {
            debugPrint('Error resolving finish_id: $e');
          }
        }
      }

      // Resolve fabric_id
      if (details['fabric_id'] != null) {
        final fabricId = details['fabric_id'].toString();
        if (_isUuid(fabricId)) {
          try {
            final fabric = await _fabricsService.getFabricById(fabricId);
            if (fabric != null && fabric['name'] != null) {
              _resolvedNames['fabric_id'] = fabric['name'].toString();
            }
          } catch (e) {
            debugPrint('Error resolving fabric_id: $e');
          }
        }
      }

      // Resolve add_on_ids (array)
      if (details['add_on_ids'] != null && details['add_on_ids'] is List) {
        final addOnIds = (details['add_on_ids'] as List)
            .map((e) => e.toString())
            .where((id) => _isUuid(id))
            .toList();
        if (addOnIds.isNotEmpty) {
          try {
            final addOns = await _addOnsService.getAddOnsByIds(addOnIds);
            if (addOns.isNotEmpty) {
              final addOnNames = addOns
                  .map((a) => a['name']?.toString())
                  .where((name) => name != null && name.isNotEmpty)
                  .toList();
              if (addOnNames.isNotEmpty) {
                _resolvedNames['add_on_ids'] = addOnNames.join(', ');
              }
            }
          } catch (e) {
            debugPrint('Error resolving add_on_ids: $e');
          }
        }
      }
    } catch (e) {
      debugPrint('Error resolving product detail IDs: $e');
    }
  }

  bool _isUuid(dynamic value) {
    if (value is String) {
      return RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', caseSensitive: false)
          .hasMatch(value);
    }
    return false;
  }

  Future<void> _addToCart() async {
    if (_furniture == null || _isAddingToCart) return;

    setState(() {
      _isAddingToCart = true;
    });

    try {
      await _cartService.addToCart(furnitureId: widget.furnitureId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Item added to cart!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding to cart: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() {
        _isAddingToCart = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Furniture Details'),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_furniture == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Furniture Details'),
        ),
        body: const Center(
          child: Text('Furniture not found'),
        ),
      );
    }

    final imageUrls = _furniture!['image_urls'] as List? ?? [];
    final price = _furniture!['price'] as num?;
    final stockQuantity = _furniture!['stock_quantity'] as int? ?? 0;
    final isInStock = stockQuantity > 0;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // App Bar with Image
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: imageUrls.isNotEmpty
                  ? PageView.builder(
                      itemCount: imageUrls.length,
                      onPageChanged: (index) {
                        setState(() {
                          _selectedImageIndex = index;
                        });
                      },
                      itemBuilder: (context, index) {
                        return Image.network(
                          imageUrls[index],
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            color: Colors.grey.shade200,
                            child: Icon(
                              Icons.chair,
                              size: 100,
                              color: Colors.grey.shade400,
                            ),
                          ),
                        );
                      },
                    )
                  : Container(
                      color: Colors.grey.shade200,
                      child: Icon(
                        Icons.chair,
                        size: 100,
                        color: Colors.grey.shade400,
                      ),
                    ),
            ),
          ),

          // Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Image Indicators
                  if (imageUrls.length > 1)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        imageUrls.length,
                        (index) => Container(
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _selectedImageIndex == index
                                ? Colors.brown.shade700
                                : Colors.grey.shade300,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),

                  // Name and Price
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          _furniture!['name'] ?? 'Unknown',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.brown.shade700,
                          ),
                        ),
                      ),
                      Text(
                        price != null ? '₱${price.toStringAsFixed(2)}' : 'N/A',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.brown.shade700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Stock Status
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isInStock ? Colors.green.shade100 : Colors.red.shade100,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      isInStock ? 'In Stock ($stockQuantity available)' : 'Out of Stock',
                      style: TextStyle(
                        color: isInStock ? Colors.green.shade700 : Colors.red.shade700,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Category with image if available
                  if (_furniture!['categories'] != null)
                    _buildCategoryDisplay(_furniture!['categories']),
                  const SizedBox(height: 24),

                  // Description
                  if (_furniture!['description'] != null) ...[
                    Text(
                      'Description',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.brown.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _furniture!['description'],
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.5,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // Specifications
                  _buildSpecSection('Specifications', [
                    if (_furniture!['sku'] != null)
                      _buildSpecItem('SKU', _furniture!['sku']),
                    if (_furniture!['brand'] != null)
                      _buildSpecItem('Brand', _furniture!['brand']),
                    if (_furniture!['material'] != null)
                      _buildSpecItem('Material', _furniture!['material']),
                    if (_furniture!['color'] != null)
                      _buildSpecItem('Color', _furniture!['color']),
                    if (_furniture!['weight'] != null)
                      _buildSpecItem('Weight', '${_furniture!['weight']} kg'),
                    // Dimensions displayed separately with header
                    if (_furniture!['dimensions'] != null) ...[
                      Text(
                        'Dimensions',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.brown.shade700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ..._buildDimensionsSpecs(_furniture!['dimensions']),
                      const SizedBox(height: 8),
                    ],
                    // Material, Finish, Fabric, Add-on in correct order from product_details
                    if (_furniture!['product_details'] != null) ...[
                      ..._buildProductDetailsCoreSpecs(_furniture!['product_details']),
                    ],
                    // Extract all other fields from product_details JSONB (excluding Material, Finish, Fabric, Add-on)
                    if (_furniture!['product_details'] != null) ...[
                      ..._buildProductDetailsSpecs(_furniture!['product_details']),
                    ],
                  ]),

                  const SizedBox(height: 24),

                  // Reviews Section
                  const Divider(),
                  const SizedBox(height: 24),
                  ReviewsSection(
                    furnitureId: widget.furnitureId,
                    furnitureName: _furniture!['name'] ?? 'Unknown',
                  ),

                  const SizedBox(height: 24),

                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            final arModelUrl = _furniture!['ar_model_url'] as String?;
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => Furniture3DViewerScreen(
                                  furnitureId: widget.furnitureId,
                                  furnitureName: _furniture!['name'] ?? 'Unknown',
                                  modelUrl: arModelUrl,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.view_in_ar),
                          label: const Text('Go to 3D Viewer'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: (isInStock && !_isAddingToCart)
                              ? () => _addToCart()
                              : null,
                          icon: _isAddingToCart
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                  ),
                                )
                              : const Icon(Icons.shopping_cart),
                          label: Text(_isAddingToCart ? 'Adding...' : 'Add to Cart'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.brown.shade700,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            disabledBackgroundColor: Colors.grey.shade300,
                          ),
                        ),
                      ),
                    ],
                  ),

                  if (!isInStock) ...[
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _hasPendingStockRequest
                          ? null
                          : () async {
                              final result = await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => StockRequestScreen(
                                    furnitureId: widget.furnitureId,
                                  ),
                                ),
                              );
                              if (result == true) {
                                _checkPendingStockRequest();
                              }
                            },
                      icon: Icon(_hasPendingStockRequest ? Icons.check_circle : Icons.notifications),
                      label: Text(_hasPendingStockRequest ? 'Notification Requested' : 'Notify Me When Available'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        disabledForegroundColor: Colors.green,
                      ),
                    ),
                    if (_hasPendingStockRequest)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'You will be notified when this item is back in stock',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.green.shade700,
                            fontStyle: FontStyle.italic,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpecSection(String title, List<Widget> items) {
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.brown.shade700,
          ),
        ),
        const SizedBox(height: 12),
        ...items,
      ],
    );
  }

  Widget _buildSpecItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(color: Colors.grey.shade900),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildDimensionsSpecs(dynamic dimensions) {
    final List<Widget> specs = [];
    
    try {
      // Handle null or empty
      if (dimensions == null) {
        return specs;
      }
      
      Map<String, dynamic>? dimsMap;
      
      // Handle different types: Map, String (JSON), or null
      if (dimensions is Map<String, dynamic>) {
        dimsMap = dimensions;
      } else if (dimensions is Map) {
        dimsMap = Map<String, dynamic>.from(dimensions);
      } else if (dimensions is String) {
        // Try to parse if it's a JSON string
        try {
          final decoded = jsonDecode(dimensions);
          if (decoded is Map) {
            dimsMap = Map<String, dynamic>.from(decoded);
          } else {
            return specs;
          }
        } catch (e) {
          return specs;
        }
      }
      
      if (dimsMap != null && dimsMap.isNotEmpty) {
        final unit = dimsMap['unit'] ?? 'cm';
        final width = dimsMap['width'];
        final height = dimsMap['height'];
        final depth = dimsMap['depth'] ?? dimsMap['length'];
        
        // Add dimension specs if they exist
        if (width != null) {
          specs.add(_buildSpecItem('Width', '$width $unit'));
        }
        if (height != null) {
          specs.add(_buildSpecItem('Height', '$height $unit'));
        }
        if (depth != null) {
          specs.add(_buildSpecItem('Depth', '$depth $unit'));
        }
      }
    } catch (e) {
      debugPrint('Error building dimensions specs: $e');
    }
    
    return specs;
  }
  
  Widget _buildCategoryDisplay(dynamic categoryData) {
    if (categoryData == null) return const SizedBox.shrink();
    
    Map<String, dynamic>? category;
    if (categoryData is Map<String, dynamic>) {
      category = categoryData;
    } else if (categoryData is Map) {
      category = Map<String, dynamic>.from(categoryData);
    } else {
      return const SizedBox.shrink();
    }
    
    final categoryName = category['name']?.toString() ?? 'Uncategorized';
    final categoryImage = category['image_url']?.toString();
    
    return Row(
      children: [
        if (categoryImage != null && categoryImage.isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Image.network(
              categoryImage,
              width: 24,
              height: 24,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Icon(
                Icons.category,
                size: 16,
                color: Colors.grey.shade600,
              ),
            ),
          )
        else
          Icon(Icons.category, size: 16, color: Colors.grey.shade600),
        const SizedBox(width: 8),
        Text(
          categoryName,
          style: TextStyle(color: Colors.grey.shade600),
        ),
      ],
    );
  }
  
  Map<String, dynamic>? _parseJsonB(dynamic jsonbData) {
    try {
      if (jsonbData == null) return null;
      
      if (jsonbData is Map<String, dynamic>) {
        return jsonbData;
      } else if (jsonbData is Map) {
        return Map<String, dynamic>.from(jsonbData);
      } else if (jsonbData is String) {
        try {
          return Map<String, dynamic>.from(
            Map.from(jsonDecode(jsonbData))
          );
        } catch (e) {
          return null;
        }
      }
    } catch (e) {
      return null;
    }
    return null;
  }
  
  /// Build core specs (Material, Finish, Fabric, Add-on) in correct order
  List<Widget> _buildProductDetailsCoreSpecs(dynamic productDetails) {
    final List<Widget> specs = [];
    final Map<String, dynamic>? details = _parseJsonB(productDetails);
    if (details == null) return specs;

    // Define the order: Material, Finish, Fabric, Add-on
    final orderedFields = [
      {'key': 'material_id', 'label': 'Material', 'textKey': 'material'},
      {'key': 'finish_id', 'label': 'Finish', 'textKey': 'finish'},
      {'key': 'fabric_id', 'label': 'Fabric', 'textKey': 'fabric'},
      {'key': 'add_on_ids', 'label': 'Add-ons', 'textKey': 'add_ons'},
    ];

    // Process in order: Material, Finish, Fabric, Add-on
    for (final field in orderedFields) {
      final idKey = field['key'] as String;
      final label = field['label'] as String;
      final textKey = field['textKey'] as String;

      // First check if there's a text version (e.g., 'material', 'finish', etc.)
      final textValue = details[textKey];
      if (textValue != null && textValue.toString().trim().isNotEmpty) {
        specs.add(_buildSpecItem(label, textValue.toString()));
        continue;
      }

      // Check if there's an ID version that we've resolved
      final idValue = details[idKey];
      if (idValue != null) {
        // Check if we have a resolved name
        if (_resolvedNames.containsKey(idKey)) {
          specs.add(_buildSpecItem(label, _resolvedNames[idKey]!));
          continue;
        }

        // Handle list of IDs (for add_on_ids)
        if (idValue is List && idValue.isNotEmpty) {
          if (_resolvedNames.containsKey(idKey)) {
            specs.add(_buildSpecItem(label, _resolvedNames[idKey]!));
          }
          // Skip if not resolved (UUID list)
        } else if (!_isUuid(idValue.toString())) {
          // If it's not a UUID, display it directly
          specs.add(_buildSpecItem(label, idValue.toString()));
        }
        // If it's an unresolved UUID, skip it (will be shown when resolved)
      }
    }

    return specs;
  }

  List<Widget> _buildProductDetailsSpecs(dynamic productDetails) {
    final List<Widget> specs = [];
    final Map<String, dynamic>? details = _parseJsonB(productDetails);
    
    if (details == null || details.isEmpty) {
      return specs;
    }
    
    // Debug: Print all product_details keys and values
    debugPrint('=== Product Details Debug ===');
    debugPrint('All keys: ${details.keys.toList()}');
    details.forEach((key, value) {
      debugPrint('$key: $value (type: ${value.runtimeType})');
    });
    debugPrint('============================');
    
    // Special fields that might be IDs that need special handling
    final specialIdFields = {
      'material_id': 'Material',
      'finish_id': 'Finish',
      'fabric_id': 'Fabric',
      'add_on_ids': 'Add-ons',
      'add_on_id': 'Add-on',
    };
    
    // Common fields that might be in product_details
    final fieldLabels = {
      'finish': 'Finish',
      'fabric': 'Fabric',
      'material': 'Material',
      'add_ons': 'Add-ons',
      'add_on': 'Add-on',
      'style': 'Style',
      'warranty': 'Warranty',
      'care_instructions': 'Care Instructions',
      'assembly_required': 'Assembly Required',
      'country_of_origin': 'Country of Origin',
      'warranty_period': 'Warranty Period',
    };
    
    // Check if a value is a UUID
    bool _isUuid(dynamic value) {
      if (value is String) {
        return RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', caseSensitive: false)
            .hasMatch(value);
      }
      return false;
    }
    
    // Check if a list contains UUIDs
    bool _isUuidList(dynamic value) {
      if (value is List && value.isNotEmpty) {
        if (value.first is String) {
          return _isUuid(value.first);
        }
      }
      return false;
    }
    
    // Skip ID fields - but allow special ID fields to be processed
    bool _shouldSkipField(String key, dynamic value) {
      final keyLower = key.toLowerCase();
      
      // Don't skip special ID fields - we'll handle them
      if (specialIdFields.containsKey(keyLower)) {
        return false;
      }
      
      // Skip fields ending with _id or containing "ids" (except special ones)
      if (keyLower.endsWith('_id') || keyLower.endsWith('_ids') || 
          (keyLower.contains(' id') && !specialIdFields.containsKey(keyLower)) || 
          keyLower == 'id') {
        return true;
      }
      
      // Skip timestamp fields
      if (keyLower == 'created_at' || keyLower == 'updated_at') {
        return true;
      }
      
      // Skip if value is a list of UUIDs (but allow special ID fields)
      if (_isUuidList(value)) {
        return true;
      }
      
      // Skip if value is a single UUID string (but allow special ID fields)
      if (_isUuid(value)) {
        return true;
      }
      
      return false;
    }
    
    // First, identify text fields (finish, fabric, add_ons) vs ID fields
    final Set<String> textFieldsFound = {};
    
    // First pass: identify text fields (finish, fabric, add_ons) vs ID fields
    details.forEach((key, value) {
      final keyLower = key.toLowerCase();
      if (keyLower == 'finish' || keyLower == 'fabric' || keyLower == 'add_ons' || keyLower == 'add_on') {
        textFieldsFound.add(keyLower);
      }
    });
    
    // Add all fields from product_details
    details.forEach((key, value) {
      final keyLower = key.toLowerCase();
      
      // Skip core specs - they're displayed separately in correct order
      if (keyLower == 'material_id' || keyLower == 'material' ||
          keyLower == 'finish_id' || keyLower == 'finish' ||
          keyLower == 'fabric_id' || keyLower == 'fabric' ||
          keyLower == 'add_on_ids' || keyLower == 'add_on_id' || 
          keyLower == 'add_ons' || keyLower == 'add_on') {
        return; // Skip - handled by _buildProductDetailsCoreSpecs
      }
      
      // Skip ID fields if we have the text version
      if (textFieldsFound.contains('finish') && keyLower == 'finish_id') {
        return; // Skip finish_id if finish exists
      }
      if (textFieldsFound.contains('fabric') && keyLower == 'fabric_id') {
        return; // Skip fabric_id if fabric exists
      }
      if (textFieldsFound.contains('add_ons') && (keyLower == 'add_on_ids' || keyLower == 'add_on_id')) {
        return; // Skip add_on_ids if add_ons exists
      }
      
      // Skip fields that should be filtered
      if (_shouldSkipField(key, value)) {
        return;
      }
      
      if (value != null && value.toString().trim().isNotEmpty) {
        String? label;
        String displayValue;
        
        // Handle special ID fields (material_id, finish_id, fabric_id, add_on_ids)
        if (specialIdFields.containsKey(keyLower)) {
          label = specialIdFields[keyLower];
          
          // Check if we have a resolved name for this ID field
          if (_resolvedNames.containsKey(keyLower)) {
            displayValue = _resolvedNames[keyLower]!;
          }
          // If it's a UUID, skip showing it (we should have resolved it, but if not, skip it)
          else if (_isUuid(value)) {
            // Skip showing UUID if not resolved - it means resolution failed or is pending
            return; // Don't show unresolved UUIDs
          }
          // If it's a list of UUIDs (like add_on_ids)
          else if (_isUuidList(value)) {
            // Check if we resolved the list as a whole (stored as comma-separated string)
            if (_resolvedNames.containsKey(keyLower)) {
              displayValue = _resolvedNames[keyLower]!;
            } else {
              // Skip if not resolved
              return;
            }
          }
          // If it's a list (but not UUIDs), join them
          else if (value is List && value.isNotEmpty) {
            displayValue = value.map((e) => e.toString()).join(', ');
          } else {
            displayValue = value.toString();
          }
        } else {
          // Regular field
          label = fieldLabels[keyLower] ?? 
                 key.split('_').map((word) => 
                   word.isEmpty ? '' : 
                   word[0].toUpperCase() + word.substring(1)
                 ).join(' ');
          
          displayValue = value.toString();
          
          // Format boolean values
          if (value is bool) {
            displayValue = value ? 'Yes' : 'No';
          }
          // Format arrays (but not UUID arrays - those are already filtered)
          else if (value is List && value.isNotEmpty) {
            displayValue = value.map((e) => e.toString()).join(', ');
          }
        }
        
        if (label != null && displayValue.trim().isNotEmpty) {
          specs.add(_buildSpecItem(label, displayValue));
        }
      }
    });
    
    return specs;
  }
}

