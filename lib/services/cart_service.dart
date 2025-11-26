import 'package:supabase_flutter/supabase_flutter.dart';

class CartService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user ID
  String? get currentUserId => _supabase.auth.currentUser?.id;

  // Get or create cart for current user (public method for external use)
  Future<String> getOrCreateCartId() async {
    return await _getOrCreateCart();
  }

  // Get or create cart for current user
  Future<String> _getOrCreateCart() async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Try to get existing cart
      final existingCart = await _supabase
          .from('cart')
          .select('id')
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      if (existingCart != null) {
        return existingCart['id'] as String;
      }

      // Create new cart
      final newCart = await _supabase
          .from('cart')
          .insert({'customer_id': currentUserId!})
          .select('id')
          .single();

      return newCart['id'] as String;
    } catch (e) {
      rethrow;
    }
  }

  // Get cart with items
  Future<Map<String, dynamic>> getCart() async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final cartId = await _getOrCreateCart();

      // Fetch cart
      final cart = await _supabase
          .from('cart')
          .select('*')
          .eq('id', cartId)
          .single();

      // Fetch cart items with furniture and categories
      final cartItems = await _supabase
          .from('cart_items')
          .select('*, furniture(*, categories(*))')
          .eq('cart_id', cartId);

      // Combine cart with items
      return {
        ...cart,
        'cart_items': cartItems,
      };
    } catch (e) {
      rethrow;
    }
  }

  // Get cart items count
  Future<int> getCartItemCount() async {
    try {
      final cart = await getCart();
      final items = cart['cart_items'] as List? ?? [];
      int totalCount = 0;
      for (var item in items) {
        totalCount += (item['quantity'] as int? ?? 0);
      }
      return totalCount;
    } catch (e) {
      return 0;
    }
  }

  // Add item to cart
  Future<void> addToCart({
    required String furnitureId,
    int quantity = 1,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final cartId = await _getOrCreateCart();

      // Check if item already exists in cart
      final existingItem = await _supabase
          .from('cart_items')
          .select('id, quantity')
          .eq('cart_id', cartId)
          .eq('furniture_id', furnitureId)
          .maybeSingle();

      if (existingItem != null) {
        // Update quantity
        final newQuantity = (existingItem['quantity'] as int) + quantity;
        await _supabase
            .from('cart_items')
            .update({'quantity': newQuantity})
            .eq('id', existingItem['id']);
      } else {
        // Add new item
        await _supabase.from('cart_items').insert({
          'cart_id': cartId,
          'furniture_id': furnitureId,
          'quantity': quantity,
        });
      }
    } catch (e) {
      rethrow;
    }
  }

  // Update cart item quantity
  Future<void> updateCartItemQuantity({
    required String cartItemId,
    required int quantity,
  }) async {
    if (quantity <= 0) {
      await removeFromCart(cartItemId: cartItemId);
      return;
    }

    try {
      await _supabase
          .from('cart_items')
          .update({'quantity': quantity})
          .eq('id', cartItemId);
    } catch (e) {
      rethrow;
    }
  }

  // Remove item from cart
  Future<void> removeFromCart({required String cartItemId}) async {
    try {
      await _supabase.from('cart_items').delete().eq('id', cartItemId);
    } catch (e) {
      rethrow;
    }
  }

  // Clear entire cart
  Future<void> clearCart() async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final cartId = await _getOrCreateCart();
      await _supabase.from('cart_items').delete().eq('cart_id', cartId);
    } catch (e) {
      rethrow;
    }
  }

  // Remove selected items from cart
  Future<void> removeSelectedItems(List<String> cartItemIds) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    if (cartItemIds.isEmpty) {
      return;
    }

    try {
      final cartId = await _getOrCreateCart();
      await _supabase
          .from('cart_items')
          .delete()
          .eq('cart_id', cartId)
          .inFilter('id', cartItemIds);
    } catch (e) {
      rethrow;
    }
  }

  // Calculate cart total
  double calculateCartTotal(Map<String, dynamic> cart) {
    final items = cart['cart_items'] as List? ?? [];
    double total = 0.0;

    for (var item in items) {
      final furniture = item['furniture'] as Map<String, dynamic>?;
      if (furniture != null) {
        final price = (furniture['price'] as num?)?.toDouble() ?? 0.0;
        final quantity = (item['quantity'] as int?) ?? 0;
        total += price * quantity;
      }
    }

    return total;
  }
}

