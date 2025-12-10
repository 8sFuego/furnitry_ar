import 'package:flutter/material.dart';
import '../services/order_service.dart';
import '../services/review_service.dart';
import 'review_form_screen.dart';

/// Screen that shows orders with items that haven't been reviewed yet
class OrdersToReviewScreen extends StatefulWidget {
  const OrdersToReviewScreen({super.key});

  @override
  State<OrdersToReviewScreen> createState() => _OrdersToReviewScreenState();
}

class _OrdersToReviewScreenState extends State<OrdersToReviewScreen> {
  final _orderService = OrderService();
  final _reviewService = ReviewService();
  List<Map<String, dynamic>> _allCompletedOrders = [];
  Map<String, Set<String>> _reviewedFurnitureIds = {}; // orderId -> Set of reviewed item keys (furniture_id or order_item_id)
  bool _isLoading = true;
  String _filterType = 'needs_review'; // 'all' or 'needs_review'

  @override
  void initState() {
    super.initState();
    _loadCompletedOrders();
  }

  Future<void> _loadCompletedOrders() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Get all customer orders
      final orders = await _orderService.getCustomerOrders();

      // Filter to only completed orders (not delivered - only completed)
      final completedOrders = orders.where((order) {
        final status = (order['status'] as String? ?? '').toLowerCase();
        return status == 'completed';
      }).toList();

      // For each order, check which items have been reviewed
      final Map<String, Set<String>> reviewedItems = {};
      
      for (var order in completedOrders) {
        final orderId = order['id'] as String;
        final orderItems = order['order_items'] as List? ?? [];
        final reviewedSet = <String>{};

        for (var item in orderItems) {
          final furnitureId = item['furniture_id'] as String?;
          final orderItemId = item['id'] as String?;
          
          // Check review by furniture_id (regular) or order_item_id (custom designs)
          final review = await _reviewService.getOrderItemReview(
            furnitureId: furnitureId,
            orderItemId: orderItemId,
          );
          
          if (review != null) {
            // Use order_item_id as key if available, otherwise use furniture_id
            final key = orderItemId ?? furnitureId;
            if (key != null) {
              reviewedSet.add(key);
            }
          }
        }

        reviewedItems[orderId] = reviewedSet;
      }

      setState(() {
        _allCompletedOrders = completedOrders;
        _reviewedFurnitureIds = reviewedItems;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading orders: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  List<Map<String, dynamic>> get _filteredOrders {
    if (_filterType == 'all') {
      return _allCompletedOrders;
    } else {
      // Filter to only orders that have at least one unreviewed item
      return _allCompletedOrders.where((order) {
        final orderId = order['id'] as String;
        final orderItems = order['order_items'] as List? ?? [];
        final reviewedSet = _reviewedFurnitureIds[orderId] ?? <String>{};

        // Check if there's at least one unreviewed item
        for (var item in orderItems) {
          final furnitureId = item['furniture_id'] as String?;
          final orderItemId = item['id'] as String?;
          
          // Use order_item_id as key if available (for custom designs), otherwise use furniture_id
          final key = orderItemId ?? furnitureId;
          if (key != null && !reviewedSet.contains(key)) {
            return true; // This order has unreviewed items
          }
        }
        return false;
      }).toList();
    }
  }

  Future<void> _openReviewForm(Map<String, dynamic> orderItem, String orderId) async {
    final furnitureId = orderItem['furniture_id'] as String?;
    final furnitureName = orderItem['furniture_name'] as String? ?? 'Product';
    final orderItemId = orderItem['id'] as String?;

    // Allow custom designs (furniture_id can be null)
    // if (furnitureId == null) return; // REMOVED - allow custom designs

    // Check if there's an existing review for this item
    Map<String, dynamic>? existingReview;
    if (orderItemId != null || furnitureId != null) {
      existingReview = await _reviewService.getOrderItemReview(
        furnitureId: furnitureId,
        orderItemId: orderItemId,
      );
    }

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReviewFormScreen(
          furnitureId: furnitureId, // Can be null for custom designs
          furnitureName: furnitureName,
          orderId: orderId,
          orderItemId: orderItemId,
          existingReview: existingReview, // Pass existing review for editing
        ),
      ),
    );

    // If review was submitted successfully, reload the list
    if (result == true && mounted) {
      await _loadCompletedOrders();
    }
  }

