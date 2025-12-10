import 'package:supabase_flutter/supabase_flutter.dart';
import 'warranty_workflow_service.dart';

class AdminWarrantyService {
  final SupabaseClient _supabase = Supabase.instance.client;
  final WarrantyWorkflowService _workflowService = WarrantyWorkflowService();

  // Get all warranties
  Future<List<Map<String, dynamic>>> getAllWarranties({
    String? status,
    String? searchQuery,
  }) async {
    try {
      var query = _supabase
          .from('warranties')
          .select('''
            *,
            orders(order_number, status, total_amount),
            order_items(furniture_name, furniture_price, quantity),
            furniture(name, image_urls),
            users!warranties_customer_id_fkey(full_name, email, phone_number)
          ''');

      if (status != null && status.isNotEmpty) {
        query = query.eq('status', status);
      }

      if (searchQuery != null && searchQuery.isNotEmpty) {
        query = query.or(
          'orders.order_number.ilike.%$searchQuery%,users.full_name.ilike.%$searchQuery%,users.email.ilike.%$searchQuery%',
        );
      }

      final response = await query.order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      rethrow;
    }
  }

  // Get warranty by ID
  Future<Map<String, dynamic>?> getWarrantyById(String warrantyId) async {
    try {
      final response = await _supabase
          .from('warranties')
          .select('''
            *,
            orders(*),
            order_items(*),
            furniture(*),
            users!warranties_customer_id_fkey(full_name, email, phone_number)
          ''')
          .eq('id', warrantyId)
          .maybeSingle();

      return response;
    } catch (e) {
      rethrow;
    }
  }

  // Get all warranty claims
  Future<List<Map<String, dynamic>>> getAllWarrantyClaims({
    String? status,
    String? claimType,
    String? searchQuery,
  }) async {
    try {
      var query = _supabase
          .from('warranty_claims')
          .select('''
            *,
            warranties(*),
            orders(order_number, status),
            order_items(furniture_name),
            users!warranty_claims_customer_id_fkey(full_name, email, phone_number)
          ''');

      if (status != null && status.isNotEmpty) {
        query = query.eq('status', status);
      }

      if (claimType != null && claimType.isNotEmpty) {
        query = query.eq('claim_type', claimType);
      }

      if (searchQuery != null && searchQuery.isNotEmpty) {
        query = query.or(
          'claim_number.ilike.%$searchQuery%,orders.order_number.ilike.%$searchQuery%,users.full_name.ilike.%$searchQuery%,users.email.ilike.%$searchQuery%',
        );
      }

      final response = await query.order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      rethrow;
    }
  }

  // Get warranty claim by ID
  Future<Map<String, dynamic>?> getWarrantyClaimById(String claimId) async {
    try {
      final response = await _supabase
          .from('warranty_claims')
          .select('''
            *,
            warranties(*),
            orders(*),
            order_items(*),
            users!warranty_claims_customer_id_fkey(*)
          ''')
          .eq('id', claimId)
          .maybeSingle();

      return response;
    } catch (e) {
      rethrow;
    }
  }

  // Create warranty for an order item
  Future<Map<String, dynamic>> createWarranty({
    required String orderId,
    required String orderItemId,
    required String customerId,
    String? furnitureId,
    int warrantyPeriodMonths = 12,
    String warrantyType = 'standard',
    String? coverageDescription,
    String? termsAndConditions,
  }) async {
    try {
      final response = await _supabase
          .from('warranties')
          .insert({
            'order_id': orderId,
            'order_item_id': orderItemId,
            'customer_id': customerId,
            'furniture_id': furnitureId,
            'warranty_period_months': warrantyPeriodMonths,
            'warranty_type': warrantyType,
            'coverage_description': coverageDescription,
            'terms_and_conditions': termsAndConditions,
            'warranty_start_date': DateTime.now().toIso8601String().split('T')[0],
            'status': 'active',
          })
          .select()
          .single();

      return response;
    } catch (e) {
      rethrow;
    }
  }

