import 'package:flutter/material.dart';
import '../services/furniture_service.dart';
import '../services/cart_service.dart';
import '../services/stock_request_service.dart';
import '../widgets/reviews_section.dart';
import 'stock_request_screen.dart';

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
  Map<String, dynamic>? _furniture;
  bool _isLoading = true;
  bool _isAddingToCart = false;
  bool _hasPendingStockRequest = false;
  int _selectedImageIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadFurniture();
    _checkPendingStockRequest();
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
      setState(() {
        _furniture = furniture;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading furniture: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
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
                        price != null ? '\$${price.toStringAsFixed(2)}' : 'N/A',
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

                  // Category
                  if (_furniture!['categories'] != null)
                    Row(
                      children: [
                        Icon(Icons.category, size: 16, color: Colors.grey.shade600),
                        const SizedBox(width: 8),
                        Text(
                          (_furniture!['categories'] as Map?)?['name'] ?? 'Uncategorized',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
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
                    if (_furniture!['brand'] != null)
                      _buildSpecItem('Brand', _furniture!['brand']),
                    if (_furniture!['material'] != null)
                      _buildSpecItem('Material', _furniture!['material']),
                    if (_furniture!['color'] != null)
                      _buildSpecItem('Color', _furniture!['color']),
                    if (_furniture!['weight'] != null)
                      _buildSpecItem('Weight', '${_furniture!['weight']} kg'),
                    if (_furniture!['dimensions'] != null)
                      _buildSpecItem('Dimensions', _formatDimensions(_furniture!['dimensions'])),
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
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('AR View feature coming soon!'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.view_in_ar),
                          label: const Text('View in AR'),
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

  String _formatDimensions(dynamic dimensions) {
    if (dimensions is Map) {
      final length = dimensions['length'];
      final width = dimensions['width'];
      final height = dimensions['height'];
      final unit = dimensions['unit'] ?? 'cm';
      if (length != null && width != null && height != null) {
        return '${length} x ${width} x ${height} $unit';
      }
    }
    return 'Not specified';
  }
}

