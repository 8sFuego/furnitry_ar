import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user
  User? get currentUser => _supabase.auth.currentUser;

  // Get user profile (works for all roles)
  Future<Map<String, dynamic>?> getProfile() async {
    try {
      if (currentUser == null) return null;

      final response = await _supabase
          .from('users')
          .select()
          .eq('id', currentUser!.id)
          .maybeSingle();

      return response;
    } catch (e) {
      rethrow;
    }
  }

  // Update user profile (works for all roles)
  // Note: Address fields are not in users table - use addresses table for customer addresses
  Future<void> updateProfile({
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
  }) async {
    try {
      if (currentUser == null) {
        throw Exception('User not authenticated');
      }

      final updates = <String, dynamic>{};
      if (fullName != null) updates['full_name'] = fullName;
      if (phoneNumber != null) updates['phone_number'] = phoneNumber;
      if (avatarUrl != null) updates['avatar_url'] = avatarUrl;

      if (updates.isEmpty) {
        throw Exception('No fields to update');
      }

      // Add updated_at timestamp
      updates['updated_at'] = DateTime.now().toIso8601String();

      await _supabase
          .from('users')
          .update(updates)
          .eq('id', currentUser!.id);
    } catch (e) {
      rethrow;
    }
  }

  // Update email (requires re-authentication in Supabase)
  Future<void> updateEmail(String newEmail) async {
    try {
      if (currentUser == null) {
        throw Exception('User not authenticated');
      }

      await _supabase.auth.updateUser(
        UserAttributes(email: newEmail),
      );

      // Update email in users table
      await _supabase
          .from('users')
          .update({'email': newEmail})
          .eq('id', currentUser!.id);
    } catch (e) {
      rethrow;
    }
  }

  // Change password
  Future<void> changePassword(String newPassword) async {
    try {
      if (currentUser == null) {
        throw Exception('User not authenticated');
      }

      await _supabase.auth.updateUser(
        UserAttributes(password: newPassword),
      );
    } catch (e) {
      rethrow;
    }
  }

  // Update role-specific data
  Future<void> updateRoleData(Map<String, dynamic> roleData) async {
    try {
      if (currentUser == null) {
        throw Exception('User not authenticated');
      }

      // Update role_data JSONB (for backward compatibility and other role data)
      await _supabase
          .from('users')
          .update({
            'role_data': roleData,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', currentUser!.id);
    } catch (e) {
      rethrow;
    }
  }

  // Update production team organizational role fields
  Future<void> updateProductionRole({
    String? productionRole,
    String? supervisorId,
    String? specialization,
    String? department,
  }) async {
    try {
      if (currentUser == null) {
        throw Exception('User not authenticated');
      }

      final updates = <String, dynamic>{};
      if (productionRole != null) updates['production_role'] = productionRole;
      if (supervisorId != null) updates['supervisor_id'] = supervisorId;
      if (specialization != null) updates['specialization'] = specialization;
      if (department != null) updates['department'] = department;

      if (updates.isEmpty) {
        throw Exception('No fields to update');
      }

      updates['updated_at'] = DateTime.now().toIso8601String();

      await _supabase
          .from('users')
          .update(updates)
          .eq('id', currentUser!.id);
    } catch (e) {
      rethrow;
    }
  }
}

