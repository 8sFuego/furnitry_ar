import 'package:supabase_flutter/supabase_flutter.dart';

class AdminUserService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get all users with optional filters
  Future<List<Map<String, dynamic>>> getAllUsers({
    String? role,
    bool? isActive,
    String? searchQuery,
  }) async {
    try {
      var query = _supabase.from('users').select();

      if (role != null) {
        query = query.eq('role', role);
      }

      if (isActive != null) {
        query = query.eq('is_active', isActive);
      }

      if (searchQuery != null && searchQuery.isNotEmpty) {
        query = query.or(
          'full_name.ilike.%$searchQuery%,email.ilike.%$searchQuery%,phone_number.ilike.%$searchQuery%',
        );
      }

      final users = await query.order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(users);
    } catch (e) {
      throw Exception('Failed to fetch users: $e');
    }
  }

  // Get user by ID
  Future<Map<String, dynamic>?> getUserById(String userId) async {
    try {
      final user = await _supabase
          .from('users')
          .select()
          .eq('id', userId)
          .maybeSingle();

      return user;
    } catch (e) {
      throw Exception('Failed to fetch user: $e');
    }
  }

  // Update user role
  Future<void> updateUserRole(String userId, String role) async {
    try {
      await _supabase
          .from('users')
          .update({
            'role': role,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', userId);
    } catch (e) {
      throw Exception('Failed to update user role: $e');
    }
  }

  // Activate/Deactivate user
  Future<void> setUserActiveStatus(String userId, bool isActive) async {
    try {
      await _supabase
          .from('users')
          .update({
            'is_active': isActive,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', userId);
    } catch (e) {
      throw Exception('Failed to update user status: $e');
    }
  }

  // Update user profile
  Future<void> updateUserProfile(
    String userId,
    Map<String, dynamic> updates,
  ) async {
    try {
      updates['updated_at'] = DateTime.now().toIso8601String();
      await _supabase
          .from('users')
          .update(updates)
          .eq('id', userId);
    } catch (e) {
      throw Exception('Failed to update user profile: $e');
    }
  }

  // Get user statistics
  Future<Map<String, dynamic>> getUserStats() async {
    try {
      final allUsers = await _supabase.from('users').select('role, is_active');
      final users = List<Map<String, dynamic>>.from(allUsers);

      final stats = {
        'total': users.length,
        'customers': users.where((u) => u['role'] == 'customer').length,
        'admins': users.where((u) => u['role'] == 'admin' || u['role'] == 'super_admin').length,
        'quality_controllers': users.where((u) => u['role'] == 'quality_controller').length,
        'production_team': users.where((u) => u['role'] == 'production_team').length,
        'delivery_drivers': users.where((u) => u['role'] == 'delivery_driver').length,
        'active': users.where((u) => u['is_active'] == true).length,
        'inactive': users.where((u) => u['is_active'] == false).length,
      };

      return stats;
    } catch (e) {
      throw Exception('Failed to fetch user stats: $e');
    }
  }
}

