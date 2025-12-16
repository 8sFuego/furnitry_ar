import 'package:flutter/foundation.dart';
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
    bool isActive = true,
    String? department,
    String? specialization,
    String? productionRole,
    String? supervisorId,
    Map<String, dynamic>? roleData,
  }) async {
    // Use unified user service to register with admin role
    await _userService.register(
      email: email,
      password: password,
      fullName: fullName,
      phoneNumber: phoneNumber,
      role: role,
      isActive: isActive,
      department: department,
      specialization: specialization,
      productionRole: productionRole,
      supervisorId: supervisorId,
      roleData: roleData,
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

  // Get dashboard statistics
  Future<Map<String, dynamic>> getDashboardStats() async {
    try {
      // Get all orders with status and payment info
      final allOrdersResponse = await _supabase
          .from('orders')
          .select('id, status, payment_status, total_amount, created_at');
      final allOrders = List<Map<String, dynamic>>.from(allOrdersResponse);
      
      final totalOrders = allOrders.length;
      
      // Calculate pending orders (pending, processing, confirmed statuses)
      final pendingOrders = allOrders.where((order) {
        final status = order['status'] as String?;
        return status == 'pending' || status == 'processing' || status == 'confirmed';
      }).length;

      // Calculate total revenue from actual paid payments (not order totals)
      // This ensures we only count money actually received, especially for installments
      double totalRevenue = 0.0;
      try {
        // Get all paid payments (full payments only - exclude installments to avoid double counting)
        final paidPayments = await _supabase
            .from('payments')
            .select('amount, payment_type, payment_status')
            .inFilter('payment_status', ['paid', 'completed', 'verified']);
        
        for (var payment in paidPayments) {
          final paymentType = payment['payment_type'] as String?;
          // Only count full payments here (installments are counted separately below)
          if (paymentType == null || paymentType == 'full') {
            final amount = payment['amount'];
            if (amount != null) {
              totalRevenue += (amount is num) ? amount.toDouble() : double.tryParse(amount.toString()) ?? 0.0;
            }
          }
        }

        // Count all paid installments (this includes the first installment for installment payments)
        final paidInstallments = await _supabase
            .from('payment_installments')
            .select('amount')
            .eq('status', 'paid');
        
        for (var installment in paidInstallments) {
          final amount = installment['amount'];
          if (amount != null) {
            totalRevenue += (amount is num) ? amount.toDouble() : double.tryParse(amount.toString()) ?? 0.0;
          }
        }
      } catch (e) {
        debugPrint('Error calculating revenue from payments: $e');
        // Fallback to old method if payments table query fails
        for (var order in allOrders) {
          if (order['payment_status'] == 'paid') {
            final amount = order['total_amount'];
            if (amount != null) {
              totalRevenue += (amount is num) ? amount.toDouble() : double.tryParse(amount.toString()) ?? 0.0;
            }
          }
        }
      }

      // Get total users (customers) count - filter by role = 'customer'
      final usersResponse = await _supabase
          .from('users')
          .select('id, created_at, role')
          .eq('role', 'customer');
      final allUsers = List<Map<String, dynamic>>.from(usersResponse);
      final totalUsers = allUsers.length;

      // Get last month's date for comparison
      final lastMonth = DateTime.now().subtract(const Duration(days: 30));

      // Calculate last month's revenue from actual paid payments
      double lastMonthRevenue = 0.0;
      try {
        // Get paid full payments from last month (exclude installments to avoid double counting)
        final lastMonthPayments = await _supabase
            .from('payments')
            .select('amount, paid_at, payment_status, payment_type')
            .inFilter('payment_status', ['paid', 'completed', 'verified'])
            .not('paid_at', 'is', null);
        
        for (var payment in lastMonthPayments) {
          final paymentType = payment['payment_type'] as String?;
          // Only count full payments here
          if (paymentType == null || paymentType == 'full') {
            final paidAt = payment['paid_at'] as String?;
            if (paidAt != null) {
              try {
                final paymentDate = DateTime.parse(paidAt);
                if (paymentDate.isBefore(lastMonth)) {
                  final amount = payment['amount'];
                  if (amount != null) {
                    lastMonthRevenue += (amount is num) ? amount.toDouble() : double.tryParse(amount.toString()) ?? 0.0;
                  }
                }
              } catch (e) {
                // Skip invalid dates
              }
            }
          }
        }

        // Get paid installments from last month
        final lastMonthInstallments = await _supabase
            .from('payment_installments')
            .select('amount, paid_at')
            .eq('status', 'paid')
            .not('paid_at', 'is', null);
        
        for (var installment in lastMonthInstallments) {
          final paidAt = installment['paid_at'] as String?;
          if (paidAt != null) {
            try {
              final paymentDate = DateTime.parse(paidAt);
              if (paymentDate.isBefore(lastMonth)) {
                final amount = installment['amount'];
                if (amount != null) {
                  lastMonthRevenue += (amount is num) ? amount.toDouble() : double.tryParse(amount.toString()) ?? 0.0;
                }
              }
            } catch (e) {
              // Skip invalid dates
            }
          }
        }
      } catch (e) {
        debugPrint('Error calculating last month revenue from payments: $e');
        // Fallback to old method
        for (var order in allOrders) {
          final createdAt = order['created_at'] as String?;
          if (createdAt != null) {
            try {
              final orderDate = DateTime.parse(createdAt);
              if (orderDate.isBefore(lastMonth) && order['payment_status'] == 'paid') {
                final amount = order['total_amount'];
                if (amount != null) {
                  lastMonthRevenue += (amount is num) ? amount.toDouble() : double.tryParse(amount.toString()) ?? 0.0;
                }
              }
            } catch (e) {
              // Skip invalid dates
            }
          }
        }
      }

      // Calculate revenue percentage change
      double revenueChange = 0.0;
      if (lastMonthRevenue > 0) {
        revenueChange = ((totalRevenue - lastMonthRevenue) / lastMonthRevenue) * 100;
      } else if (totalRevenue > 0) {
        revenueChange = 100.0;
      }

      // Calculate last month's orders count
      int lastMonthOrders = 0;
      for (var order in allOrders) {
        final createdAt = order['created_at'] as String?;
        if (createdAt != null) {
          try {
            final orderDate = DateTime.parse(createdAt);
            if (orderDate.isBefore(lastMonth)) {
              lastMonthOrders++;
            }
          } catch (e) {
            // Skip invalid dates
          }
        }
      }

      // Calculate orders percentage change
      double ordersChange = 0.0;
      if (lastMonthOrders > 0) {
        ordersChange = ((totalOrders - lastMonthOrders) / lastMonthOrders) * 100;
      } else if (totalOrders > 0) {
        ordersChange = 100.0;
      }

      // Calculate last month's users count
      int lastMonthUsers = 0;
      for (var user in allUsers) {
        final createdAt = user['created_at'] as String?;
        if (createdAt != null) {
          try {
            final userDate = DateTime.parse(createdAt);
            if (userDate.isBefore(lastMonth)) {
              lastMonthUsers++;
            }
          } catch (e) {
            // Skip invalid dates
          }
        }
      }

      // Calculate users percentage change
      double usersChange = 0.0;
      if (lastMonthUsers > 0) {
        usersChange = ((totalUsers - lastMonthUsers) / lastMonthUsers) * 100;
      } else if (totalUsers > 0) {
        usersChange = 100.0;
      }

      return {
        'totalOrders': totalOrders,
        'pendingOrders': pendingOrders,
        'totalUsers': totalUsers,
        'totalRevenue': totalRevenue,
        'ordersChange': ordersChange,
        'usersChange': usersChange,
        'revenueChange': revenueChange,
      };
    } catch (e) {
      // Log error for debugging
      debugPrint('Error fetching dashboard stats: $e');
      // Return default values on error
      return {
        'totalOrders': 0,
        'pendingOrders': 0,
        'totalUsers': 0,
        'totalRevenue': 0.0,
        'ordersChange': 0.0,
        'usersChange': 0.0,
        'revenueChange': 0.0,
      };
    }
  }
}