  // Update warranty
  Future<void> updateWarranty({
    required String warrantyId,
    String? status,
    int? warrantyPeriodMonths,
    String? warrantyType,
    String? coverageDescription,
    String? termsAndConditions,
  }) async {
    try {
      final updateData = <String, dynamic>{};
      if (status != null) updateData['status'] = status;
      if (warrantyPeriodMonths != null) updateData['warranty_period_months'] = warrantyPeriodMonths;
      if (warrantyType != null) updateData['warranty_type'] = warrantyType;
      if (coverageDescription != null) updateData['coverage_description'] = coverageDescription;
      if (termsAndConditions != null) updateData['terms_and_conditions'] = termsAndConditions;

      // Recalculate end date if period changed
      if (warrantyPeriodMonths != null) {
        final warranty = await getWarrantyById(warrantyId);
        if (warranty != null) {
          final startDate = DateTime.parse(warranty['warranty_start_date']);
          final endDate = DateTime(startDate.year, startDate.month + warrantyPeriodMonths, startDate.day);
          updateData['warranty_end_date'] = endDate.toIso8601String().split('T')[0];
        }
      }

      await _supabase
          .from('warranties')
          .update(updateData)
          .eq('id', warrantyId);
    } catch (e) {
      rethrow;
    }
  }

  // Update warranty claim status
  Future<void> updateWarrantyClaimStatus({
    required String claimId,
    required String status,
    String? adminNotes,
    String? resolutionNotes,
    String? resolutionType,
    double? estimatedRepairCost,
    double? actualRepairCost,
  }) async {
    try {
      // Get current claim to check if status is changing to approved
      final currentClaim = await getWarrantyClaimById(claimId);
      final oldStatus = currentClaim?['status'] as String?;
      final orderId = currentClaim?['order_id'] as String?;
      final orderItemId = currentClaim?['order_item_id'] as String?;

      final updateData = <String, dynamic>{
        'status': status,
      };

      if (adminNotes != null) updateData['admin_notes'] = adminNotes;
      if (resolutionNotes != null) updateData['resolution_notes'] = resolutionNotes;
      if (resolutionType != null) updateData['resolution_type'] = resolutionType;
      if (estimatedRepairCost != null) updateData['estimated_repair_cost'] = estimatedRepairCost;
      if (actualRepairCost != null) updateData['actual_repair_cost'] = actualRepairCost;

      // Set resolved_at if status is resolved or closed
      if (status == 'resolved' || status == 'closed') {
        updateData['resolved_at'] = DateTime.now().toIso8601String();
      }

      await _supabase
          .from('warranty_claims')
          .update(updateData)
          .eq('id', claimId);

      // If claim is being approved for repair or replacement, trigger workflow
      // (Database trigger will also handle this, but we do it here as backup)
      if (status == 'approved' && 
          (resolutionType == 'repair' || resolutionType == 'replacement') && 
          oldStatus != 'approved' &&
          orderId != null && 
          orderItemId != null) {
        // Update order status to warranty_pickup_scheduled when claim is approved
        await _supabase
            .from('orders')
            .update({
              'status': 'warranty_pickup_scheduled',
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', orderId);
        
        await _workflowService.handleClaimApproval(
          claimId: claimId,
          orderId: orderId,
          orderItemId: orderItemId,
        );
      }
    } catch (e) {
      rethrow;
    }
  }

  // Get warranty statistics
  Future<Map<String, dynamic>> getWarrantyStats() async {
    try {
      final warranties = await _supabase
          .from('warranties')
          .select('status');

      final claims = await _supabase
          .from('warranty_claims')
          .select('status, claim_type');

      final warrantyList = List<Map<String, dynamic>>.from(warranties);
      final claimList = List<Map<String, dynamic>>.from(claims);

      return {
        'total_warranties': warrantyList.length,
        'active_warranties': warrantyList.where((w) => w['status'] == 'active').length,
        'expired_warranties': warrantyList.where((w) => w['status'] == 'expired').length,
        'total_claims': claimList.length,
        'submitted_claims': claimList.where((c) => c['status'] == 'submitted').length,
        'approved_claims': claimList.where((c) => c['status'] == 'approved').length,
        'resolved_claims': claimList.where((c) => c['status'] == 'resolved').length,
        'rejected_claims': claimList.where((c) => c['status'] == 'rejected').length,
        'damage_claims': claimList.where((c) => c['claim_type'] == 'damage').length,
        'defect_claims': claimList.where((c) => c['claim_type'] == 'defect').length,
        'delivery_issue_claims': claimList.where((c) => c['claim_type'] == 'delivery_issue').length,
      };
    } catch (e) {
      rethrow;
    }
  }
}

