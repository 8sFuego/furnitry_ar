import 'package:supabase_flutter/supabase_flutter.dart';

class ReviewService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user ID
  String? get currentUserId => _supabase.auth.currentUser?.id;

  // Submit a review for a product
  Future<Map<String, dynamic>> submitReview({
    required String furnitureId,
    required int rating,
    required String reviewText,
    String? orderId,
    List<String>? imageUrls,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    if (rating < 1 || rating > 5) {
      throw Exception('Rating must be between 1 and 5');
    }

    try {
      // Check if user already reviewed this product
      final existingReview = await _supabase
          .from('reviews')
          .select()
          .eq('furniture_id', furnitureId)
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      Map<String, dynamic> review;

      if (existingReview != null) {
        // Update existing review
        review = await _supabase
            .from('reviews')
            .update({
              'rating': rating,
              'review_text': reviewText,
              'images': imageUrls,
              'is_verified_purchase': orderId != null,
              'order_id': orderId,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', existingReview['id'])
            .select()
            .single();
      } else {
        // Create new review
        review = await _supabase
            .from('reviews')
            .insert({
              'furniture_id': furnitureId,
              'customer_id': currentUserId!,
              'rating': rating,
              'review_text': reviewText,
              'images': imageUrls,
              'is_verified_purchase': orderId != null,
              'order_id': orderId,
              'is_approved': false, // Needs admin approval
            })
            .select()
            .single();
      }

      return review;
    } catch (e) {
      rethrow;
    }
  }

  // Get reviews for a product
  Future<List<Map<String, dynamic>>> getProductReviews({
    required String furnitureId,
    int? limit,
    int? offset,
    String? sortBy, // 'newest', 'oldest', 'highest_rating', 'lowest_rating'
  }) async {
    try {
      final query = _supabase
          .from('reviews')
          .select('*, customers(full_name, avatar_url)')
          .eq('furniture_id', furnitureId)
          .eq('is_approved', true); // Only show approved reviews

      // Apply sorting
      if (sortBy == 'newest' || sortBy == null) {
        query.order('created_at', ascending: false);
      } else if (sortBy == 'oldest') {
        query.order('created_at', ascending: true);
      } else if (sortBy == 'highest_rating') {
        query.order('rating', ascending: false);
      } else if (sortBy == 'lowest_rating') {
        query.order('rating', ascending: true);
      }

      if (limit != null) {
        query.limit(limit);
      }

      if (offset != null && limit != null) {
        query.range(offset, offset + limit - 1);
      }

      final reviews = await query;
      return List<Map<String, dynamic>>.from(reviews);
    } catch (e) {
      rethrow;
    }
  }

  // Get review statistics for a product
  Future<Map<String, dynamic>> getProductReviewStats(String furnitureId) async {
    try {
      final reviews = await _supabase
          .from('reviews')
          .select('rating')
          .eq('furniture_id', furnitureId)
          .eq('is_approved', true);

      final reviewsList = List<Map<String, dynamic>>.from(reviews);

      if (reviewsList.isEmpty) {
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

      for (var review in reviewsList) {
        final rating = review['rating'] as int;
        totalRating += rating;
        ratingDistribution[rating.toString()] =
            (ratingDistribution[rating.toString()] as int) + 1;
      }

      return {
        'average_rating': totalRating / reviewsList.length,
        'total_reviews': reviewsList.length,
        'rating_distribution': ratingDistribution,
      };
    } catch (e) {
      rethrow;
    }
  }

  // Get user's review for a product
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
}

