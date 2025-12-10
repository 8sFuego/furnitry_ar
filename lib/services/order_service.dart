import 'package:supabase_flutter/supabase_flutter.dart';

import 'custom_design_status_sync_service.dart';

class OrderService {
  final SupabaseClient _supabase = Supabase.instance.client;
  final CustomDesignStatusSyncService _customDesignSync = CustomDesignStatusSyncService();

  // Get current user ID
  String? get currentUserId => _supabase.auth.currentUser?.id;

  // Create order from cart
  Future<Map<String, dynamic>> createOrder({
    required Map<String, dynamic> shippingAddress,
    Map<String, dynamic>? billingAddress,
    required double subtotal,
    double tax = 0.0,
    double shippingCost = 0.0,
    String? deliveryMethod,
    String? notes,
    List<String>? selectedCartItemIds,
    bool requiresCustomization = false,
    String? customizationNotes,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Get cart
      final cartResponse = await _supabase
          .from('cart')
          .select('id')
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      if (cartResponse == null) {
        throw Exception('Cart not found');
      }

      final cartId = cartResponse['id'] as String;

      // Get cart items with furniture separately (PostgREST relationship detection issue)
      var cartItemsQuery = _supabase
          .from('cart_items')
          .select('*, furniture(*)')
          .eq('cart_id', cartId);

      // Filter to selected items if provided
      if (selectedCartItemIds != null && selectedCartItemIds.isNotEmpty) {
        cartItemsQuery = cartItemsQuery.inFilter('id', selectedCartItemIds);
      }

      final cartItems = await cartItemsQuery;
      if (cartItems.isEmpty) {
        throw Exception(selectedCartItemIds != null && selectedCartItemIds.isNotEmpty
            ? 'No selected items found in cart'
            : 'Cart is empty');
      }

      // Determine production requirements and total
      bool requiresProduction = requiresCustomization;
      final List<Map<String, dynamic>> stockDeductionQueue = [];
      final List<Map<String, dynamic>> preparedItems = [];

      for (final cartItem in cartItems) {
        final furniture = cartItem['furniture'] as Map<String, dynamic>;
        final furnitureId = furniture['id'] as String;
        final price = (furniture['price'] as num?)?.toDouble() ?? 0.0;
        final quantity = (cartItem['quantity'] as int?) ?? 1;
        final currentStock = (furniture['stock_quantity'] as num?)?.toInt() ?? 0;
        final hasStock = currentStock >= quantity && quantity > 0;
        final fulfilledFromStock = hasStock && !requiresCustomization;

        if (!hasStock) {
          requiresProduction = true;
        }

        if (fulfilledFromStock) {
          stockDeductionQueue.add({
            'furniture_id': furnitureId,
            'quantity': quantity,
            'current_stock': currentStock,
          });
        } else {
          requiresProduction = true;
        }

        preparedItems.add({
          'furniture_id': furnitureId,
          'furniture_name': furniture['name'] ?? 'Unknown',
          'price': price,
          'quantity': quantity,
        });
      }

      // Calculate totals
      final totalAmount = subtotal + tax + shippingCost;

      // Add delivery method to shipping address if provided
      final shippingAddressWithMethod = Map<String, dynamic>.from(shippingAddress);
      if (deliveryMethod != null) {
        shippingAddressWithMethod['delivery_method'] = deliveryMethod;
      }

      // Create order
      // Note: order_number is set by trigger set_order_number_trigger
      // Note: production_status defaults to 'not_required'
      final orderResponse = await _supabase
          .from('orders')
          .insert({
            'customer_id': currentUserId!,
            'status': 'pending_admin_approval',
            'subtotal': subtotal,
            'tax': tax,
            'shipping_cost': shippingCost,
            'total_amount': totalAmount,
            'shipping_address': shippingAddressWithMethod,
            'billing_address': billingAddress ?? shippingAddress,
            'payment_status': 'pending',
            'notes': notes,
            'requires_customization': requiresCustomization,
            'customization_notes': customizationNotes,
            'requires_production': requiresProduction,
            'stock_deducted': false, // Stock will be deducted when payment is submitted/paid
            'production_status': requiresProduction ? 'pending' : 'not_required',
          })
          .select()
          .single();

      final orderId = orderResponse['id'] as String;

      // Create order items and queue stock deductions
      final orderItems = [];
      for (final prepared in preparedItems) {
        final orderItem = await _supabase
            .from('order_items')
            .insert({
              'order_id': orderId,
              'furniture_id': prepared['furniture_id'],
              'furniture_name': prepared['furniture_name'],
              'furniture_price': prepared['price'],
              'quantity': prepared['quantity'],
              'subtotal':
                  (prepared['price'] as double) * (prepared['quantity'] as int),
            })
            .select()
            .single();

        orderItems.add(orderItem);
      }

      if (!requiresProduction) {
        await _deductImmediateStock(stockDeductionQueue);
      }

      // Remove only selected items from cart after order creation
      // Note: This is handled in checkout screen to avoid duplicate logic
      // The checkout screen will remove selected items after successful order creation

      // Return order with items
      final order = await _supabase
          .from('orders')
          .select('*, order_items(*)')
          .eq('id', orderId)
          .single();

      await _createInitialShippingRecord(
        orderId: orderId,
        shippingAddress: shippingAddressWithMethod,
        shippingCost: shippingCost,
      );

      return order;
    } catch (e) {
      rethrow;
    }
  }

