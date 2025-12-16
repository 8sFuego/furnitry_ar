import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminPaymentService {
  final SupabaseClient _supabase = Supabase.instance.client;
  
  void _log(String message) => debugPrint('[AdminPaymentService] $message');

  // Get all payments with optional filters
  Future<List<Map<String, dynamic>>> getAllPayments({
    String? status,
    String? paymentMethod,
    DateTime? startDate,
    DateTime? endDate,
    String? searchQuery,
  }) async {
    try {
      _log('Loading payments - status: $status, method: $paymentMethod, search: $searchQuery');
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
            custom_designs!payments_custom_design_id_fkey(title, estimated_price, final_price),
            payment_installments(*)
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

      // Fetch all payments first (no server-side search filtering to avoid PostgREST issues)
      // All search filtering will be done client-side
      final payments = await query.order('created_at', ascending: false);
      List<Map<String, dynamic>> filteredPayments = List<Map<String, dynamic>>.from(payments);

      // Filter by search query on client side (handles all fields including joined ones)
      if (searchQuery != null && searchQuery.isNotEmpty) {
        final queryLower = searchQuery.toLowerCase();
        _log('Filtering ${filteredPayments.length} payments client-side with query: $queryLower');
        filteredPayments = filteredPayments.where((payment) {
          // Check transaction_id
          final transactionId = payment['transaction_id']?.toString().toLowerCase() ?? '';
          if (transactionId.contains(queryLower)) return true;
          
          // Check reference_number (if column exists)
          try {
            final referenceNumber = payment['reference_number']?.toString().toLowerCase() ?? '';
            if (referenceNumber.isNotEmpty && referenceNumber.contains(queryLower)) return true;
          } catch (e) {
            // Column might not exist, ignore
          }
          
          // Check payment_data JSONB for reference_number or other reference fields
          try {
            final paymentData = payment['payment_data'] as Map<String, dynamic>?;
            if (paymentData != null) {
              final refInData = paymentData['reference_number']?.toString().toLowerCase() ?? 
                               paymentData['referenceNumber']?.toString().toLowerCase() ??
                               paymentData['reference']?.toString().toLowerCase() ?? '';
              if (refInData.isNotEmpty && refInData.contains(queryLower)) return true;
      }
          } catch (e) {
            // Ignore JSONB parsing errors
          }
          
          // Check joined order fields
          try {
            final order = payment['orders'] as Map<String, dynamic>?;
            if (order != null) {
              final orderNumber = order['order_number']?.toString().toLowerCase() ?? '';
              if (orderNumber.contains(queryLower)) return true;
              
              // Check joined user fields
              final user = order['users'] as Map<String, dynamic>?;
              if (user != null) {
                final customerName = user['full_name']?.toString().toLowerCase() ?? '';
                final customerEmail = user['email']?.toString().toLowerCase() ?? '';
                if (customerName.contains(queryLower) || customerEmail.contains(queryLower)) {
                  return true;
                }
              }
            }
    } catch (e) {
            // Ignore errors accessing joined data
          }
          
          return false;
        }).toList();
        _log('Filtered to ${filteredPayments.length} payments');
      }

      _log('Loaded ${filteredPayments.length} payments (after filtering)');
      return filteredPayments;
    } catch (e, stackTrace) {
      _log('Error fetching payments: $e');
      _log('Stack trace: $stackTrace');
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
    } catch (e, stackTrace) {
      _log('Error fetching payment by ID: $e');
      _log('Stack trace: $stackTrace');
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

      _log('Created payment: ${payment['id']}');
      return payment;
    } catch (e, stackTrace) {
      _log('Error creating payment: $e');
      _log('Stack trace: $stackTrace');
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
            
            // ✅ NEW: If first installment is paid and order is approved, move to in_production
            if (installmentStatus == 'paid' && payment['order_id'] != null) {
              await _checkAndMoveToProduction(payment['order_id'] as String);
            }
          }
        }

        // If payment is paid, update order payment status
        if (mappedStatus == 'paid' &&
            payment['order_id'] != null &&
            payment['payment_type'] != 'installment') {
          await _markOrderAsFullyPaid(payment['order_id'] as String);
        }
        
        // ✅ NEW: If payment is paid and order is approved, move to in_production
        if (mappedStatus == 'paid' && payment['order_id'] != null) {
          await _checkAndMoveToProduction(payment['order_id'] as String);
        }
      }
      _log('Updated payment: $paymentId');
    } catch (e, stackTrace) {
      _log('Error updating payment: $e');
      _log('Stack trace: $stackTrace');
      throw Exception('Failed to update payment: $e');
    }
  }

  // Update payment status (simplified method)
  Future<void> updatePaymentStatus(String paymentId, String status) async {
    try {
      _log('Updating payment status - paymentId: $paymentId, status: $status');
      // Map 'verified' and 'completed' to 'paid' (database constraint only allows: pending, submitted, paid, failed, refunded)
      String mappedStatus = status;
      if (status == 'verified' || status == 'completed') {
        mappedStatus = 'paid';
      }
      await updatePayment(paymentId, paymentStatus: mappedStatus);
      _log('Payment status updated successfully');
    } catch (e, stackTrace) {
      _log('Error updating payment status: $e');
      _log('Stack trace: $stackTrace');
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

      // ✅ NEW: If first installment is paid and order is approved, move to in_production
      if (installmentStatus == 'paid' && installment['order_id'] != null) {
        // Check if this is the first installment
        final installmentDetails = await _supabase
            .from('payment_installments')
            .select('installment_number')
            .eq('id', installmentId)
            .maybeSingle();
        
        if (installmentDetails != null) {
          final instNumber = installmentDetails['installment_number'] as int?;
          if (instNumber == 1) {
            await _checkAndMoveToProduction(installment['order_id'] as String);
          }
        }
      }

      // Get all installments for this payment
      final allInstallments = await _supabase
          .from('payment_installments')
          .select('status')
          .eq('payment_id', installment['payment_id']);

      final allPaid = allInstallments.every((inst) => inst['status'] == 'paid');
      
      // Update main payment status based on installment statuses
      String? newPaymentStatus;
      if (allPaid) {
        newPaymentStatus = 'paid';
      } else {
        // Check if any installment is failed/overdue
        final hasFailed = allInstallments.any((inst) => 
          inst['status'] == 'overdue' || inst['status'] == 'cancelled'
        );
        if (hasFailed) {
          // Don't automatically set to failed, keep current status unless all are failed
          final allFailed = allInstallments.every((inst) => 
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

  // Verify all pending installments for a payment
  Future<void> verifyAllPendingInstallments(String paymentId) async {
    try {
      _log('Verifying all pending installments for payment: $paymentId');
      
      // Get all pending installments for this payment
      final pendingInstallments = await _supabase
          .from('payment_installments')
          .select('id, order_id')
          .eq('payment_id', paymentId)
          .inFilter('status', ['pending', 'overdue']);

      if (pendingInstallments.isEmpty) {
        _log('No pending installments found');
        return;
      }

      _log('Found ${pendingInstallments.length} pending installments to verify');

      final now = DateTime.now().toIso8601String();
      
      // Get first installment to find order_id
      final firstInstallment = pendingInstallments[0];
      final orderId = firstInstallment['order_id'];

      // Update all pending installments to paid
      await _supabase
          .from('payment_installments')
          .update({
            'status': 'paid',
            'paid_at': now,
            'updated_at': now,
          })
          .eq('payment_id', paymentId)
          .inFilter('status', ['pending', 'overdue']);

      _log('Updated all pending installments to paid');

      // Get all installments for this payment to check if all are paid
      final allInstallments = await _supabase
          .from('payment_installments')
          .select('status')
          .eq('payment_id', paymentId);

      final allPaid = (allInstallments as List).every((inst) => inst['status'] == 'paid');
      
      // Update main payment status if all installments are paid
      if (allPaid) {
        await _supabase
            .from('payments')
            .update({
              'payment_status': 'paid',
              'paid_at': now,
              'updated_at': now,
            })
            .eq('id', paymentId);

        // Update order payment status
        await _supabase
            .from('orders')
            .update({
              'payment_status': 'paid',
              'updated_at': now,
            })
            .eq('id', orderId);

        _log('All installments paid - updated payment and order status to paid');
      }
    } catch (e, stackTrace) {
      _log('Error verifying all pending installments: $e');
      _log('Stack trace: $stackTrace');
      throw Exception('Failed to verify all pending installments: $e');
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
      // Select all payments with installments
      final allPayments = await _supabase
          .from('payments')
          .select('*, payment_installments(*), orders(total_amount)');

      final payments = List<Map<String, dynamic>>.from(allPayments);

      double totalAmount = 0;
      double verifiedAmount = 0;
      double pendingAmount = 0;

      for (var payment in payments) {
        final paymentType = payment['payment_type'] as String?;
        final paymentStatus = payment['payment_status'] as String?;
        
        if (paymentType == 'installment') {
          // For installment payments, use order total amount for total_amount
          final orderTotal = (payment['orders']?['total_amount'] as num?)?.toDouble() ?? 0;
          if (orderTotal > 0) {
            totalAmount += orderTotal;
          } else {
            // Fallback: sum all installments if order total not available
            final installments = payment['payment_installments'] as List?;
            if (installments != null) {
              double installmentTotal = 0;
              for (var inst in installments) {
                installmentTotal += (inst['amount'] as num?)?.toDouble() ?? 0;
              }
              totalAmount += installmentTotal;
            }
          }
          
          // For verified installment payments, count all paid installments
          if (paymentStatus == 'completed' || paymentStatus == 'verified' || paymentStatus == 'paid') {
            // Count all paid installments for this payment
            final installments = payment['payment_installments'] as List?;
            if (installments != null) {
              double paidAmount = 0;
              for (var inst in installments) {
                if (inst['status'] == 'paid') {
                  paidAmount += (inst['amount'] as num?)?.toDouble() ?? 0;
                }
              }
              verifiedAmount += paidAmount;
            }
          } else if (paymentStatus == 'pending' || paymentStatus == 'submitted' || paymentStatus == 'processing') {
            // Count pending installments
            final installments = payment['payment_installments'] as List?;
            if (installments != null) {
              double pendingInstAmount = 0;
              for (var inst in installments) {
                final instStatus = inst['status'] as String?;
                if (instStatus == 'pending' || instStatus == 'overdue' || instStatus == 'submitted') {
                  pendingInstAmount += (inst['amount'] as num?)?.toDouble() ?? 0;
                }
              }
              pendingAmount += pendingInstAmount;
            }
          }
        } else {
          // For full payments, use payment amount
          final amount = (payment['amount'] as num?)?.toDouble() ?? 0;
          totalAmount += amount;

          if (paymentStatus == 'completed' || paymentStatus == 'verified' || paymentStatus == 'paid') {
            verifiedAmount += amount;
          } else if (paymentStatus == 'pending' || paymentStatus == 'submitted' || paymentStatus == 'processing') {
            pendingAmount += amount;
          }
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

  // ✅ NEW: Check if order should move to in_production when payment is verified
  Future<void> _checkAndMoveToProduction(String orderId) async {
    try {
      _log('Checking if order $orderId should move to in_production');
      
      // Get order details
      final order = await _supabase
          .from('orders')
          .select('status, order_type, custom_design_id, requires_production, requires_customization')
          .eq('id', orderId)
          .maybeSingle();

      if (order == null) {
        _log('Order not found: $orderId');
        return;
      }

      final orderStatus = order['status'] as String?;
      final orderType = order['order_type'] as String?;
      final requiresProduction = order['requires_production'] == true;
      final isCustomDesign = orderType == 'custom_design';

      // Only move to production if:
      // 1. Order is a custom design OR requires production
      // 2. Order status is 'waiting_for_production' (already approved by admin)
      // 3. Payment is now paid
      if ((isCustomDesign || requiresProduction) && 
          orderStatus == 'waiting_for_production') {
        _log('Moving order $orderId to in_production (payment verified)');
        
        final now = DateTime.now().toIso8601String();
        
        // Update order status to in_production
        await _supabase
            .from('orders')
            .update({
              'status': 'in_production',
              'production_status': 'in_progress',
              'updated_at': now,
            })
            .eq('id', orderId);

        // Update workflow status to in_production if workflow records exist
        await _supabase
            .from('order_item_workflow')
            .update({
              'status': 'in_production',
              'production_started_at': now,
              'updated_at': now,
            })
            .eq('order_id', orderId)
            .eq('status', 'approved');

        // Sync custom design status if it's a custom design order
        if (isCustomDesign) {
          final customDesignId = order['custom_design_id'] as String?;
          if (customDesignId != null) {
            await _supabase
                .from('custom_designs')
                .update({
                  'status': 'in_production',
                  'updated_at': now,
                })
                .eq('id', customDesignId);
            _log('Updated custom design $customDesignId status to in_production');
          }
        }

        _log('Successfully moved order $orderId to in_production');
      } else {
        _log('Order $orderId does not meet criteria for auto-production (status: $orderStatus, requiresProduction: $requiresProduction, isCustomDesign: $isCustomDesign)');
      }
    } catch (e, stackTrace) {
      _log('Error checking/moving order to production: $e');
      _log('Stack trace: $stackTrace');
      // Don't throw - this is a side effect, shouldn't break payment update
    }
  }
}

