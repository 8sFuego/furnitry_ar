import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Unified user service for role-based access control
class UserService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user ID
  String? get currentUserId => _supabase.auth.currentUser?.id;

  // Get current user's role
  Future<String?> getCurrentUserRole() async {
    if (currentUserId == null) {
      return null;
    }

    try {
      // First, try to get role from unified users table
      final user = await _supabase
          .from('users')
          .select('role')
          .eq('id', currentUserId!)
          .eq('is_active', true)
          .maybeSingle();

      if (user != null && user['role'] != null) {
        return user['role'] as String;
      }

      // Fallback: Check role-specific tables to determine role
      // Check admins table
      final admin = await _supabase
          .from('admins')
          .select('role')
          .eq('id', currentUserId!)
          .eq('is_active', true)
          .maybeSingle();
      if (admin != null) {
        return admin['role'] as String? ?? 'admin';
      }

      // Check quality_controllers table
      final qc = await _supabase
          .from('quality_controllers')
          .select('id')
          .eq('id', currentUserId!)
          .eq('is_active', true)
          .maybeSingle();
      if (qc != null) {
        return 'quality_controller';
      }

      // Check production_team table
      final production = await _supabase
          .from('production_team')
          .select('id')
          .eq('id', currentUserId!)
          .eq('is_active', true)
          .maybeSingle();
      if (production != null) {
        return 'production_team';
      }

      // Check delivery_drivers table
      final driver = await _supabase
          .from('delivery_drivers')
          .select('id')
          .eq('id', currentUserId!)
          .eq('is_active', true)
          .maybeSingle();
      if (driver != null) {
        return 'delivery_driver';
      }

      // Check customers table (last resort)
      final customer = await _supabase
          .from('customers')
          .select('id')
          .eq('id', currentUserId!)
          .maybeSingle();
      if (customer != null) {
        return 'customer';
      }

      return null;
    } catch (e) {
      debugPrint('Error getting user role: $e');
      return null;
    }
  }

  // Check if current user has a specific role
  Future<bool> hasRole(String role) async {
    if (currentUserId == null) {
      return false;
    }

    try {
      // Use database function for role check
      final result = await _supabase.rpc('has_role', params: {
        'required_role': role,
        'user_id': currentUserId,
      });

      return result as bool? ?? false;
    } catch (e) {
      // Fallback to direct query
      try {
        final user = await _supabase
            .from('users')
            .select('role')
            .eq('id', currentUserId!)
            .eq('is_active', true)
            .maybeSingle();

        if (user == null) return false;

        final userRole = user['role'] as String?;
        if (role == 'admin') {
          return userRole == 'admin' || userRole == 'super_admin';
        }
        return userRole == role;
      } catch (e) {
        return false;
      }
    }
  }

  // Check if user is admin (includes super_admin)
  Future<bool> isAdmin() async {
    return await hasRole('admin');
  }

  // Check if user is customer
  Future<bool> isCustomer() async {
    return await hasRole('customer');
  }

  // Check if user is quality controller
  Future<bool> isQualityController() async {
    return await hasRole('quality_controller');
  }

  // Check if user is production team
  Future<bool> isProductionTeam() async {
    return await hasRole('production_team');
  }

  // Check if user is delivery driver
  Future<bool> isDeliveryDriver() async {
    return await hasRole('delivery_driver');
  }

  // Get user profile
  Future<Map<String, dynamic>?> getUserProfile() async {
    if (currentUserId == null) {
      return null;
    }

    try {
      final user = await _supabase
          .from('users')
          .select()
          .eq('id', currentUserId!)
          .maybeSingle();

      return user;
    } catch (e) {
      return null;
    }
  }

  // Get user profile by ID (admin only)
  Future<Map<String, dynamic>?> getUserProfileById(String userId) async {
    final isAdminUser = await isAdmin();
    if (!isAdminUser) {
      throw Exception('Admin privileges required');
    }

    try {
      final user = await _supabase
          .from('users')
          .select()
          .eq('id', userId)
          .maybeSingle();

      return user;
    } catch (e) {
      return null;
    }
  }

  // Register new user with role
  Future<void> register({
    required String email,
    required String password,
    required String fullName,
    String? phoneNumber,
    String role = 'customer',
    Map<String, dynamic>? roleData,
    bool isActive = true,
    String? department,
    String? specialization,
    String? productionRole,
    String? supervisorId,
  }) async {
    // Sign up the user with metadata
    final userMetadata = <String, dynamic>{
      'full_name': fullName,
      'role': role,
    };
    
    if (phoneNumber != null && phoneNumber.isNotEmpty) {
      userMetadata['phone_number'] = phoneNumber;
    }
    if (department != null && department.isNotEmpty) {
      userMetadata['department'] = department;
    }
    if (specialization != null && specialization.isNotEmpty) {
      userMetadata['specialization'] = specialization;
    }
    
    final response = await _supabase.auth.signUp(
      email: email,
      password: password,
      data: userMetadata,
    );

    if (response.user == null) {
      throw Exception('Registration failed');
    }

    // Create or update user record in users table with the correct role
    try {
      final upsertData = <String, dynamic>{
        'id': response.user!.id,
        'email': email,
        'full_name': fullName,
        'phone_number': phoneNumber,
        'role': role,
        'role_data': roleData ?? {},
        'is_active': isActive,
      };

      if (department != null) upsertData['department'] = department;
      if (specialization != null) upsertData['specialization'] = specialization;
      if (productionRole != null) upsertData['production_role'] = productionRole;
      if (supervisorId != null) upsertData['supervisor_id'] = supervisorId;

      await _supabase.from('users').upsert(upsertData, onConflict: 'id');
    } catch (e) {
      // If upsert fails, try to update the existing record
      try {
        final updateData = <String, dynamic>{
          'role': role,
          'role_data': roleData ?? {},
          'is_active': isActive,
        };

        if (department != null) updateData['department'] = department;
        if (specialization != null) updateData['specialization'] = specialization;
        if (productionRole != null) updateData['production_role'] = productionRole;
        if (supervisorId != null) updateData['supervisor_id'] = supervisorId;

        await _supabase.from('users').update(updateData).eq('id', response.user!.id);
      } catch (updateError) {
        // Log error but don't fail registration - trigger might have created it
        debugPrint('Warning: Could not update user role: $updateError');
      }
    }
  }

  // Update user profile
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
    if (currentUserId == null) {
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

    if (updates.isEmpty) return;

    updates['updated_at'] = DateTime.now().toIso8601String();

    await _supabase
        .from('users')
        .update(updates)
        .eq('id', currentUserId!);
  }

  // Get all users (admin only)
  Future<List<Map<String, dynamic>>> getAllUsers({
    String? role,
    bool? isActive,
  }) async {
    final isAdminUser = await isAdmin();
    if (!isAdminUser) {
      throw Exception('Admin privileges required');
    }

    try {
      var query = _supabase.from('users').select();

      if (role != null) {
        query = query.eq('role', role);
      }

      if (isActive != null) {
        query = query.eq('is_active', isActive);
      }

      final users = await query.order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(users);
    } catch (e) {
      throw Exception('Failed to fetch users: $e');
    }
  }

  // Update user role (admin only)
  Future<void> updateUserRole(String userId, String role) async {
    final isAdminUser = await isAdmin();
    if (!isAdminUser) {
      throw Exception('Admin privileges required');
    }

    await _supabase
        .from('users')
        .update({
          'role': role,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', userId);
  }

  // Activate/Deactivate user (admin only)
  Future<void> setUserActiveStatus(String userId, bool isActive) async {
    final isAdminUser = await isAdmin();
    if (!isAdminUser) {
      throw Exception('Admin privileges required');
    }

    await _supabase
        .from('users')
        .update({
          'is_active': isActive,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', userId);
  }
}

