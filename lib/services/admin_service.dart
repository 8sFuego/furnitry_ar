import 'package:supabase_flutter/supabase_flutter.dart';
import 'user_service.dart';

/// Admin service using unified role-based user system
class AdminService {
  final UserService _userService = UserService();
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user ID
  String? get currentUserId => _supabase.auth.currentUser?.id;

  // Check if current user is an admin
  Future<bool> isAdmin() async {
    return await _userService.isAdmin();
  }

  // Get admin profile
  Future<Map<String, dynamic>?> getAdminProfile() async {
    final profile = await _userService.getUserProfile();
    if (profile != null) {
      final role = profile['role'] as String?;
      if (role == 'admin' || role == 'super_admin') {
        return profile;
      }
    }
    return null;
  }

  // Register new admin
  Future<void> register({
    required String email,
    required String password,
    required String fullName,
    String? phoneNumber,
    String role = 'admin',
  }) async {
    // Use unified user service to register with admin role
    await _userService.register(
      email: email,
      password: password,
      fullName: fullName,
      phoneNumber: phoneNumber,
      role: role,
    );
  }

  // Login as admin
  Future<void> login(String email, String password) async {
    try {
      final response = await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (response.user == null) {
        throw Exception('Login failed');
      }

      // Verify user is an admin
      final isAdminUser = await isAdmin();
      if (!isAdminUser) {
        await _supabase.auth.signOut();
        throw Exception('Access denied. Admin privileges required.');
      }
    } catch (e) {
      rethrow;
    }
  }

  // Logout
  Future<void> logout() async {
    try {
      await _supabase.auth.signOut();
    } catch (e) {
      rethrow;
    }
  }
}