  Future<void> _createInitialShippingRecord({
    required String orderId,
    required Map<String, dynamic> shippingAddress,
    required double shippingCost,
  }) async {
    final shippingMethod =
        shippingAddress['delivery_method']?.toString() ?? 'standard';
    try {
      await _supabase.from('shipping').insert({
        'order_id': orderId,
        'shipping_method': shippingMethod,
        'shipping_address': shippingAddress,
        'shipping_cost': shippingCost,
        'status': 'pending',
      });
    } catch (e) {
      // Ignore unique violations in case the shipping record already exists
      final message = e.toString();
      if (!message.contains('duplicate') && !message.contains('Duplicate')) {
        rethrow;
      }
    }
  }

  Future<void> _deductImmediateStock(
    List<Map<String, dynamic>> items,
  ) async {
    if (items.isEmpty) return;
    for (final item in items) {
      final furnitureId = item['furniture_id'] as String;
      final quantity = item['quantity'] as int;
      final currentStock = item['current_stock'] as int;
      final newStock = currentStock - quantity;
      await _supabase
          .from('furniture')
          .update({
            'stock_quantity': newStock < 0 ? 0 : newStock,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', furnitureId);
    }
  }

  Future<void> _deductStockForOrder(String orderId) async {
    // ignore: avoid_print
    print('[OrderService] _deductStockForOrder -> calling RPC for order $orderId');
    try {
      await _supabase.rpc('deduct_furniture_stock', params: {'p_order_id': orderId});
      await _supabase
          .from('orders')
          .update({
            'stock_deducted': true,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', orderId);
      // ignore: avoid_print
      print('[OrderService] _deductStockForOrder -> RPC completed for order $orderId');
    } catch (e) {
      // ignore: avoid_print
      print('[OrderService] _deductStockForOrder -> RPC failed: $e');
      rethrow;
    }
  }

  // Create payment record
  Future<Map<String, dynamic>> createPayment({
    required String orderId,
    required double amount, // Amount to pay now (first payment or full payment)
    required String paymentMethod,
    required String paymentType, // 'full' or 'installment'
    int installmentMonths = 1,
    double? totalOrderAmount, // Total order amount for calculating installments
    String? referenceNumber,
    String? proofImageUrl,
    String? transactionId,
    String? paymentGateway,
    Map<String, dynamic>? paymentData,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final orderRecord = await _supabase
          .from('orders')
          .select('payment_status, total_amount, stock_deducted, requires_production')
          .eq('id', orderId)
          .single();

      final previousPaymentStatus = orderRecord['payment_status'] as String? ?? 'pending';
      final orderTotalAmount = (orderRecord['total_amount'] as num?)?.toDouble();
      final stockAlreadyDeducted = orderRecord['stock_deducted'] == true;

      // ignore: avoid_print
      print('[OrderService] createPayment -> orderId: $orderId | previousStatus: $previousPaymentStatus | amount: $amount | stockAlreadyDeducted: $stockAlreadyDeducted');

      // Set status to 'submitted' if proof image is provided, otherwise 'pending'
      final paymentStatus = proofImageUrl != null && proofImageUrl.isNotEmpty 
          ? 'submitted' 
          : 'pending';

      // Deduct stock when payment is submitted/paid and stock hasn't been deducted yet
      // Don't require previousPaymentStatus to be 'pending' - deduct whenever payment becomes submitted/paid
      final shouldDeductStock = (paymentStatus == 'submitted' || paymentStatus == 'paid') &&
          !stockAlreadyDeducted;

      if (shouldDeductStock) {
        // ignore: avoid_print
        print('[OrderService] createPayment -> triggering stock deduction for order $orderId (paymentStatus: $paymentStatus)');
        await _deductStockForOrder(orderId);
      } else {
        // ignore: avoid_print
        print('[OrderService] createPayment -> stock deduction skipped (paymentStatus: $paymentStatus, previousStatus: $previousPaymentStatus, stockAlreadyDeducted: $stockAlreadyDeducted)');
      }

      final effectiveTotalAmount = totalOrderAmount ?? orderTotalAmount ?? (amount * installmentMonths);
      
      final payment = await _supabase
          .from('payments')
          .insert({
            'order_id': orderId,
            'customer_id': currentUserId!,
            'amount': amount,
            'payment_method': paymentMethod,
            'payment_type': paymentType,
            'installment_months': installmentMonths,
            'total_installments': paymentType == 'installment' ? installmentMonths : 1,
            'installment_number': 1,
            'reference_number': referenceNumber,
            'proof_image_url': proofImageUrl,
            'payment_status': paymentStatus,
            'transaction_id': transactionId,
            'payment_gateway': paymentGateway,
            'payment_data': paymentData,
          })
          .select()
          .single();

      // If installment, create installment schedule
      if (paymentType == 'installment' && installmentMonths > 1) {
        // Use total order amount if provided, otherwise fall back to dividing payment amount
        // This ensures installments are calculated from the full order total, not just the first payment
        final installmentAmount = effectiveTotalAmount / installmentMonths;
        final today = DateTime.now();
        
        // Set first installment status to match payment status (submitted if proof provided, otherwise pending)
        final firstInstallmentStatus = paymentStatus;
        
        for (int i = 1; i <= installmentMonths; i++) {
          // First payment is now (index 0), subsequent payments start next month
          final dueDate = i == 1 
              ? today 
              : DateTime(today.year, today.month + (i - 1), today.day);
          
          await _supabase.from('payment_installments').insert({
            'payment_id': payment['id'],
            'order_id': orderId,
            'installment_number': i,
            'amount': installmentAmount,
            'due_date': dueDate.toIso8601String().split('T')[0],
            'status': i == 1 ? firstInstallmentStatus : 'pending', // First payment matches payment status
            'proof_image_url': i == 1 ? proofImageUrl : null, // First installment gets proof image
          });
        }
      }

      // Update order payment status to match payment status
      await _supabase
          .from('orders')
          .update({'payment_status': paymentStatus})
          .eq('id', orderId);

      return payment;
    } catch (e) {
      rethrow;
    }
  }

  // Get QR code for payment method
  Future<Map<String, dynamic>?> getPaymentQRCode(String paymentMethod) async {
    try {
      final qrCode = await _supabase
          .from('payment_qr_codes')
          .select()
          .eq('payment_method', paymentMethod.toLowerCase())
          .eq('is_active', true)
          .maybeSingle();

      return qrCode;
    } catch (e) {
      return null;
    }
  }

  // Update payment status
  Future<void> updatePaymentStatus({
    required String paymentId,
    required String status,
    String? transactionId,
  }) async {
    try {
      final paymentRecord = await _supabase
          .from('payments')
          .select('order_id, payment_status')
          .eq('id', paymentId)
          .single();

      final orderId = paymentRecord['order_id'] as String;

      // ignore: avoid_print
      print('[OrderService] updatePaymentStatus -> paymentId: $paymentId | newStatus: $status | orderId: $orderId');

      final updates = <String, dynamic>{
        'payment_status': status,
      };

      if (status == 'completed') {
        updates['paid_at'] = DateTime.now().toIso8601String();
      }

      if (transactionId != null) {
        updates['transaction_id'] = transactionId;
      }

      await _supabase
          .from('payments')
          .update(updates)
          .eq('id', paymentId);

      final orderRecord = await _supabase
          .from('orders')
          .select('payment_status, stock_deducted')
          .eq('id', orderId)
          .single();

      final currentOrderPaymentStatus = orderRecord['payment_status'] as String? ?? 'pending';
      final stockAlreadyDeducted = orderRecord['stock_deducted'] == true;
      
      // Deduct stock when payment status becomes 'submitted' or 'paid' and stock hasn't been deducted yet
      // Don't require previous status to be 'pending' - deduct whenever payment becomes submitted/paid
      final shouldDeductStock = (status == 'submitted' || status == 'paid' || status == 'completed') &&
          !stockAlreadyDeducted;

      if (shouldDeductStock) {
        // ignore: avoid_print
        print('[OrderService] updatePaymentStatus -> triggering stock deduction for order $orderId (status: $status, previousStatus: $currentOrderPaymentStatus)');
        await _deductStockForOrder(orderId);
      } else {
        // ignore: avoid_print
        print('[OrderService] updatePaymentStatus -> stock deduction skipped (status: $status, previousStatus: $currentOrderPaymentStatus, stockAlreadyDeducted: $stockAlreadyDeducted)');
      }

      await _supabase
          .from('orders')
          .update({'payment_status': status})
          .eq('id', orderId);
    } catch (e) {
      rethrow;
    }
  }

  // Get customer orders
  Future<List<Map<String, dynamic>>> getCustomerOrders() async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final orders = await _supabase
          .from('orders')
          .select('*, order_items(*), payments(*)')
          .eq('customer_id', currentUserId!)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(orders);
    } catch (e) {
      rethrow;
    }
  }

  // Get single order by ID with full details
  Future<Map<String, dynamic>?> getOrderById(String orderId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final order = await _supabase
          .from('orders')
          .select('*, order_items(*, furniture(*)), payments(*, payment_installments(*))')
          .eq('id', orderId)
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      return order;
    } catch (e) {
      rethrow;
    }
  }

  // Get payments for an order (with installments)
  Future<List<Map<String, dynamic>>> getOrderPayments(String orderId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final payments = await _supabase
          .from('payments')
          .select('*, payment_installments(*)')
          .eq('order_id', orderId)
          .eq('customer_id', currentUserId!)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(payments);
    } catch (e) {
      rethrow;
    }
  }

