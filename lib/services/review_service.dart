import 'package:supabase_flutter/supabase_flutter.dart';

class ReviewService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user ID
  String? get currentUserId => _supabase.auth.currentUser?.id;

  // Get or create a placeholder furniture ID for custom designs
  // This is needed because reviews table requires furniture_id NOT NULL
  Future<String> _getCustomDesignFurnitureId() async {
    try {
      // Try to find existing "Custom Design" furniture entry
      final customDesignFurniture = await _supabase
          .from('furniture')
          .select('id')
          .eq('name', 'Custom Design')
          .eq('sku', 'CUSTOM_DESIGN_PLACEHOLDER')
          .maybeSingle();

      if (customDesignFurniture != null) {
        return customDesignFurniture['id'] as String;
      }

      // If not found, create a placeholder furniture entry for custom designs
      // This is a one-time setup that allows custom designs to be reviewed
      final placeholder = await _supabase
          .from('furniture')
          .insert({
            'name': 'Custom Design',
            'description': 'Placeholder furniture entry for custom design reviews',
            'price': 0,
            'stock_quantity': 0,
            'sku': 'CUSTOM_DESIGN_PLACEHOLDER',
            'is_active': false, // Hidden from catalog
            'is_featured': false,
          })
          .select('id')
          .single();

      return placeholder['id'] as String;
    } catch (e) {
      // If creation fails (e.g., already exists), try to find it again
      final customDesignFurniture = await _supabase
          .from('furniture')
          .select('id')
          .eq('sku', 'CUSTOM_DESIGN_PLACEHOLDER')
          .maybeSingle();

      if (customDesignFurniture != null) {
        return customDesignFurniture['id'] as String;
      }

      // If still not found, throw error
      throw Exception('Failed to get custom design furniture placeholder: $e');
    }
  }

  // Submit a review for a product
  // For custom designs, furnitureId can be null and we'll use a placeholder
  Future<Map<String, dynamic>> submitReview({
    String? furnitureId, // Made optional for custom designs
    required int rating,
    required String reviewText,
    String? orderId, // Kept for backward compatibility in function signature, but not saved to DB
    String? orderItemId,
    List<String>? imageUrls,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    if (rating < 1 || rating > 5) {
      throw Exception('Rating must be between 1 and 5');
    }

    // For custom designs (furniture_id is null), use placeholder furniture_id
    String effectiveFurnitureId = furnitureId ?? await _getCustomDesignFurnitureId();

    try {
      // Check if user already reviewed this product/order item
      Map<String, dynamic>? existingReview;

      if (orderItemId != null) {
        // Check by order_item_id first (for custom designs or to find existing review)
        existingReview = await _supabase
            .from('reviews')
            .select()
            .eq('order_item_id', orderItemId)
            .eq('customer_id', currentUserId!)
            .maybeSingle();
      }

      // If not found by order_item_id, check by furniture_id
      if (existingReview == null) {
        existingReview = await _supabase
            .from('reviews')
            .select()
            .eq('furniture_id', effectiveFurnitureId)
            .eq('customer_id', currentUserId!)
            .maybeSingle();
      }

      Map<String, dynamic> review;

      // Database schema only has order_item_id, not order_id
      // is_verified_purchase is true if order_item_id is provided
      final isVerifiedPurchase = orderItemId != null;
      final reviewData = <String, dynamic>{
        'rating': rating,
        'review_text': reviewText,
        'images': imageUrls,
        'is_verified_purchase': isVerifiedPurchase,
      };

      // Add order_item_id if provided (per database schema - this is the only order-related field)
      if (orderItemId != null) {
        reviewData['order_item_id'] = orderItemId;
      }

      if (existingReview != null) {
        // Update existing review
        reviewData['updated_at'] = DateTime.now().toIso8601String();
        review = await _supabase
            .from('reviews')
            .update(reviewData)
            .eq('id', existingReview['id'])
            .select()
            .single();
      } else {
        // Create new review
        reviewData.addAll({
          'furniture_id': effectiveFurnitureId,
          'customer_id': currentUserId!,
          'is_approved': true, // Reviews are automatically approved and visible
        });
        review = await _supabase
            .from('reviews')
            .insert(reviewData)
            .select()
            .single();
      }

      return review;
    } catch (e) {
      rethrow;
    }
  }

  // Get reviews for a product
  // Only shows reviews from completed orders (orders.status = 'completed')
  Future<List<Map<String, dynamic>>> getProductReviews({
    required String furnitureId,
    int? limit,
    int? offset,
    String? sortBy, // 'newest', 'oldest', 'highest_rating', 'lowest_rating'
  }) async {
    try {
      // Get all reviews for this furniture with order_item_id
      // Reviews are visible immediately (no admin approval required)
      final allReviews = await _supabase
          .from('reviews')
          .select('*, customers(full_name, avatar_url)')
          .eq('furniture_id', furnitureId)
          .not('order_item_id', 'is', null); // Only reviews with order_item_id (from actual orders)

      if (allReviews.isEmpty) {
        return [];
      }

      // Extract order_item_ids from reviews
      final orderItemIds = <String>[];
      for (var review in allReviews) {
        final orderItemId = review['order_item_id'] as String?;
        if (orderItemId != null) {
          orderItemIds.add(orderItemId);
        }
      }

      if (orderItemIds.isEmpty) {
        return [];
      }

      // Get order_items with their order_id
      final orderItems = await _supabase
          .from('order_items')
          .select('id, order_id')
          .inFilter('id', orderItemIds);

      // Map order_item_id to order_id
      final orderItemToOrderMap = <String, String>{};
      final orderIds = <String>{};
      for (var item in orderItems) {
        final itemId = item['id'] as String?;
        final orderId = item['order_id'] as String?;
        if (itemId != null && orderId != null) {
          orderItemToOrderMap[itemId] = orderId;
          orderIds.add(orderId);
        }
      }

      if (orderIds.isEmpty) {
        return [];
      }

      // Get completed orders
      final completedOrders = <String>{};
      final orders = await _supabase
          .from('orders')
          .select('id')
          .inFilter('id', orderIds.toList())
          .eq('status', 'completed');
      
      for (var order in orders) {
        completedOrders.add(order['id'] as String);
      }

      // Filter reviews to only those from completed orders
      final filteredReviews = <Map<String, dynamic>>[];
      for (var review in allReviews) {
        final orderItemId = review['order_item_id'] as String?;
        if (orderItemId != null) {
          final orderId = orderItemToOrderMap[orderItemId];
          if (orderId != null && completedOrders.contains(orderId)) {
            filteredReviews.add(review);
          }
        }
      }

      // Apply sorting
      if (sortBy == 'newest' || sortBy == null) {
        filteredReviews.sort((a, b) {
          final aDate = a['created_at'] as String? ?? '';
          final bDate = b['created_at'] as String? ?? '';
          return bDate.compareTo(aDate);
        });
      } else if (sortBy == 'oldest') {
        filteredReviews.sort((a, b) {
          final aDate = a['created_at'] as String? ?? '';
          final bDate = b['created_at'] as String? ?? '';
          return aDate.compareTo(bDate);
        });
      } else if (sortBy == 'highest_rating') {
        filteredReviews.sort((a, b) {
          final aRating = a['rating'] as int? ?? 0;
          final bRating = b['rating'] as int? ?? 0;
          return bRating.compareTo(aRating);
        });
      } else if (sortBy == 'lowest_rating') {
        filteredReviews.sort((a, b) {
          final aRating = a['rating'] as int? ?? 0;
          final bRating = b['rating'] as int? ?? 0;
          return aRating.compareTo(bRating);
        });
      }

      // Apply pagination
      final startIndex = offset ?? 0;
      final endIndex = limit != null ? startIndex + limit : filteredReviews.length;
      final paginatedReviews = filteredReviews.sublist(
        startIndex < filteredReviews.length ? startIndex : filteredReviews.length,
        endIndex < filteredReviews.length ? endIndex : filteredReviews.length,
      );

      return paginatedReviews;
    } catch (e) {
      rethrow;
    }
  }

  // Get review statistics for a product
  // Only counts reviews from completed orders (orders.status = 'completed')
  Future<Map<String, dynamic>> getProductReviewStats(String furnitureId) async {
    try {
      // Get all reviews for this furniture with order_item_id
      // Reviews are visible immediately (no admin approval required)
      final allReviews = await _supabase
          .from('reviews')
          .select('rating, order_item_id')
          .eq('furniture_id', furnitureId)
          .not('order_item_id', 'is', null); // Only reviews with order_item_id

      if (allReviews.isEmpty) {
        return {
          'average_rating': 0.0,
          'total_reviews': 0,
          'rating_distribution': {
            '5': 0,
            '4': 0,
            '3': 0,
            '2': 0,
            '1': 0,
          },
        };
      }

      // Extract order_item_ids from reviews
      final orderItemIds = <String>[];
      for (var review in allReviews) {
        final orderItemId = review['order_item_id'] as String?;
        if (orderItemId != null) {
          orderItemIds.add(orderItemId);
        }
      }

      if (orderItemIds.isEmpty) {
        return {
          'average_rating': 0.0,
          'total_reviews': 0,
          'rating_distribution': {
            '5': 0,
            '4': 0,
            '3': 0,
            '2': 0,
            '1': 0,
          },
        };
      }

      // Get order_items with their order_id
      final orderItems = await _supabase
          .from('order_items')
          .select('id, order_id')
          .inFilter('id', orderItemIds);

      // Map order_item_id to order_id
      final orderItemToOrderMap = <String, String>{};
      final orderIds = <String>{};
      for (var item in orderItems) {
        final itemId = item['id'] as String?;
        final orderId = item['order_id'] as String?;
        if (itemId != null && orderId != null) {
          orderItemToOrderMap[itemId] = orderId;
          orderIds.add(orderId);
        }
      }

      if (orderIds.isEmpty) {
        return {
          'average_rating': 0.0,
          'total_reviews': 0,
          'rating_distribution': {
            '5': 0,
            '4': 0,
            '3': 0,
            '2': 0,
            '1': 0,
          },
        };
      }

      // Get completed orders
      final completedOrders = <String>{};
      final orders = await _supabase
          .from('orders')
          .select('id')
          .inFilter('id', orderIds.toList())
          .eq('status', 'completed');
      
      for (var order in orders) {
        completedOrders.add(order['id'] as String);
      }

      // Filter reviews to only those from completed orders
      final completedOrderReviews = <Map<String, dynamic>>[];
      for (var review in allReviews) {
        final orderItemId = review['order_item_id'] as String?;
        if (orderItemId != null) {
          final orderId = orderItemToOrderMap[orderItemId];
          if (orderId != null && completedOrders.contains(orderId)) {
            completedOrderReviews.add(review);
          }
        }
      }

      if (completedOrderReviews.isEmpty) {
        return {
          'average_rating': 0.0,
          'total_reviews': 0,
          'rating_distribution': {
            '5': 0,
            '4': 0,
            '3': 0,
            '2': 0,
            '1': 0,
          },
        };
      }

      double totalRating = 0;
      final ratingDistribution = {'5': 0, '4': 0, '3': 0, '2': 0, '1': 0};

      for (var review in completedOrderReviews) {
        final rating = review['rating'] as int;
        totalRating += rating;
        ratingDistribution[rating.toString()] =
            (ratingDistribution[rating.toString()] as int) + 1;
      }

      return {
        'average_rating': totalRating / completedOrderReviews.length,
        'total_reviews': completedOrderReviews.length,
        'rating_distribution': ratingDistribution,
      };
    } catch (e) {
      rethrow;
    }
  }

  // Get user's review for a product (by furniture_id)
  Future<Map<String, dynamic>?> getUserReview(String furnitureId) async {
    if (currentUserId == null) {
      return null;
    }

    try {
      final review = await _supabase
          .from('reviews')
          .select()
          .eq('furniture_id', furnitureId)
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      return review;
    } catch (e) {
      return null;
    }
  }

  // Get user's review for an order item (by order_item_id) - for custom designs
  Future<Map<String, dynamic>?> getReviewByOrderItemId(String orderItemId) async {
    if (currentUserId == null) {
      return null;
    }

    try {
      final review = await _supabase
          .from('reviews')
          .select()
          .eq('order_item_id', orderItemId)
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      return review;
    } catch (e) {
      return null;
    }
  }

  // Check if an order item has been reviewed (handles both regular and custom designs)
  Future<Map<String, dynamic>?> getOrderItemReview({
    String? furnitureId,
    String? orderItemId,
  }) async {
    if (currentUserId == null) return null;

    try {
      // For regular orders, check by furniture_id
      if (furnitureId != null) {
        return await getUserReview(furnitureId);
      }
      
      // For custom designs (furniture_id is null), check by order_item_id
      if (orderItemId != null) {
        return await getReviewByOrderItemId(orderItemId);
      }

      return null;
    } catch (e) {
      return null;
    }
  }

  // Get user's all reviews
  Future<List<Map<String, dynamic>>> getUserReviews() async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final reviews = await _supabase
          .from('reviews')
          .select('*, furniture(id, name, image_urls)')
          .eq('customer_id', currentUserId!)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(reviews);
    } catch (e) {
      rethrow;
    }
  }

  // Delete user's review
  Future<void> deleteReview(String reviewId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      await _supabase
          .from('reviews')
          .delete()
          .eq('id', reviewId)
          .eq('customer_id', currentUserId!);
    } catch (e) {
      rethrow;
    }
  }

  // Debug method: Check review status for a furniture item
  // This helps diagnose why reviews aren't showing
  Future<Map<String, dynamic>> debugReviewStatus(String furnitureId) async {
    try {
      // Get all reviews (approved and unapproved)
      final allReviews = await _supabase
          .from('reviews')
          .select('id, rating, is_approved, order_item_id, created_at, order_items(order_id, orders(status))')
          .eq('furniture_id', furnitureId);

      final approvedCount = allReviews.where((r) => r['is_approved'] == true).length;
      final unapprovedCount = allReviews.where((r) => r['is_approved'] == false).length;
      final withOrderItemId = allReviews.where((r) => r['order_item_id'] != null).length;
      final withoutOrderItemId = allReviews.where((r) => r['order_item_id'] == null).length;

      // Check order statuses
      final completedOrders = <String>{};
      final otherStatusOrders = <String, String>{};
      
      for (var review in allReviews) {
        final orderItems = review['order_items'] as List?;
        if (orderItems != null && orderItems.isNotEmpty) {
          final orderItem = orderItems[0] as Map<String, dynamic>;
          final orders = orderItem['orders'] as List?;
          if (orders != null && orders.isNotEmpty) {
            final order = orders[0] as Map<String, dynamic>;
            final orderId = orderItem['order_id'] as String?;
            final orderStatus = order['status'] as String?;
            if (orderId != null) {
              if (orderStatus == 'completed') {
                completedOrders.add(orderId);
              } else {
                otherStatusOrders[orderId] = orderStatus ?? 'unknown';
              }
            }
          }
        }
      }

      return {
        'total_reviews': allReviews.length,
        'approved_reviews': approvedCount,
        'unapproved_reviews': unapprovedCount,
        'reviews_with_order_item_id': withOrderItemId,
        'reviews_without_order_item_id': withoutOrderItemId,
        'completed_orders_count': completedOrders.length,
        'other_status_orders': otherStatusOrders,
        'reviews': allReviews.map((r) => {
          'id': r['id'],
          'rating': r['rating'],
          'is_approved': r['is_approved'],
          'has_order_item_id': r['order_item_id'] != null,
          'order_status': _getOrderStatusFromReview(r),
        }).toList(),
      };
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  String? _getOrderStatusFromReview(Map<String, dynamic> review) {
    final orderItems = review['order_items'] as List?;
    if (orderItems != null && orderItems.isNotEmpty) {
      final orderItem = orderItems[0] as Map<String, dynamic>;
      final orders = orderItem['orders'] as List?;
      if (orders != null && orders.isNotEmpty) {
        final order = orders[0] as Map<String, dynamic>;
        return order['status'] as String?;
      }
    }
    return null;
  }

  // Check if customer can write a review (has received order with this furniture)
  Future<bool> canWriteReview(String furnitureId) async {
    if (currentUserId == null) {
      return false;
    }

    try {
      // Check if customer has any delivered orders containing this furniture
      // First get order items for this furniture
      final orderItems = await _supabase
          .from('order_items')
          .select('order_id')
          .eq('furniture_id', furnitureId)
          .limit(100);

      if ((orderItems as List).isEmpty) {
        return false;
      }

      final orderIds = (orderItems as List<dynamic>)
          .map((item) => item['order_id'] as String)
          .toList();

      // Check if any of these orders belong to the customer and are delivered
      var query = _supabase
          .from('orders')
          .select('id')
          .eq('customer_id', currentUserId!)
          .eq('status', 'delivered')
          .not('delivered_at', 'is', null);
      
      // Filter by order IDs using 'in' filter
      query = query.inFilter('id', orderIds);
      
      final orders = await query.limit(1);

      return (orders as List).isNotEmpty;
    } catch (e) {
      return false;
    }
  }
}

