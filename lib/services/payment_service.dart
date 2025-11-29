import 'package:supabase_flutter/supabase_flutter.dart';

class PaymentService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user ID
  String? get currentUserId => _supabase.auth.currentUser?.id;

  // Get all payments for current customer
  Future<List<Map<String, dynamic>>> getCustomerPayments() async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final response = await _supabase
          .from('payments')
          .select('*, orders(order_number, status, total_amount)')
          .eq('customer_id', currentUserId!)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      rethrow;
    }
  }

  // Get payment by ID
  Future<Map<String, dynamic>?> getPaymentById(String paymentId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final response = await _supabase
          .from('payments')
          .select('*, orders(*), payment_installments(*)')
          .eq('id', paymentId)
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      return response;
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> payRemainingBalance({
    required String paymentId,
    required String paymentMethod,
    required String referenceNumber,
    required String proofImageUrl,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final payment = await _supabase
          .from('payments')
          .select('*, payment_installments(*)')
          .eq('id', paymentId)
          .eq('customer_id', currentUserId!)
          .single();

      final paymentType = payment['payment_type'] as String?;
      if (paymentType != 'installment') {
        throw Exception('Only installment payments can pay remaining balance');
      }

      final orderId = payment['order_id'] as String?;
      if (orderId == null) {
        throw Exception('Payment is not linked to an order');
      }

      final installments = List<Map<String, dynamic>>.from(payment['payment_installments'] ?? []);
      final unpaidInstallments = installments.where((inst) {
        final status = (inst['status'] as String?)?.toLowerCase() ?? '';
        return status != 'submitted' && status != 'paid' && status != 'completed';
      }).toList();

      if (unpaidInstallments.isEmpty) {
        throw Exception('All installments have already been submitted');
      }

      double remainingBalance = 0;
      for (final inst in unpaidInstallments) {
        remainingBalance += (inst['amount'] as num?)?.toDouble() ?? 0;
      }

      if (remainingBalance <= 0) {
        throw Exception('No remaining balance to pay');
      }

      final remainingPayment = await _supabase
          .from('payments')
          .insert({
            'order_id': orderId,
            'customer_id': currentUserId!,
            'amount': remainingBalance,
            'payment_method': paymentMethod,
            'payment_type': 'full',
            'installment_months': 1,
            'total_installments': 1,
            'installment_number': 1,
            'payment_status': 'submitted',
            'reference_number': referenceNumber,
            'proof_image_url': proofImageUrl,
          })
          .select()
          .single();

      for (final inst in unpaidInstallments) {
        await _supabase
            .from('payment_installments')
            .update({
              'status': 'submitted',
              'proof_image_url': proofImageUrl,
              'paid_at': DateTime.now().toIso8601String(),
            })
            .eq('id', inst['id']);
      }

      await _supabase
          .from('orders')
          .update({'payment_status': 'submitted'})
          .eq('id', orderId);

      return remainingPayment;
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> payIndividualInstallment({
    required String paymentId,
    required String installmentId,
    required String paymentMethod,
    required String referenceNumber,
    required String proofImageUrl,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final payment = await _supabase
          .from('payments')
          .select('*, payment_installments(*)')
          .eq('id', paymentId)
          .eq('customer_id', currentUserId!)
          .single();

      final paymentType = payment['payment_type'] as String?;
      if (paymentType != 'installment') {
        throw Exception('Only installment payments can pay individual installments');
      }

      final orderId = payment['order_id'] as String?;
      if (orderId == null) {
        throw Exception('Payment is not linked to an order');
      }

      final installments = List<Map<String, dynamic>>.from(payment['payment_installments'] ?? []);
      final installment = installments.firstWhere(
        (inst) => inst['id'] == installmentId,
        orElse: () => throw Exception('Installment not found'),
      );

      final status = (installment['status'] as String?)?.toLowerCase() ?? '';
      if (status == 'submitted' || status == 'paid' || status == 'completed') {
        throw Exception('This installment has already been paid');
      }

      final installmentAmount = (installment['amount'] as num?)?.toDouble() ?? 0;
      if (installmentAmount <= 0) {
        throw Exception('Invalid installment amount');
      }

      // Create a new payment record for this installment
      final installmentPayment = await _supabase
          .from('payments')
          .insert({
            'order_id': orderId,
            'customer_id': currentUserId!,
            'amount': installmentAmount,
            'payment_method': paymentMethod,
            'payment_type': 'full',
            'installment_months': 1,
            'total_installments': 1,
            'installment_number': 1,
            'payment_status': 'submitted',
            'reference_number': referenceNumber,
            'proof_image_url': proofImageUrl,
          })
          .select()
          .single();

      // Update the installment status to submitted
      await _supabase
          .from('payment_installments')
          .update({
            'status': 'submitted',
            'reference_number': referenceNumber,
            'proof_image_url': proofImageUrl,
            'paid_at': DateTime.now().toIso8601String(),
          })
          .eq('id', installmentId);

      // Check if all installments are now paid
      final updatedPayment = await _supabase
          .from('payments')
          .select('*, payment_installments(*)')
          .eq('id', paymentId)
          .single();

      final allInstallments = List<Map<String, dynamic>>.from(updatedPayment['payment_installments'] ?? []);
      final allPaid = allInstallments.every((inst) {
        final instStatus = (inst['status'] as String?)?.toLowerCase() ?? '';
        return instStatus == 'submitted' || instStatus == 'paid' || instStatus == 'completed';
      });

      if (allPaid) {
        await _supabase
            .from('orders')
            .update({'payment_status': 'submitted'})
            .eq('id', orderId);
      }

      return installmentPayment;
    } catch (e) {
      rethrow;
    }
  }
}

