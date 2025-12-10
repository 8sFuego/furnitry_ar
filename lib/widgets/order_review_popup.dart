import 'package:flutter/material.dart';
import '../services/review_service.dart';
import '../screens/review_form_screen.dart';

/// Popup widget that appears after order completion to allow customers
/// to rate and review products from their order
class OrderReviewPopup extends StatefulWidget {
  final String orderId;
  final List<Map<String, dynamic>> orderItems;

  const OrderReviewPopup({
    super.key,
    required this.orderId,
    required this.orderItems,
  });

  @override
  State<OrderReviewPopup> createState() => _OrderReviewPopupState();
}

class _OrderReviewPopupState extends State<OrderReviewPopup> {
  final _reviewService = ReviewService();
  Map<String, bool> _reviewedItems = {};
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _checkExistingReviews();
  }

  Future<void> _checkExistingReviews() async {
    setState(() => _isLoading = true);
    try {
      for (var item in widget.orderItems) {
        final furnitureId = item['furniture_id'] as String?;
        final orderItemId = item['id'] as String?;
        
        // Check review by furniture_id (regular orders) or order_item_id (custom designs)
        final review = await _reviewService.getOrderItemReview(
          furnitureId: furnitureId,
          orderItemId: orderItemId,
        );
        
        if (review != null) {
          // Use order_item_id as key if available, otherwise use furniture_id
          final key = orderItemId ?? furnitureId;
          if (key != null) {
            setState(() {
              _reviewedItems[key] = true;
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Error checking existing reviews: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _openReviewForm(Map<String, dynamic> orderItem) async {
    final furnitureId = orderItem['furniture_id'] as String?;
    final furnitureName = orderItem['furniture_name'] as String? ?? 'Product';
    final orderItemId = orderItem['id'] as String?;

    // Allow custom designs (furniture_id can be null)
    // if (furnitureId == null) return; // REMOVED - allow custom designs

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReviewFormScreen(
          furnitureId: furnitureId, // Can be null for custom designs
          furnitureName: furnitureName,
          orderId: widget.orderId,
          orderItemId: orderItemId,
        ),
      ),
    );

    // If review was submitted successfully, mark as reviewed
    if (result == true && mounted) {
      final key = orderItemId ?? furnitureId;
      if (key != null) {
        setState(() {
          _reviewedItems[key] = true;
        });
      }
    }
  }

  void _skipReview() {
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final unreviewedItems = widget.orderItems.where((item) {
      final furnitureId = item['furniture_id'] as String?;
      final orderItemId = item['id'] as String?;
      
      // Use order_item_id as key if available (for custom designs), otherwise use furniture_id
      final key = orderItemId ?? furnitureId;
      if (key == null) return false; // Skip items without both IDs
      
      return _reviewedItems[key] != true;
    }).toList();

    // If all items are reviewed, show completion message
    if (unreviewedItems.isEmpty && !_isLoading) {
      return Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_circle,
                color: Colors.green.shade600,
                size: 64,
              ),
              const SizedBox(height: 16),
              const Text(
                'Thank You!',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'You have reviewed all products from this order.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _skipReview,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.brown.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Close',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Container(
        constraints: const BoxConstraints(maxHeight: 600),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.brown.shade50,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.star,
                    color: Colors.brown.shade700,
                    size: 32,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Rate Your Purchase',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.brown.shade700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Share your experience with us',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Content
            Flexible(
              child: _isLoading
                  ? const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Please rate and review the products you received:',
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ...unreviewedItems.map((item) {
                            final furnitureName =
                                item['furniture_name'] as String? ?? 'Unknown Product';
                            final quantity = item['quantity'] as int? ?? 1;

                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: ListTile(
                                contentPadding: const EdgeInsets.all(16),
                                leading: Icon(
                                  Icons.chair,
                                  size: 40,
                                  color: Colors.brown.shade700,
                                ),
                                title: Text(
                                  furnitureName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text('Quantity: $quantity'),
                                trailing: Icon(
                                  Icons.arrow_forward_ios,
                                  size: 16,
                                  color: Colors.grey.shade600,
                                ),
                                onTap: () => _openReviewForm(item),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
            ),

            // Footer buttons
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: Colors.grey.shade300),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _skipReview,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Skip for Now'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: unreviewedItems.isEmpty
                          ? null
                          : () {
                              // Open review form for first unreviewed item
                              if (unreviewedItems.isNotEmpty) {
                                _openReviewForm(unreviewedItems.first);
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.brown.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Review Now',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

