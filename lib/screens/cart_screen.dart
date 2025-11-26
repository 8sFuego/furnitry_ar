import 'package:flutter/material.dart';
import '../services/cart_service.dart';
import 'furniture_detail_screen.dart';
import 'checkout_screen.dart';
import 'browse_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _cartService = CartService();
  Map<String, dynamic>? _cart;
  bool _isLoading = true;
  bool _isUpdating = false;
  Set<String> _selectedItemIds = {};

  @override
  void initState() {
    super.initState();
    _loadCart();
  }

  Future<void> _loadCart() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
    });

    try {
      final cart = await _cartService.getCart();
      if (!mounted) return;
      setState(() {
        _cart = cart;
        // Initialize all items as selected by default
        final items = cart['cart_items'] as List? ?? [];
        _selectedItemIds = items.map((item) => item['id'] as String).toSet();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading cart: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _updateQuantity(String cartItemId, int newQuantity, {int? stockQuantity}) async {
    if (_isUpdating) return;

    // Validate quantity limits
    if (newQuantity < 1) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Quantity cannot be less than 1'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    if (stockQuantity != null && newQuantity > stockQuantity) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Quantity cannot exceed available stock ($stockQuantity)'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    setState(() {
      _isUpdating = true;
    });

    try {
      await _cartService.updateCartItemQuantity(
        cartItemId: cartItemId,
        quantity: newQuantity,
      );
      await _loadCart();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating cart: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() {
        _isUpdating = false;
      });
    }
  }

  Future<void> _removeItem(String cartItemId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Item'),
        content: const Text('Are you sure you want to remove this item from your cart?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _cartService.removeFromCart(cartItemId: cartItemId);
        await _loadCart();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Item removed from cart'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error removing item: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _clearCart() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear Cart'),
        content: const Text('Are you sure you want to remove all items from your cart?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _cartService.clearCart();
        await _loadCart();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Cart cleared'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error clearing cart: ${e.toString()}'),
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
        title: const Text('My Cart'),
        actions: [
          if (_cart != null && (_cart!['cart_items'] as List?)?.isNotEmpty == true)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: _clearCart,
              tooltip: 'Clear Cart',
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _buildCartContent(),
    );
  }

  void _toggleItemSelection(String cartItemId) {
    setState(() {
      if (_selectedItemIds.contains(cartItemId)) {
        _selectedItemIds.remove(cartItemId);
      } else {
        _selectedItemIds.add(cartItemId);
      }
    });
  }

  void _toggleSelectAll() {
    setState(() {
      final items = _cart?['cart_items'] as List? ?? [];
      if (_selectedItemIds.length == items.length) {
        // Deselect all
        _selectedItemIds.clear();
      } else {
        // Select all
        _selectedItemIds = items.map((item) => item['id'] as String).toSet();
      }
    });
  }

  double _calculateSelectedTotal() {
    if (_cart == null) return 0.0;
    final items = _cart!['cart_items'] as List? ?? [];
    double total = 0.0;

    for (var item in items) {
      if (_selectedItemIds.contains(item['id'] as String)) {
        final furniture = item['furniture'] as Map<String, dynamic>?;
        if (furniture != null) {
          final price = (furniture['price'] as num?)?.toDouble() ?? 0.0;
          final quantity = (item['quantity'] as int?) ?? 0;
          total += price * quantity;
        }
      }
    }

    return total;
  }

  List<String> _getSelectedItemIds() {
    return _selectedItemIds.toList();
  }

  Widget _buildCartContent() {
    final items = _cart?['cart_items'] as List? ?? [];

    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.shopping_cart_outlined,
              size: 100,
              color: Colors.grey.shade300,
            ),
            const SizedBox(height: 24),
            Text(
              'Your cart is empty',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Add items to your cart to continue shopping',
              style: TextStyle(
                color: Colors.grey.shade500,
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const BrowseScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.shopping_bag),
              label: const Text('Browse Furniture'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.brown.shade700,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      );
    }

    final selectedTotal = _calculateSelectedTotal();
    final allSelected = items.isNotEmpty && _selectedItemIds.length == items.length;

    return Column(
      children: [
        // Select All Header
        if (items.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(color: Colors.grey.shade200),
              ),
            ),
            child: Row(
              children: [
                Checkbox(
                  value: allSelected,
                  onChanged: (value) => _toggleSelectAll(),
                ),
                const SizedBox(width: 8),
                Text(
                  'Select All (${_selectedItemIds.length}/${items.length})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadCart,
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index] as Map<String, dynamic>;
                final furniture = item['furniture'] as Map<String, dynamic>?;
                if (furniture == null) return const SizedBox.shrink();

                return _buildCartItem(item, furniture);
              },
            ),
          ),
        ),
        // Cart Summary
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 4,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Selected Items Total',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      Text(
                        'Total',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.brown.shade700,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${_selectedItemIds.length} item${_selectedItemIds.length != 1 ? 's' : ''}',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      Text(
                        '₱${selectedTotal.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.brown.shade700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: (_isUpdating || _selectedItemIds.isEmpty)
                      ? null
                      : () {
                          final selectedIds = _getSelectedItemIds();
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => CheckoutScreen(
                                selectedCartItemIds: selectedIds,
                              ),
                            ),
                          ).then((_) => _loadCart());
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.brown.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    _selectedItemIds.isEmpty
                        ? 'Select Items to Checkout'
                        : 'Proceed to Checkout (${_selectedItemIds.length})',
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
      ],
    );
  }

  Widget _buildCartItem(Map<String, dynamic> item, Map<String, dynamic> furniture) {
    final cartItemId = item['id'] as String;
    final quantity = item['quantity'] as int? ?? 1;
    final price = (furniture['price'] as num?)?.toDouble() ?? 0.0;
    final stockQuantity = furniture['stock_quantity'] as int? ?? 0;
    final itemTotal = price * quantity;
    final imageUrls = furniture['image_urls'] as List?;
    final firstImage = imageUrls != null && imageUrls.isNotEmpty ? imageUrls[0] : null;
    final furnitureId = furniture['id'] as String;
    final furnitureName = furniture['name'] as String? ?? 'Unknown';
    final isSelected = _selectedItemIds.contains(cartItemId);
    
    // Determine button states
    final canDecrease = quantity > 1;
    final canIncrease = quantity < stockQuantity;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isSelected
            ? BorderSide(color: Colors.brown.shade700, width: 2)
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => FurnitureDetailScreen(furnitureId: furnitureId),
            ),
          ).then((_) => _loadCart());
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Checkbox
              Checkbox(
                value: isSelected,
                onChanged: (value) {
                  _toggleItemSelection(cartItemId);
                },
              ),
              const SizedBox(width: 8),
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
                          child: Icon(
                            Icons.chair,
                            color: Colors.grey.shade400,
                          ),
                        ),
                      )
                    : Container(
                        width: 100,
                        height: 100,
                        color: Colors.grey.shade200,
                        child: Icon(
                          Icons.chair,
                          color: Colors.grey.shade400,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              // Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      furnitureName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '₱${price.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.brown.shade700,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Quantity Controls
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          IconButton(
                            icon: Icon(
                              Icons.remove_circle_outline,
                              size: 20,
                              color: canDecrease ? null : Colors.grey.shade400,
                            ),
                            onPressed: (_isUpdating || !canDecrease)
                                ? null
                                : () => _updateQuantity(cartItemId, quantity - 1, stockQuantity: stockQuantity),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            iconSize: 20,
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey.shade300),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              quantity.toString(),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.add_circle_outline,
                              size: 20,
                              color: canIncrease ? null : Colors.grey.shade400,
                            ),
                            onPressed: (_isUpdating || !canIncrease)
                                ? null
                                : () => _updateQuantity(cartItemId, quantity + 1, stockQuantity: stockQuantity),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            iconSize: 20,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    // Item Total Price
                    Text(
                      '₱${itemTotal.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.brown.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              // Remove button
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                onPressed: _isUpdating ? null : () => _removeItem(cartItemId),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

