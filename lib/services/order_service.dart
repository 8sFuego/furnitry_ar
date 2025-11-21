import 'package:supabase_flutter/supabase_flutter.dart';

class OrderService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user ID
  String? get currentUserId => _supabase.auth.currentUser?.id;

  // Create order from cart
  Future<Map<String, dynamic>> createOrder({
    required Map<String, dynamic> shippingAddress,
    Map<String, dynamic>? billingAddress,
    required double subtotal,
    double tax = 0.0,
    double shippingCost = 0.0,
    String? notes,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Get cart with items
      final cartResponse = await _supabase
          .from('cart')
          .select('id, cart_items(*, furniture(*))')
          .eq('customer_id', currentUserId!)
          .single();

      final cartItems = cartResponse['cart_items'] as List;
      if (cartItems.isEmpty) {
        throw Exception('Cart is empty');
      }

      // Calculate totals
      final totalAmount = subtotal + tax + shippingCost;

      // Create order
      final orderResponse = await _supabase
          .from('orders')
          .insert({
            'customer_id': currentUserId!,
            'status': 'pending',
            'subtotal': subtotal,
            'tax': tax,
            'shipping_cost': shippingCost,
            'total_amount': totalAmount,
            'shipping_address': shippingAddress,
            'billing_address': billingAddress ?? shippingAddress,
            'payment_status': 'pending',
            'notes': notes,
          })
          .select()
          .single();

      final orderId = orderResponse['id'] as String;

      // Create order items
      final orderItems = [];
      for (var cartItem in cartItems) {
        final furniture = cartItem['furniture'] as Map<String, dynamic>;
        final price = (furniture['price'] as num?)?.toDouble() ?? 0.0;
        final quantity = cartItem['quantity'] as int? ?? 1;

        final orderItem = await _supabase
            .from('order_items')
            .insert({
              'order_id': orderId,
              'furniture_id': furniture['id'],
              'furniture_name': furniture['name'] ?? 'Unknown',
              'furniture_price': price,
              'quantity': quantity,
              'subtotal': price * quantity,
            })
            .select()
            .single();

        orderItems.add(orderItem);
      }

      // Clear cart after order creation
      await _supabase
          .from('cart_items')
          .delete()
          .eq('cart_id', cartResponse['id']);

      // Return order with items
      final order = await _supabase
          .from('orders')
          .select('*, order_items(*)')
          .eq('id', orderId)
          .single();

      return order;
    } catch (e) {
      rethrow;
    }
  }

  // Create payment record
  Future<Map<String, dynamic>> createPayment({
    required String orderId,
    required double amount,
    required String paymentMethod,
    required String paymentType, // 'full' or 'installment'
    int installmentMonths = 1,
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
            'payment_status': 'pending',
            'transaction_id': transactionId,
            'payment_gateway': paymentGateway,
            'payment_data': paymentData,
          })
          .select()
          .single();

      // If installment, create installment schedule
      if (paymentType == 'installment' && installmentMonths > 1) {
        final installmentAmount = amount / installmentMonths;
        final today = DateTime.now();
        
        for (int i = 1; i <= installmentMonths; i++) {
          final dueDate = DateTime(today.year, today.month + i, today.day);
          
          await _supabase.from('payment_installments').insert({
            'payment_id': payment['id'],
            'order_id': orderId,
            'installment_number': i,
            'amount': installmentAmount,
            'due_date': dueDate.toIso8601String().split('T')[0],
            'status': i == 1 ? 'pending' : 'pending', // First payment is pending
          });
        }
      }

      // Update order payment status
      await _supabase
          .from('orders')
          .update({'payment_status': 'pending'})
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

      // Update order payment status
      final payment = await _supabase
          .from('payments')
          .select('order_id')
          .eq('id', paymentId)
          .single();

      await _supabase
          .from('orders')
          .update({'payment_status': status})
          .eq('id', payment['order_id']);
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
}

