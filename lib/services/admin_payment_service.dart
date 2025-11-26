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
            orders!payments_order_id_fkey(
              order_number, 
              total_amount, 
              customer_id,
              users!orders_customer_id_fkey(full_name, email)
            ),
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

  // Get payment by ID with installments
  Future<Map<String, dynamic>?> getPaymentById(String paymentId) async {
    try {
      final payment = await _supabase
          .from('payments')
          .select('''
            *,
            orders!payments_order_id_fkey(
              *,
              users!orders_customer_id_fkey(*)
            ),
            payment_installments(*)
          ''')
          .eq('id', paymentId)
          .maybeSingle();

      // If customer info is missing from join, try to fetch it directly from users table
      if (payment != null && payment['customer_id'] != null) {
        final order = payment['orders'];
        if (order != null && order['users'] == null) {
          try {
            // Get from users table
            final user = await _supabase
                .from('users')
                .select('full_name, email')
                .eq('id', payment['customer_id'])
                .maybeSingle();
            
            if (user != null) {
              order['users'] = user;
            }
          } catch (e) {
            // Ignore errors
          }
        }
      }

      return payment;
    } catch (e) {
      throw Exception('Failed to fetch payment: $e');
    }
  }

  // Create a new payment
  Future<Map<String, dynamic>> createPayment({
    required String orderId,
    required String customerId,
    required double amount,
    required String paymentMethod,
    String? paymentStatus,
    String? transactionId,
    String? paymentGateway,
    Map<String, dynamic>? paymentData,
    String? referenceNumber,
  }) async {
    try {
      final payment = await _supabase
          .from('payments')
          .insert({
            'order_id': orderId,
            'customer_id': customerId,
            'amount': amount,
            'payment_method': paymentMethod,
            'payment_status': paymentStatus ?? 'pending',
            'transaction_id': transactionId,
            'payment_gateway': paymentGateway,
            'payment_data': paymentData,
            'reference_number': referenceNumber,
            'created_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          })
          .select()
          .single();

      // Map 'verified' and 'completed' to 'paid' (database constraint only allows: pending, submitted, paid, failed, refunded)
      String? mappedStatus = paymentStatus;
      if (paymentStatus == 'verified' || paymentStatus == 'completed') {
        mappedStatus = 'paid';
      }

      // If payment status is paid, update order payment status
      if (mappedStatus == 'paid') {
        await _supabase
            .from('orders')
            .update({
              'payment_status': 'paid',
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', orderId);
      }

      return payment;
    } catch (e) {
      throw Exception('Failed to create payment: $e');
    }
  }

  // Update payment (full update)
  Future<void> updatePayment(
    String paymentId, {
    String? paymentStatus,
    String? paymentMethod,
    double? amount,
    String? transactionId,
    String? paymentGateway,
    Map<String, dynamic>? paymentData,
    String? referenceNumber,
  }) async {
    try {
      final updateData = <String, dynamic>{
        'updated_at': DateTime.now().toIso8601String(),
      };

      if (paymentStatus != null) updateData['payment_status'] = paymentStatus;
      if (paymentMethod != null) updateData['payment_method'] = paymentMethod;
      if (amount != null) updateData['amount'] = amount;
      if (transactionId != null) updateData['transaction_id'] = transactionId;
      if (paymentGateway != null) updateData['payment_gateway'] = paymentGateway;
      if (paymentData != null) updateData['payment_data'] = paymentData;
      if (referenceNumber != null) updateData['reference_number'] = referenceNumber;

      // Map 'verified' and 'completed' to 'paid' (database constraint only allows: pending, submitted, paid, failed, refunded)
      String? mappedStatus = paymentStatus;
      if (paymentStatus == 'verified' || paymentStatus == 'completed') {
        mappedStatus = 'paid';
        updateData['payment_status'] = 'paid';
      }

      // Set paid_at if status is paid
      if (mappedStatus == 'paid') {
        updateData['paid_at'] = DateTime.now().toIso8601String();
      }

      await _supabase
          .from('payments')
          .update(updateData)
          .eq('id', paymentId);

      // Get payment details to check if it's an installment payment
      final payment = await getPaymentById(paymentId);
      
      if (payment != null) {
        // If this is an installment payment, update the first installment status
        if (payment['payment_type'] == 'installment' && payment['payment_installments'] != null) {
          final installments = payment['payment_installments'] as List;
          if (installments.isNotEmpty) {
            // Find the first installment (installment_number == 1)
            final firstInstallment = installments.firstWhere(
              (inst) => inst['installment_number'] == 1,
              orElse: () => installments.first,
            );

            // Map payment status to installment status
            String installmentStatus = 'pending';
            if (mappedStatus == 'paid') {
              installmentStatus = 'paid';
            } else if (mappedStatus == 'failed') {
              installmentStatus = 'overdue';
            } else if (mappedStatus == 'submitted') {
              installmentStatus = 'submitted';
            }

            // Update first installment status
            final installmentUpdateData = <String, dynamic>{
              'status': installmentStatus,
              'updated_at': DateTime.now().toIso8601String(),
            };

            if (installmentStatus == 'paid') {
              installmentUpdateData['paid_at'] = DateTime.now().toIso8601String();
            }

            await _supabase
                .from('payment_installments')
                .update(installmentUpdateData)
                .eq('id', firstInstallment['id']);

            // Check if all installments are now paid
            final allInstallments = await _supabase
                .from('payment_installments')
                .select('status')
                .eq('payment_id', paymentId);

            final allPaid = (allInstallments as List).every((inst) => inst['status'] == 'paid');
            
            // If all installments are paid, ensure payment status is 'paid'
            if (allPaid && mappedStatus != 'paid') {
              await _supabase
                  .from('payments')
                  .update({
                    'payment_status': 'paid',
                    'paid_at': DateTime.now().toIso8601String(),
                    'updated_at': DateTime.now().toIso8601String(),
                  })
                  .eq('id', paymentId);
              mappedStatus = 'paid';
            }
          }
        }

        // If payment is paid, update order payment status
        if (mappedStatus == 'paid' &&
            payment['order_id'] != null &&
            payment['payment_type'] != 'installment') {
          await _markOrderAsFullyPaid(payment['order_id'] as String);
        }
      }
    } catch (e) {
      throw Exception('Failed to update payment: $e');
    }
  }

  // Update payment status (simplified method)
  Future<void> updatePaymentStatus(String paymentId, String status) async {
    try {
      // Map 'verified' and 'completed' to 'paid' (database constraint only allows: pending, submitted, paid, failed, refunded)
      String mappedStatus = status;
      if (status == 'verified' || status == 'completed') {
        mappedStatus = 'paid';
      }
      await updatePayment(paymentId, paymentStatus: mappedStatus);
    } catch (e) {
      throw Exception('Failed to update payment status: $e');
    }
  }

  // Update installment status
  Future<void> updateInstallmentStatus(String installmentId, String status) async {
    try {
      // Map payment status to installment status
      String installmentStatus = status;
      if (status == 'verified' || status == 'completed' || status == 'paid') {
        installmentStatus = 'paid';
      } else if (status == 'failed') {
        installmentStatus = 'overdue';
      } else {
        installmentStatus = 'pending';
      }

      final updateData = <String, dynamic>{
        'status': installmentStatus,
        'updated_at': DateTime.now().toIso8601String(),
      };

      if (installmentStatus == 'paid') {
        updateData['paid_at'] = DateTime.now().toIso8601String();
      }

      // Get installment info first
      final installment = await _supabase
          .from('payment_installments')
          .select('payment_id, order_id')
          .eq('id', installmentId)
          .maybeSingle();

      if (installment == null) {
        throw Exception('Installment not found');
      }

      await _supabase
          .from('payment_installments')
          .update(updateData)
          .eq('id', installmentId);

      // Get all installments for this payment
      final allInstallments = await _supabase
          .from('payment_installments')
          .select('status')
          .eq('payment_id', installment['payment_id']);

      final allPaid = (allInstallments as List).every((inst) => inst['status'] == 'paid');
      
      // Update main payment status based on installment statuses
      String? newPaymentStatus;
      if (allPaid) {
        newPaymentStatus = 'paid';
      } else {
        // Check if any installment is failed/overdue
        final hasFailed = (allInstallments as List).any((inst) => 
          inst['status'] == 'overdue' || inst['status'] == 'cancelled'
        );
        if (hasFailed) {
          // Don't automatically set to failed, keep current status unless all are failed
          final allFailed = (allInstallments as List).every((inst) => 
            inst['status'] == 'overdue' || inst['status'] == 'cancelled'
          );
          if (allFailed) {
            newPaymentStatus = 'failed';
          }
        }
      }

      if (newPaymentStatus != null) {
        final paymentUpdateData = <String, dynamic>{
          'payment_status': newPaymentStatus,
          'updated_at': DateTime.now().toIso8601String(),
        };

        if (newPaymentStatus == 'paid') {
          paymentUpdateData['paid_at'] = DateTime.now().toIso8601String();
        }

        // Update main payment status
        await _supabase
            .from('payments')
            .update(paymentUpdateData)
            .eq('id', installment['payment_id']);

        // Update order payment status
        await _supabase
            .from('orders')
            .update({
              'payment_status': newPaymentStatus == 'paid' ? 'paid' : 'pending',
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', installment['order_id']);
      }
    } catch (e) {
      throw Exception('Failed to update installment status: $e');
    }
  }

  // Delete payment
  Future<void> deletePayment(String paymentId) async {
    try {
      await _supabase
          .from('payments')
          .delete()
          .eq('id', paymentId);
    } catch (e) {
      throw Exception('Failed to delete payment: $e');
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
        if (paymentStatus == 'completed' || paymentStatus == 'verified' || paymentStatus == 'paid') {
          verifiedAmount += amount;
        } else if (paymentStatus == 'pending' || paymentStatus == 'submitted' || paymentStatus == 'processing') {
          pendingAmount += amount;
        }
      }

      final stats = {
        'total': payments.length,
        'verified': payments.where((p) => 
          p['payment_status'] == 'completed' || 
          p['payment_status'] == 'verified' || 
          p['payment_status'] == 'paid'
        ).length,
        'pending': payments.where((p) => 
          p['payment_status'] == 'pending' || 
          p['payment_status'] == 'submitted' || 
          p['payment_status'] == 'processing'
        ).length,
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

  Future<void> _markOrderAsFullyPaid(String orderId) async {
    final now = DateTime.now().toIso8601String();

    await _supabase
        .from('payment_installments')
        .update({
          'status': 'paid',
          'paid_at': now,
          'updated_at': now,
        })
        .eq('order_id', orderId)
        .neq('status', 'paid');

    await _supabase
        .from('payments')
        .update({
          'payment_status': 'paid',
          'paid_at': now,
          'updated_at': now,
        })
        .eq('order_id', orderId)
        .neq('payment_status', 'paid');

    await _supabase
        .from('orders')
        .update({
          'payment_status': 'paid',
          'updated_at': now,
        })
        .eq('id', orderId);
  }
}

