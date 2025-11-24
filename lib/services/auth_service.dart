import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user
  User? get currentUser => _supabase.auth.currentUser;

  // Get current session
  Session? get currentSession => _supabase.auth.currentSession;

  // Check if user is logged in
  bool get isLoggedIn => currentUser != null;

  // Stream of auth state changes
  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;

  // Sign up with email and password
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
  }) async {
    try {
      final response = await _supabase.auth.signUp(
        email: email,
        password: password,
        data: {
          'full_name': fullName,
        },
      );

      // Profile is created automatically by trigger in users table
      // No need to manually update here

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

