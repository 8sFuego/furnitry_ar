import 'package:supabase_flutter/supabase_flutter.dart';

class AdminPaymentService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get all payments with optional filters
  Future<List<Map<String, dynamic>>> getAllPayments({
    String? status,
    String? paymentMethod,
    DateTime? startDate,
    DateTime? endDate,
    String? searchQuery,
  }) async {
    try {
      var query = _supabase
          .from('payments')
          .select('''
            *,
            orders!payments_order_id_fkey(order_number, total_amount, users!orders_customer_id_fkey(full_name, email)),
            custom_designs!payments_custom_design_id_fkey(title, estimated_price, final_price)
          ''');

      if (status != null) {
        query = query.eq('payment_status', status);
      }

      if (paymentMethod != null) {
        query = query.eq('payment_method', paymentMethod);
      }

      if (startDate != null) {
        query = query.gte('created_at', startDate.toIso8601String());
      }

      if (endDate != null) {
        query = query.lte('created_at', endDate.toIso8601String());
      }

      if (searchQuery != null && searchQuery.isNotEmpty) {
        // Search in order number, customer name, email, reference number, or transaction ID
        query = query.or(
          'reference_number.ilike.%$searchQuery%,transaction_id.ilike.%$searchQuery%,orders.order_number.ilike.%$searchQuery%,orders.users.full_name.ilike.%$searchQuery%,orders.users.email.ilike.%$searchQuery%',
        );
      }

      final payments = await query.order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(payments);
    } catch (e) {
      throw Exception('Failed to fetch payments: $e');
    }
  }

  // Get payment by ID
  Future<Map<String, dynamic>?> getPaymentById(String paymentId) async {
    try {
      final payment = await _supabase
          .from('payments')
          .select('''
            *,
            orders!payments_order_id_fkey(*, users!orders_customer_id_fkey(*)),
            payment_installments(*)
          ''')
          .eq('id', paymentId)
          .maybeSingle();

      return payment;
    } catch (e) {
      throw Exception('Failed to fetch payment: $e');
    }
  }

  // Update payment status
  Future<void> updatePaymentStatus(String paymentId, String status) async {
    try {
      await _supabase
          .from('payments')
          .update({
            'payment_status': status,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', paymentId);

      // If payment is verified, update order payment status
      if (status == 'verified') {
        final payment = await getPaymentById(paymentId);
        if (payment != null && payment['order_id'] != null) {
          await _supabase
              .from('orders')
              .update({
                'payment_status': 'paid',
                'updated_at': DateTime.now().toIso8601String(),
              })
              .eq('id', payment['order_id']);
        }
      }
    } catch (e) {
      throw Exception('Failed to update payment status: $e');
    }
  }

  // Get payment statistics
  Future<Map<String, dynamic>> getPaymentStats() async {
    try {
      // Select all columns (payment_type will be null if column doesn't exist)
      final allPayments = await _supabase
          .from('payments')
          .select('*');

      final payments = List<Map<String, dynamic>>.from(allPayments);

      double totalAmount = 0;
      double verifiedAmount = 0;
      double pendingAmount = 0;

      for (var payment in payments) {
        final amount = (payment['amount'] as num?)?.toDouble() ?? 0;
        totalAmount += amount;

        final paymentStatus = payment['payment_status'] as String?;
        if (paymentStatus == 'completed' || paymentStatus == 'verified') {
          verifiedAmount += amount;
        } else if (paymentStatus == 'pending') {
          pendingAmount += amount;
        }
      }

      final stats = {
        'total': payments.length,
        'verified': payments.where((p) => 
          p['payment_status'] == 'completed' || p['payment_status'] == 'verified'
        ).length,
        'pending': payments.where((p) => p['payment_status'] == 'pending').length,
        'processing': payments.where((p) => p['payment_status'] == 'processing').length,
        'failed': payments.where((p) => p['payment_status'] == 'failed').length,
        'refunded': payments.where((p) => p['payment_status'] == 'refunded').length,
        'total_amount': totalAmount,
        'verified_amount': verifiedAmount,
        'pending_amount': pendingAmount,
        'full_payment': payments.where((p) {
          final type = p['payment_type'] as String?;
          return type == null || type == 'full';
        }).length,
        'installment': payments.where((p) => (p['payment_type'] as String?) == 'installment').length,
        'gcash': payments.where((p) => (p['payment_method'] as String?) == 'gcash').length,
        'maya': payments.where((p) => (p['payment_method'] as String?) == 'maya').length,
      };

      return stats;
    } catch (e) {
      throw Exception('Failed to fetch payment stats: $e');
    }
  }
}