  // Get payment installments for an order
  Future<List<Map<String, dynamic>>> getPaymentInstallmentsByOrder(String orderId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final installments = await _supabase
          .from('payment_installments')
          .select()
          .eq('order_id', orderId)
          .order('installment_number', ascending: true);

      return List<Map<String, dynamic>>.from(installments);
    } catch (e) {
      rethrow;
    }
  }

  // Get payment installments by payment ID
  Future<List<Map<String, dynamic>>> getPaymentInstallmentsByPayment(String paymentId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final installments = await _supabase
          .from('payment_installments')
          .select('*')
          .eq('payment_id', paymentId)
          .order('installment_number', ascending: true);

      return List<Map<String, dynamic>>.from(installments);
    } catch (e) {
      rethrow;
    }
  }

  // Get delivery assignment with proof of delivery for an order
  Future<Map<String, dynamic>?> getDeliveryAssignment(String orderId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Verify the order belongs to the customer
      final order = await _supabase
          .from('orders')
          .select('id, customer_id')
          .eq('id', orderId)
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      if (order == null) {
        throw Exception('Order not found or access denied');
      }

      // Get delivery assignment for this order
      final assignment = await _supabase
          .from('delivery_assignments')
          .select('''
            *,
            users!delivery_assignments_driver_id_fkey(
              id,
              full_name,
              phone_number
            )
          ''')
          .eq('order_id', orderId)
          .maybeSingle();

      return assignment;
    } catch (e) {
      rethrow;
    }
  }

  // Mark order as complete (customer confirms delivery)
  Future<void> markOrderAsComplete(String orderId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Verify the order belongs to the customer and is in 'delivered' status
      final order = await _supabase
          .from('orders')
          .select('id, customer_id, status')
          .eq('id', orderId)
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      if (order == null) {
        throw Exception('Order not found or access denied');
      }

      final currentStatus = order['status'] as String?;
      if (currentStatus != 'delivered') {
        throw Exception('Order must be in "delivered" status before marking as complete');
      }

      // Update order status to 'completed'
      final now = DateTime.now().toIso8601String();
      await _supabase
          .from('orders')
          .update({
            'status': 'completed',
            'updated_at': now,
          })
          .eq('id', orderId)
          .eq('customer_id', currentUserId!);
      
      // Sync custom design status when order is completed
      await _customDesignSync.syncWhenOrderCompleted(orderId);
    } catch (e) {
      rethrow;
    }
  }
}

