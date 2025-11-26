import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminCustomDesignService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get all custom designs with optional filters
  Future<List<Map<String, dynamic>>> getAllCustomDesigns({
    String? status,
    String? searchQuery,
  }) async {
    try {
      // First try without join to test RLS
      var query = _supabase
          .from('custom_designs')
          .select('*');

      if (status != null) {
        query = query.eq('status', status);
      }

      if (searchQuery != null && searchQuery.isNotEmpty) {
        query = query.or(
          'title.ilike.%$searchQuery%,description.ilike.%$searchQuery%',
        );
      }

      final designs = await query.order('created_at', ascending: false);
      final designsList = List<Map<String, dynamic>>.from(designs);

      // Now fetch user data separately for each design
      final designsWithUsers = <Map<String, dynamic>>[];
      for (var design in designsList) {
        try {
          final userId = design['customer_id'] as String?;
          if (userId != null) {
            final user = await _supabase
                .from('users')
                .select('full_name, email, phone_number')
                .eq('id', userId)
                .maybeSingle();
            design['users'] = user;
          }
        } catch (e) {
          // If user fetch fails, continue without user data
          debugPrint('Failed to fetch user for design ${design['id']}: $e');
        }
        designsWithUsers.add(design);
      }

      return designsWithUsers;
    } catch (e) {
      debugPrint('Error in getAllCustomDesigns: $e');
      throw Exception('Failed to fetch custom designs: $e');
    }
  }

  // Get custom design by ID
  Future<Map<String, dynamic>?> getCustomDesignById(String designId) async {
    try {
      final design = await _supabase
          .from('custom_designs')
          .select('''
            *,
            users(*)
          ''')
          .eq('id', designId)
          .maybeSingle();

      return design;
    } catch (e) {
      throw Exception('Failed to fetch custom design: $e');
    }
  }

  // Update custom design status
  Future<void> updateDesignStatus(
    String designId,
    String status, {
    String? adminNotes,
    double? estimatedPrice,
  }) async {
    try {
      final updates = {
        'status': status,
        'updated_at': DateTime.now().toIso8601String(),
      };

      if (adminNotes != null) {
        updates['admin_notes'] = adminNotes;
      }

      if (estimatedPrice != null) {
        updates['estimated_price'] = estimatedPrice.toString();
        // If approving, set final_price and payment_status
        if (status == 'approved') {
          updates['final_price'] = estimatedPrice.toString();
          updates['payment_status'] = 'pending';
        }
      }

      await _supabase
          .from('custom_designs')
          .update(updates)
          .eq('id', designId);
    } catch (e) {
      throw Exception('Failed to update design status: $e');
    }
  }

  // Approve design with price and notes
  Future<void> approveDesignWithPrice(
    String designId,
    double price,
    String? adminNotes,
  ) async {
    try {
      // Get current design to update negotiation history
      final currentDesign = await getCustomDesignById(designId);
      final negotiationHistory = (currentDesign?['negotiation_history'] as List?) ?? [];

      // Add admin approval to negotiation history
      negotiationHistory.add({
        'type': 'admin_approval',
        'price': price,
        'notes': adminNotes,
        'timestamp': DateTime.now().toIso8601String(),
        'by': 'admin',
      });

      final updates = {
        'status': 'approved',
        'estimated_price': price.toString(),
        'final_price': price.toString(),
        'payment_status': 'pending',
        'admin_notes': adminNotes,
        'negotiation_history': negotiationHistory,
        'updated_at': DateTime.now().toIso8601String(),
      };

      await _supabase
          .from('custom_designs')
          .update(updates)
          .eq('id', designId);
    } catch (e) {
      throw Exception('Failed to approve design: $e');
    }
  }

  // Respond to customer negotiation
  Future<void> respondToNegotiation(
    String designId,
    double? counterPrice,
    String? adminNotes,
    bool acceptCustomerPrice,
  ) async {
    try {
      final currentDesign = await getCustomDesignById(designId);
      if (currentDesign == null) {
        throw Exception('Design not found');
      }

      final negotiationHistory = (currentDesign['negotiation_history'] as List?) ?? [];
      final customerPrice = currentDesign['negotiation_price'] as num?;

      if (acceptCustomerPrice && customerPrice != null) {
        // Accept customer's price
        negotiationHistory.add({
          'type': 'admin_accept',
          'price': customerPrice.toDouble(),
          'notes': adminNotes,
          'timestamp': DateTime.now().toIso8601String(),
          'by': 'admin',
        });

        await _supabase
            .from('custom_designs')
            .update({
              'final_price': customerPrice.toString(),
              'payment_status': 'accepted',
              'admin_notes': adminNotes,
              'negotiation_history': negotiationHistory,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', designId);
      } else if (counterPrice != null) {
        // Counter offer
        negotiationHistory.add({
          'type': 'admin_counter',
          'price': counterPrice,
          'notes': adminNotes,
          'timestamp': DateTime.now().toIso8601String(),
          'by': 'admin',
        });

        await _supabase
            .from('custom_designs')
            .update({
              'estimated_price': counterPrice.toString(),
              'final_price': counterPrice.toString(),
              'payment_status': 'negotiating',
              'admin_notes': adminNotes,
              'negotiation_history': negotiationHistory,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', designId);
      } else {
        // Decline negotiation
        negotiationHistory.add({
          'type': 'admin_decline',
          'notes': adminNotes,
          'timestamp': DateTime.now().toIso8601String(),
          'by': 'admin',
        });

        await _supabase
            .from('custom_designs')
            .update({
              'payment_status': 'declined',
              'admin_notes': adminNotes,
              'negotiation_history': negotiationHistory,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', designId);
      }
    } catch (e) {
      throw Exception('Failed to respond to negotiation: $e');
    }
  }

  // Update custom design
  Future<void> updateCustomDesign(
    String designId,
    Map<String, dynamic> updates,
  ) async {
    try {
      updates['updated_at'] = DateTime.now().toIso8601String();
      await _supabase
          .from('custom_designs')
          .update(updates)
          .eq('id', designId);
    } catch (e) {
      throw Exception('Failed to update custom design: $e');
    }
  }

  Future<void> updatePreviewModel({
    required String designId,
    required String previewModelUrl,
  }) async {
    await updateCustomDesign(designId, {'preview_model_url': previewModelUrl});
  }

  // Get custom design statistics
  Future<Map<String, dynamic>> getCustomDesignStats() async {
    try {
      final allDesigns = await _supabase.from('custom_designs').select('status');
      final designs = List<Map<String, dynamic>>.from(allDesigns);

      final stats = {
        'total': designs.length,
        'pending': designs.where((d) => d['status'] == 'pending').length,
        'reviewing': designs.where((d) => d['status'] == 'reviewing').length,
        'approved': designs.where((d) => d['status'] == 'approved').length,
        'rejected': designs.where((d) => d['status'] == 'rejected').length,
        'cancelled': designs.where((d) => d['status'] == 'cancelled').length,
        'in_production': designs.where((d) => d['status'] == 'in_production').length,
        'completed': designs.where((d) => d['status'] == 'completed').length,
      };

      return stats;
    } catch (e) {
      throw Exception('Failed to fetch custom design stats: $e');
    }
  }
}

