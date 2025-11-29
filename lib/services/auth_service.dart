import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  SupabaseClient get _supabase {
    try {
      return Supabase.instance.client;
    } catch (e) {
      debugPrint('Supabase not initialized yet: $e');
      rethrow;
    }
  }

  // Get current user
  User? get currentUser => _supabase.auth.currentUser;

  // Get current session
  Session? get currentSession => _supabase.auth.currentSession;

  // Check if user is logged in
  bool get isLoggedIn => currentUser != null;

  // Stream of auth state changes
  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;

  // Check if email already exists
  Future<bool> checkEmailExists(String email) async {
    try {
      final normalizedEmail = email.trim().toLowerCase();
      if (normalizedEmail.isEmpty) return false;
      
      // Check in users table (case-insensitive comparison)
      final allUsers = await _supabase
          .from('users')
          .select('email');
      
      for (var user in allUsers) {
        final dbEmail = (user['email'] as String? ?? '').trim().toLowerCase();
        if (dbEmail == normalizedEmail) {
          return true;
        }
      }
      return false;
    } catch (e) {
      debugPrint('Error checking email: $e');
      return false;
    }
  }

  // Check if full name already exists
  Future<bool> checkFullNameExists(String fullName) async {
    try {
      final normalizedName = fullName.trim();
      if (normalizedName.isEmpty) return false;
      
      // Get all full names and check case-insensitive
      final allUsers = await _supabase
          .from('users')
          .select('full_name')
          .not('full_name', 'is', null);
      
      for (var user in allUsers) {
        final dbName = (user['full_name'] as String? ?? '').trim();
        if (dbName.toLowerCase() == normalizedName.toLowerCase()) {
          return true;
        }
      }
      return false;
    } catch (e) {
      debugPrint('Error checking full name: $e');
      return false;
    }
  }

  // Check if phone number already exists
  Future<bool> checkPhoneNumberExists(String phoneNumber) async {
    try {
      // Normalize phone number for comparison (remove spaces, dashes, parentheses, plus sign)
      String normalized = phoneNumber.replaceAll(RegExp(r'[\s\-\(\)]'), '');
      
      // Normalize to standard format: remove leading +63 or 63, keep 09 or 9
      if (normalized.startsWith('+63')) {
        normalized = normalized.substring(3);
      } else if (normalized.startsWith('63') && normalized.length == 11) {
        normalized = normalized.substring(2);
      }
      // If starts with 0, remove it
      if (normalized.startsWith('0')) {
        normalized = normalized.substring(1);
      }
      
      if (normalized.isEmpty || normalized.length != 9) {
        return false; // Invalid format
      }
      
      // Get all phone numbers from the database
      final allUsers = await _supabase
          .from('users')
          .select('phone_number')
          .not('phone_number', 'is', null);
      
      // Check each phone number
      for (var user in allUsers) {
        var dbPhone = (user['phone_number'] as String? ?? '').replaceAll(RegExp(r'[\s\-\(\)]'), '');
        
        // Normalize database phone the same way
        if (dbPhone.startsWith('+63')) {
          dbPhone = dbPhone.substring(3);
        } else if (dbPhone.startsWith('63') && dbPhone.length == 11) {
          dbPhone = dbPhone.substring(2);
        }
        if (dbPhone.startsWith('0')) {
          dbPhone = dbPhone.substring(1);
        }
        
        if (dbPhone.isNotEmpty && dbPhone == normalized) {
          return true; // Phone number exists
        }
      }
      return false; // Phone number doesn't exist
    } catch (e) {
      debugPrint('Error checking phone number: $e');
      return false;
    }
  }

  // Sign up with email and password
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
    String? phoneNumber,
  }) async {
    try {
      final response = await _supabase.auth.signUp(
        email: email,
        password: password,
        data: {
          'full_name': fullName,
          if (phoneNumber != null && phoneNumber.isNotEmpty) 'phone_number': phoneNumber,
        },
      );

      // If phone number is provided, update the profile after signup
      if (phoneNumber != null && phoneNumber.isNotEmpty && response.user != null) {
        try {
          await _supabase
              .from('users')
              .update({'phone_number': phoneNumber})
              .eq('id', response.user!.id);
        } catch (e) {
          debugPrint('Error updating phone number: $e');
          // Don't fail registration if phone update fails
        }
      }

      return response;
    } catch (e) {
      rethrow;
    }
  }

  // Sign in with email and password
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    try {
      return await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );
    } catch (e) {
      rethrow;
    }
  }

  // Sign out
  Future<void> signOut() async {
    try {
      await _supabase.auth.signOut();
    } catch (e) {
      rethrow;
    }
  }

  // Reset password
  Future<void> resetPassword(String email, {String? redirectTo}) async {
    try {
      await _supabase.auth.resetPasswordForEmail(
        email,
        redirectTo: redirectTo,
      );
    } catch (e) {
      rethrow;
    }
  }

  // Update password (used after password reset)
  Future<void> updatePassword(String newPassword) async {
    try {
      await _supabase.auth.updateUser(
        UserAttributes(password: newPassword),
      );
    } catch (e) {
      rethrow;
    }
  }

  // Set session from tokens (used for deep linking)
  // Supabase handles password reset tokens via URL fragments
  // This method constructs the URL and uses recoverSession to set the session
  Future<void> setSessionFromTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    try {
      // Construct URL with tokens in hash fragment (Supabase format)
      final url = 'furnitryar://reset-password#access_token=$accessToken&refresh_token=$refreshToken&type=recovery';
      await _supabase.auth.recoverSession(url);
    } catch (e) {
      rethrow;
    }
  }

  // Get user profile (works for all roles)
  Future<Map<String, dynamic>?> getUserProfile() async {
    try {
      if (currentUser == null) return null;

      final response = await _supabase
          .from('users')
          .select()
          .eq('id', currentUser!.id)
          .maybeSingle();

      return response;
    } catch (e) {
      // Log the error for debugging but don't throw
      debugPrint('Error getting user profile: $e');
      return null;
    }
  }

  // Update user profile (works for all roles)
  Future<void> updateUserProfile(Map<String, dynamic> updates) async {
    try {
      if (currentUser == null) return;

      await _supabase
          .from('users')
          .update(updates)
          .eq('id', currentUser!.id);
    } catch (e) {
      rethrow;
    }
  }

  // Legacy method for backward compatibility
  @Deprecated('Use getUserProfile instead')
  Future<Map<String, dynamic>?> getCustomerProfile() async {
    return getUserProfile();
  }

  // Legacy method for backward compatibility
  @Deprecated('Use updateUserProfile instead')
  Future<void> updateCustomerProfile(Map<String, dynamic> updates) async {
    return updateUserProfile(updates);
  }
}

