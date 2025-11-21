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
  Future<void> updateProfile({
    String? fullName,
    String? phoneNumber,
    String? address,
    String? city,
    String? state,
    String? postalCode,
    String? country,
    String? avatarUrl,
  }) async {
    try {
      if (currentUser == null) {
        throw Exception('User not authenticated');
      }

      final updates = <String, dynamic>{};
      if (fullName != null) updates['full_name'] = fullName;
      if (phoneNumber != null) updates['phone_number'] = phoneNumber;
      if (address != null) updates['address'] = address;
      if (city != null) updates['city'] = city;
      if (state != null) updates['state'] = state;
      if (postalCode != null) updates['postal_code'] = postalCode;
      if (country != null) updates['country'] = country;
      if (avatarUrl != null) updates['avatar_url'] = avatarUrl;

      if (updates.isEmpty) {
        throw Exception('No fields to update');
      }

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
}