  List<Map<String, dynamic>> _getUnreviewedItems(Map<String, dynamic> order) {
    final orderId = order['id'] as String;
    final orderItems = order['order_items'] as List? ?? [];
    final reviewedSet = _reviewedFurnitureIds[orderId] ?? <String>{};

    return orderItems.where((item) {
      final furnitureId = item['furniture_id'] as String?;
      final orderItemId = item['id'] as String?;
      
      // Use order_item_id as key if available (for custom designs), otherwise use furniture_id
      final key = orderItemId ?? furnitureId;
      if (key == null) return false; // Skip items without both IDs
      
      return !reviewedSet.contains(key);
    }).map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  List<Map<String, dynamic>> _getAllItems(Map<String, dynamic> order) {
    final orderItems = order['order_items'] as List? ?? [];
    return orderItems.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  bool _isItemReviewed(Map<String, dynamic> order, Map<String, dynamic> item) {
    final orderId = order['id'] as String;
    final furnitureId = item['furniture_id'] as String?;
    final orderItemId = item['id'] as String?;
    
    // Use order_item_id as key if available (for custom designs), otherwise use furniture_id
    final key = orderItemId ?? furnitureId;
    if (key == null) return false;
    
    final reviewedSet = _reviewedFurnitureIds[orderId] ?? <String>{};
    return reviewedSet.contains(key);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rate & Review Products'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadCompletedOrders,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter Tabs
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.shade200,
                  blurRadius: 2,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildFilterTab(
                    'Needs Review',
                    'needs_review',
                    Icons.star_outline,
                  ),
                ),
                Expanded(
                  child: _buildFilterTab(
                    'All Completed',
                    'all',
                    Icons.check_circle_outline,
                  ),
                ),
              ],
            ),
          ),
          // Orders List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredOrders.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _filterType == 'needs_review'
                                  ? Icons.check_circle_outline
                                  : Icons.inbox_outlined,
                              size: 64,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _filterType == 'needs_review'
                                  ? 'All Caught Up!'
                                  : 'No Completed Orders',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _filterType == 'needs_review'
                                  ? 'You have reviewed all your orders.'
                                  : 'You don\'t have any completed orders yet.',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadCompletedOrders,
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _filteredOrders.length,
                          itemBuilder: (context, index) {
                            final order = _filteredOrders[index];
                            if (_filterType == 'all') {
                              final allItems = _getAllItems(order);
                              return _buildOrderCard(order, allItems, showAll: true);
                            } else {
                              final unreviewedItems = _getUnreviewedItems(order);
                              if (unreviewedItems.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              return _buildOrderCard(order, unreviewedItems, showAll: false);
                            }
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterTab(String label, String value, IconData icon) {
    final isSelected = _filterType == value;
    return InkWell(
      onTap: () {
        setState(() {
          _filterType = value;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? Colors.brown.shade50 : Colors.transparent,
          border: Border(
            bottom: BorderSide(
              color: isSelected ? Colors.brown.shade700 : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? Colors.brown.shade700 : Colors.grey.shade600,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? Colors.brown.shade700 : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderCard(
    Map<String, dynamic> order,
    List<Map<String, dynamic>> items, {
    required bool showAll,
  }) {
    final orderNumber = order['order_number'] as String? ?? 'N/A';
    final status = order['status'] as String? ?? 'pending';
    final createdAt = order['created_at'] as String?;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Order Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Order #$orderNumber',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (createdAt != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          _formatDate(createdAt),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _getStatusColor(status).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: TextStyle(
                      color: _getStatusColor(status),
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),
            // Items Section
            Text(
              showAll
                  ? 'Order Items (${items.length})'
                  : 'Items to Review (${items.length})',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 12),
            ...items.map((item) {
              final furnitureName = item['furniture_name'] as String? ?? 'Unknown Product';
              final quantity = item['quantity'] as int? ?? 1;
              final isReviewed = showAll ? _isItemReviewed(order, item) : false;

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                color: isReviewed ? Colors.green.shade50 : Colors.amber.shade50,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: Icon(
                    isReviewed ? Icons.check_circle : Icons.star_outline,
                    color: isReviewed ? Colors.green.shade700 : Colors.amber.shade700,
                    size: 32,
                  ),
                  title: Text(
                    furnitureName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Quantity: $quantity'),
                      if (isReviewed) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              Icons.check_circle,
                              size: 14,
                              color: Colors.green.shade700,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Reviewed',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.green.shade700,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                  trailing: isReviewed
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Edit',
                              style: TextStyle(
                                color: Colors.blue.shade700,
                                fontWeight: FontWeight.w500,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.edit,
                              color: Colors.blue.shade700,
                              size: 20,
                            ),
                          ],
                        )
                      : Icon(
                          Icons.arrow_forward_ios,
                          size: 16,
                          color: Colors.grey.shade600,
                        ),
                  onTap: () => _openReviewForm(item, order['id'] as String), // Always clickable
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return dateString;
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'delivered':
      case 'completed':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'processing':
        return Colors.blue;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}

