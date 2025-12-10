import 'package:supabase_flutter/supabase_flutter.dart';

class CustomDesignService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user ID
  String? get currentUserId => _supabase.auth.currentUser?.id;

  // Submit a custom furniture design
  Future<Map<String, dynamic>> submitCustomDesign({
    required String title,
    String? description,
    List<String>? designFileUrls,
    Map<String, dynamic>? specifications,
    double? estimatedPrice,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final designData = <String, dynamic>{
        'customer_id': currentUserId!,
        'title': title,
        'description': description,
        'design_files': designFileUrls,
        'specifications': specifications,
        'status': 'pending',
      };
      
      // Add estimated price if provided
      if (estimatedPrice != null && estimatedPrice > 0) {
        designData['estimated_price'] = estimatedPrice;
      }

      final design = await _supabase
          .from('custom_designs')
          .insert(designData)
          .select()
          .single();

      return design;
    } catch (e) {
      rethrow;
    }
  }

  // Get all custom designs for the current user
  Future<List<Map<String, dynamic>>> getUserCustomDesigns() async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final designs = await _supabase
          .from('custom_designs')
          .select()
          .eq('customer_id', currentUserId!)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(designs);
    } catch (e) {
      rethrow;
    }
  }

  // Get a single custom design by ID
  Future<Map<String, dynamic>?> getCustomDesignById(String designId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final design = await _supabase
          .from('custom_designs')
          .select()
          .eq('id', designId)
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      return design;
    } catch (e) {
      rethrow;
    }
  }

  // Update a custom design (only if status is pending or rejected)
  Future<void> updateCustomDesign({
    required String designId,
    String? title,
    String? description,
    List<String>? designFileUrls,
    Map<String, dynamic>? specifications,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Check if design exists and can be updated
      final currentDesign = await _supabase
          .from('custom_designs')
          .select('status')
          .eq('id', designId)
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      if (currentDesign == null) {
        throw Exception('Design not found');
      }

      final status = currentDesign['status'] as String?;
      if (status != 'pending' && status != 'rejected') {
        throw Exception('Only pending or rejected designs can be updated');
      }

      final updateData = <String, dynamic>{};
      if (title != null) updateData['title'] = title;
      if (description != null) updateData['description'] = description;
      if (designFileUrls != null) updateData['design_files'] = designFileUrls;
      if (specifications != null) updateData['specifications'] = specifications;

      await _supabase
          .from('custom_designs')
          .update(updateData)
          .eq('id', designId)
          .eq('customer_id', currentUserId!);
    } catch (e) {
      rethrow;
    }
  }

  // Cancel a custom design (only if status is pending or rejected)
  // Sets status to 'cancelled' instead of deleting the record
  Future<void> cancelCustomDesign(String designId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Check if design exists and can be cancelled
      final currentDesign = await _supabase
          .from('custom_designs')
          .select('status')
          .eq('id', designId)
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      if (currentDesign == null) {
        throw Exception('Design not found');
      }

      final status = currentDesign['status'] as String?;
      // Allow cancellation if pending or rejected
      if (status != 'pending' && status != 'rejected') {
        throw Exception('Only pending or rejected designs can be cancelled');
      }

      // Update status to 'cancelled' instead of deleting
      await _supabase
          .from('custom_designs')
          .update({
            'status': 'cancelled',
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', designId)
          .eq('customer_id', currentUserId!);
    } catch (e) {
      rethrow;
    }
  }

  // Negotiate price with admin
  Future<void> negotiatePrice(
    String designId,
    double proposedPrice,
    String? notes,
  ) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final currentDesign = await getCustomDesignById(designId);
      if (currentDesign == null) {
        throw Exception('Design not found');
      }

      final status = currentDesign['status'] as String?;
      if (status != 'approved') {
        throw Exception('Only approved designs can be negotiated');
      }

      final negotiationHistory = (currentDesign['negotiation_history'] as List?) ?? [];
      
      // Add customer negotiation to history
      negotiationHistory.add({
        'type': 'customer_negotiation',
        'price': proposedPrice,
        'notes': notes,
        'timestamp': DateTime.now().toIso8601String(),
        'by': 'customer',
      });

      await _supabase
          .from('custom_designs')
          .update({
            'negotiation_price': proposedPrice.toString(),
            'payment_status': 'negotiating',
            'negotiation_history': negotiationHistory,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', designId)
          .eq('customer_id', currentUserId!);
    } catch (e) {
      rethrow;
    }
  }

  // Accept the final price and proceed to payment
  Future<void> acceptPrice(
    String designId,
    String paymentPlan, // 'full' or 'installment_3months'
  ) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final currentDesign = await getCustomDesignById(designId);
      if (currentDesign == null) {
        throw Exception('Design not found');
      }

      final finalPrice = currentDesign['final_price'] as num?;
      if (finalPrice == null) {
        throw Exception('No final price set for this design');
      }

      final negotiationHistory = (currentDesign['negotiation_history'] as List?) ?? [];
      
      // Add acceptance to history
      negotiationHistory.add({
        'type': 'customer_accept',
        'price': finalPrice.toDouble(),
        'payment_plan': paymentPlan,
        'timestamp': DateTime.now().toIso8601String(),
        'by': 'customer',
      });

      await _supabase
          .from('custom_designs')
          .update({
            'payment_status': 'accepted',
            'payment_plan': paymentPlan,
            'negotiation_history': negotiationHistory,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', designId)
          .eq('customer_id', currentUserId!);
    } catch (e) {
      rethrow;
    }
  }

  // Decline the price
  Future<void> declinePrice(String designId, String? reason) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final currentDesign = await getCustomDesignById(designId);
      if (currentDesign == null) {
        throw Exception('Design not found');
      }

      final negotiationHistory = (currentDesign['negotiation_history'] as List?) ?? [];
      
      // Add decline to history
      negotiationHistory.add({
        'type': 'customer_decline',
        'reason': reason,
        'timestamp': DateTime.now().toIso8601String(),
        'by': 'customer',
      });

      await _supabase
          .from('custom_designs')
          .update({
            'payment_status': 'declined',
            'negotiation_history': negotiationHistory,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', designId)
          .eq('customer_id', currentUserId!);
    } catch (e) {
      rethrow;
    }
  }

  // Create payment for accepted custom design
  Future<Map<String, dynamic>> createCustomDesignPayment(
    String designId,
    String paymentMethod,
    String paymentPlan, // 'full' or 'installment_3months'
    String? referenceNumber,
    String? proofImageUrl,
    Map<String, dynamic>? shippingAddress,
  ) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final design = await getCustomDesignById(designId);
      if (design == null) {
        throw Exception('Design not found');
      }

      final finalPrice = design['final_price'] as num?;
      if (finalPrice == null) {
        throw Exception('No final price set');
      }

      final status = design['status'] as String?;
      final paymentStatus = design['payment_status'] as String?;
      // Allow payment if status is 'approved', 'price_accepted', or payment_status is 'accepted'
      if (status != 'approved' && status != 'price_accepted' && paymentStatus != 'accepted') {
        throw Exception('Design must be approved and price accepted before payment');
      }

      final installmentMonths = paymentPlan == 'installment_3months' ? 3 : 1;
      final paymentType = paymentPlan == 'installment_3months' ? 'installment' : 'full';
      
      // Use provided shipping address or get from design
      final address = shippingAddress ?? design['shipping_address'] as Map<String, dynamic>? ?? {};
      
      // Create order for custom design (order_type = 'custom_design')
      final order = await _supabase
          .from('orders')
          .insert({
            'customer_id': currentUserId!,
            'order_type': 'custom_design',
            'custom_design_id': designId,
            'status': 'pending_admin_approval',
            'subtotal': finalPrice.toDouble(),
            'tax': 0.0,
            'shipping_cost': 0.0,
            'total_amount': finalPrice.toDouble(),
            'shipping_address': address,
            'billing_address': address,
            'payment_status': 'pending',
            'notes': 'Custom design order',
            'requires_customization': true,
            'customization_notes': design['description']?.toString(),
            'requires_production': true,
            'production_status': 'pending',
          })
          .select()
          .single();
      
      final orderId = order['id'] as String;
      
      // ✅ FIX: Create order_item for custom design (required for workflow)
      // Custom designs don't have a furniture_id, so we set it to null
      final designTitle = design['title'] as String? ?? 'Custom Design';
      await _supabase
          .from('order_items')
          .insert({
            'order_id': orderId,
            'furniture_id': null, // NULL for custom designs
            'furniture_name': designTitle,
            'furniture_price': finalPrice.toDouble(),
            'quantity': 1,
            'subtotal': finalPrice.toDouble(),
          });
      
      // Create payment record using order_id (instead of custom_design_id)
      final payment = await _supabase
          .from('payments')
          .insert({
            'order_id': orderId, // Use order_id instead of custom_design_id
            'custom_design_id': null, // No longer needed, using order_id
            'customer_id': currentUserId!,
            'amount': finalPrice.toDouble(),
            'payment_method': paymentMethod,
            'payment_type': paymentType,
            'installment_months': installmentMonths,
            'total_installments': paymentType == 'installment' ? installmentMonths : 1,
            'installment_number': 1,
            'payment_status': proofImageUrl != null && proofImageUrl.isNotEmpty ? 'submitted' : 'pending',
            'reference_number': referenceNumber ?? 'CUSTOM-${designId.substring(0, 8)}',
            'proof_image_url': proofImageUrl,
          })
          .select()
          .single();

      // If installment, create installment schedule
      if (paymentType == 'installment' && installmentMonths > 1) {
        final installmentAmount = finalPrice.toDouble() / installmentMonths;
        final today = DateTime.now();
        
        for (int i = 1; i <= installmentMonths; i++) {
          final dueDate = DateTime(today.year, today.month + i, today.day);
          
          await _supabase.from('payment_installments').insert({
            'payment_id': payment['id'],
            'order_id': orderId, // Use order_id instead of custom_design_id
            'custom_design_id': null, // No longer needed
            'installment_number': i,
            'amount': installmentAmount,
            'due_date': dueDate.toIso8601String(),
            'status': i == 1 ? (proofImageUrl != null && proofImageUrl.isNotEmpty ? 'submitted' : 'pending') : 'pending',
            'proof_image_url': i == 1 ? proofImageUrl : null,
          });
        }
      }

      // Update design with payment ID
      await _supabase
          .from('custom_designs')
          .update({
            'payment_id': payment['id'],
            'payment_status': 'payment_pending',
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', designId)
          .eq('customer_id', currentUserId!);

      return payment;
    } catch (e) {
      rethrow;
    }
  }

  // Pay remaining balance early for installment payments
  Future<Map<String, dynamic>> payRemainingBalance({
    required String designId,
    required String paymentMethod,
    String? referenceNumber,
    String? proofImageUrl,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final design = await getCustomDesignById(designId);
      if (design == null) {
        throw Exception('Design not found');
      }

      final paymentId = design['payment_id'] as String?;
      if (paymentId == null) {
        throw Exception('No payment record found for this design');
      }

      // Get payment and installments
      final payment = await _supabase
          .from('payments')
          .select('*, payment_installments(*)')
          .eq('id', paymentId)
          .single();

      final paymentType = payment['payment_type'] as String?;
      if (paymentType != 'installment') {
        throw Exception('This payment is not an installment plan');
      }

      // Get unpaid installments
      final installments = List<Map<String, dynamic>>.from(payment['payment_installments'] ?? []);
      final unpaidInstallments = installments.where((inst) {
        final status = inst['status'] as String?;
        return status != 'paid' && status != 'completed';
      }).toList();

      if (unpaidInstallments.isEmpty) {
        throw Exception('All installments have been paid');
      }

      // Calculate remaining balance
      double remainingBalance = 0;
      for (var inst in unpaidInstallments) {
        remainingBalance += (inst['amount'] as num?)?.toDouble() ?? 0;
      }

      // Create payment for remaining balance
      final remainingPayment = await _supabase
          .from('payments')
          .insert({
            'order_id': null,
            'custom_design_id': designId,
            'customer_id': currentUserId!,
            'amount': remainingBalance,
            'payment_method': paymentMethod,
            'payment_type': 'full', // Paying remaining as full payment
            'installment_months': 1,
            'total_installments': 1,
            'installment_number': 1,
            'payment_status': 'pending',
            'reference_number': referenceNumber,
            'proof_image_url': proofImageUrl,
            'parent_payment_id': paymentId, // Link to original installment payment
          })
          .select()
          .single();

      // Mark all remaining installments as paid
      for (var inst in unpaidInstallments) {
        await _supabase
            .from('payment_installments')
            .update({
              'status': 'paid',
              'paid_at': DateTime.now().toIso8601String(),
              'payment_id': remainingPayment['id'], // Link to the early payment
            })
            .eq('id', inst['id']);
      }

      // Update original payment status if all installments are paid
      final allPaid = installments.every((inst) {
        final status = inst['status'] as String?;
        return status == 'paid' || status == 'completed';
      });

      if (allPaid) {
        await _supabase
            .from('payments')
            .update({
              'payment_status': 'completed',
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', paymentId);

        // Update design payment status
        await _supabase
            .from('custom_designs')
            .update({
              'payment_status': 'paid',
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', designId);
      }

      return remainingPayment;
    } catch (e) {
      rethrow;
    }
  }

  // Get payment installments for a custom design
  Future<List<Map<String, dynamic>>> getPaymentInstallments(String designId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final design = await getCustomDesignById(designId);
      if (design == null) {
        throw Exception('Design not found');
      }

      final paymentId = design['payment_id'] as String?;
      if (paymentId == null) {
        return [];
      }

      final installments = await _supabase
          .from('payment_installments')
          .select()
          .eq('payment_id', paymentId)
          .order('installment_number');

      return List<Map<String, dynamic>>.from(installments);
    } catch (e) {
      rethrow;
    }
  }
}

