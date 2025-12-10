import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../services/admin_service.dart';
import 'admin_login_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  final _adminService = AdminService();
  Map<String, dynamic>? _adminProfile;
  Map<String, dynamic>? _dashboardStats;
  bool _isLoading = true;
  int _selectedIndex = 0;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _loadAdminProfile();
    _loadDashboardStats();
  }

  Future<void> _loadAdminProfile() async {
    try {
      final profile = await _adminService.getAdminProfile();
      setState(() {
        _adminProfile = profile;
        if (_dashboardStats != null) {
          _isLoading = false;
        }
      });
    } catch (e) {
      if (_dashboardStats != null) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadDashboardStats() async {
    try {
      final stats = await _adminService.getDashboardStats();
      if (mounted) {
        setState(() {
          _dashboardStats = stats;
          if (_adminProfile != null) {
            _isLoading = false;
          }
        });
      }
    } catch (e) {
      debugPrint('Error loading dashboard stats: $e');
      // Set default values if loading fails
      if (mounted) {
        setState(() {
          _dashboardStats = {
            'totalOrders': 0,
            'pendingOrders': 0,
            'totalUsers': 0,
            'totalRevenue': 0.0,
            'ordersChange': 0.0,
            'usersChange': 0.0,
            'revenueChange': 0.0,
          };
          if (_adminProfile != null) {
            _isLoading = false;
          }
        });
      }
    }
  }

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _adminService.logout();
        if (mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(
              builder: (context) => const AdminLoginScreen(),
            ),
            (route) => false,
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error logging out: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        body: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Colors.brown.shade700),
          ),
        ),
      );
    }

    final adminName = _adminProfile?['full_name'] as String? ?? 'Admin';
    final adminEmail = _adminProfile?['email'] as String? ?? '';
    final adminRole = _adminProfile?['role'] as String? ?? 'admin';

    return Scaffold(
      key: _scaffoldKey,
      body: Row(
        children: [
          // Sidebar Navigation
          _buildSidebar(adminName, adminEmail, adminRole),
          
          // Main Content Area
          Expanded(
            child: Column(
              children: [
                // Top Header
                _buildHeader(adminName),
                
                // Main Content
                Expanded(
                  child: _buildDashboardContent(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar(String name, String email, String role) {
    return Container(
      width: 260,
      color: const Color(0xFF1E293B), // Dark slate
      child: Column(
        children: [
          // Logo/Header
          Container(
            padding: const EdgeInsets.all(24),
            child: Row(
              children: [
                Icon(
                  Icons.admin_panel_settings,
                  color: Colors.white,
                  size: 28,
                ),
                const SizedBox(width: 12),
                const Text(
                  'FurniTry AR',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          
          const Divider(color: Color(0xFF334155), height: 1),
          
          // User Info
          Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: Colors.brown.shade400,
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : 'A',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            email,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.7),
                              fontSize: 12,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.brown.shade600,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    role.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          const Divider(color: Color(0xFF334155), height: 1),
          
          // Navigation Menu
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                _buildNavItem(
                  icon: Icons.dashboard_outlined,
                  selectedIcon: Icons.dashboard,
                  title: 'Dashboard',
                  index: 0,
                ),
                const SizedBox(height: 8),
                _buildNavItem(
                  icon: Icons.people_outline,
                  selectedIcon: Icons.people,
                  title: 'Users',
                  index: 1,
                  route: '/admin/users',
                ),
                _buildNavItem(
                  icon: Icons.inventory_2_outlined,
                  selectedIcon: Icons.inventory_2,
                  title: 'Furniture',
                  index: 2,
                  route: '/admin/furniture',
                ),
                _buildNavItem(
                  icon: Icons.construction_outlined,
                  selectedIcon: Icons.construction,
                  title: 'Materials',
                  index: 7,
                  route: '/admin/materials',
                ),
                _buildNavItem(
                  icon: Icons.format_paint_outlined,
                  selectedIcon: Icons.format_paint,
                  title: 'Finishes',
                  index: 8,
                  route: '/admin/finishes',
                ),
                _buildNavItem(
                  icon: Icons.checkroom_outlined,
                  selectedIcon: Icons.checkroom,
                  title: 'Fabrics',
                  index: 9,
                  route: '/admin/fabrics',
                ),
                _buildNavItem(
                  icon: Icons.add_circle_outline,
                  selectedIcon: Icons.add_circle,
                  title: 'Add-ons',
                  index: 10,
                  route: '/admin/add-ons',
                ),
                _buildNavItem(
                  icon: Icons.design_services_outlined,
                  selectedIcon: Icons.design_services,
                  title: 'Custom Designs',
                  index: 3,
                  route: '/admin/custom-designs',
                ),
                _buildNavItem(
                  icon: Icons.shopping_cart_outlined,
                  selectedIcon: Icons.shopping_cart,
                  title: 'Orders',
                  index: 4,
                  route: '/admin/orders',
                ),
                _buildNavItem(
                  icon: Icons.payment_outlined,
                  selectedIcon: Icons.payment,
                  title: 'Payments',
                  index: 5,
                  route: '/admin/payments',
                ),
                _buildNavItem(
                  icon: Icons.qr_code_outlined,
                  selectedIcon: Icons.qr_code,
                  title: 'Payment QR Codes',
                  index: 11,
                  route: '/admin/payment-qr-codes',
                ),
                _buildNavItem(
                  icon: Icons.verified_user_outlined,
                  selectedIcon: Icons.verified_user,
                  title: 'Warranties',
                  index: 12,
                  route: '/admin/warranties',
                ),
                _buildNavItem(
                  icon: Icons.local_shipping_outlined,
                  selectedIcon: Icons.local_shipping,
                  title: 'Shipping',
                  index: 6,
                  route: '/admin/shipping',
                ),
              ],
            ),
          ),
          
          const Divider(color: Color(0xFF334155), height: 1),
          
          // Logout Button
          Padding(
            padding: const EdgeInsets.all(8),
            child: ListTile(
              leading: const Icon(Icons.logout, color: Colors.white70, size: 20),
              title: const Text(
                'Logout',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                ),
              ),
              onTap: _handleLogout,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required IconData selectedIcon,
    required String title,
    required int index,
    String? route,
  }) {
    final isSelected = _selectedIndex == index;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: ListTile(
        leading: Icon(
          isSelected ? selectedIcon : icon,
          color: isSelected ? Colors.white : Colors.white70,
          size: 20,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.white70,
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        selected: isSelected,
        onTap: () {
          setState(() {
            _selectedIndex = index;
          });
          if (index == 0) {
            // Dashboard - refresh data when selected
            _loadDashboardStats();
            return;
          } else if (route != null) {
            Navigator.pushNamed(context, route);
          } else {
            _showComingSoon(title);
          }
        },
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        selectedTileColor: Colors.brown.shade700,
      ),
    );
  }

  Widget _buildHeader(String name) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Text(
            'Dashboard',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade900,
            ),
          ),
          const Spacer(),
          IconButton(
            icon: Icon(Icons.refresh, color: Colors.grey.shade700),
            onPressed: () {
              _loadDashboardStats();
            },
            tooltip: 'Refresh',
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(Icons.notifications_outlined, color: Colors.grey.shade700),
            onPressed: () {},
            tooltip: 'Notifications',
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            icon: CircleAvatar(
              radius: 16,
              backgroundColor: Colors.brown.shade400,
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : 'A',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'profile',
                child: Row(
                  children: [
                    Icon(Icons.person_outline, size: 20),
                    SizedBox(width: 12),
                    Text('Profile'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'settings',
                child: Row(
                  children: [
                    Icon(Icons.settings_outlined, size: 20),
                    SizedBox(width: 12),
                    Text('Settings'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, size: 20, color: Colors.red),
                    SizedBox(width: 12),
                    Text('Logout', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
            onSelected: (value) {
              if (value == 'logout') {
                _handleLogout();
              } else if (value == 'profile') {
                Navigator.pushNamed(context, '/profile');
              } else {
                _showComingSoon(value);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardContent() {
    return Container(
      color: const Color(0xFFF8FAFC),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Welcome Section
            Text(
              'Welcome back, ${_adminProfile?['full_name'] ?? 'Admin'}!',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Here\'s what\'s happening with your store today.',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 32),

            // Stats Grid
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Total Orders',
                    _formatNumber(_dashboardStats?['totalOrders'] ?? 0),
                    Icons.shopping_cart_outlined,
                    Colors.blue,
                    _formatPercentageChange(_dashboardStats?['ordersChange'] ?? 0.0, 'from last month'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildStatCard(
                    'Total Users',
                    _formatNumber(_dashboardStats?['totalUsers'] ?? 0),
                    Icons.people_outline,
                    Colors.green,
                    _formatPercentageChange(_dashboardStats?['usersChange'] ?? 0.0, 'from last month'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildStatCard(
                    'Revenue',
                    _formatCurrency(_dashboardStats?['totalRevenue'] ?? 0.0),
                    Icons.attach_money_outlined,
                    Colors.orange,
                    _formatPercentageChange(_dashboardStats?['revenueChange'] ?? 0.0, 'from last month'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: InkWell(
                    onTap: () {
                      Navigator.pushNamed(
                        context,
                        '/admin/orders',
                        arguments: {'status': 'pending_admin_approval'},
                      );
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: _buildStatCard(
                      'Pending Orders',
                      _formatNumber(_dashboardStats?['pendingOrders'] ?? 0),
                      Icons.pending_actions_outlined,
                      Colors.red,
                      '${_dashboardStats?['pendingOrders'] ?? 0} orders pending',
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 32),

            // Quick Actions
            Text(
              'Quick Actions',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade900,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                _buildQuickActionCard(
                  'Manage Users',
                  Icons.people_outlined,
                  Colors.blue,
                  () => Navigator.pushNamed(context, '/admin/users'),
                ),
                _buildQuickActionCard(
                  'Manage Furniture',
                  Icons.inventory_2_outlined,
                  Colors.green,
                  () => Navigator.pushNamed(context, '/admin/furniture'),
                ),
                _buildQuickActionCard(
                  'Custom Designs',
                  Icons.design_services_outlined,
                  Colors.purple,
                  () => Navigator.pushNamed(context, '/admin/custom-designs'),
                ),
                _buildQuickActionCard(
                  'View Orders',
                  Icons.shopping_cart_outlined,
                  Colors.orange,
                  () => Navigator.pushNamed(context, '/admin/orders'),
                ),
                _buildQuickActionCard(
                  'Payments',
                  Icons.payment_outlined,
                  Colors.teal,
                  () => Navigator.pushNamed(context, '/admin/payments'),
                ),
                _buildQuickActionCard(
                  'Shipping',
                  Icons.local_shipping_outlined,
                  Colors.indigo,
                  () => Navigator.pushNamed(context, '/admin/shipping'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
    String subtitle,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            value,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionCard(
    String title,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 180,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade900,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showComingSoon(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$feature feature coming soon!'),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _formatNumber(int number) {
    if (number >= 1000000) {
      return '${(number / 1000000).toStringAsFixed(1)}M';
    } else if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(1)}K';
    }
    return number.toString();
  }

  String _formatCurrency(double amount) {
    final formatted = amount.toStringAsFixed(2);
    final parts = formatted.split('.');
    final integerPart = parts[0];
    final decimalPart = parts.length > 1 ? parts[1] : '00';
    
    // Add thousand separators
    String formattedInteger = '';
    for (int i = integerPart.length - 1; i >= 0; i--) {
      formattedInteger = integerPart[i] + formattedInteger;
      if ((integerPart.length - i) % 3 == 0 && i > 0) {
        formattedInteger = ',' + formattedInteger;
      }
    }
    
    return '₱$formattedInteger.$decimalPart';
  }

  String _formatPercentageChange(double change, String suffix) {
    if (change == 0.0) {
      return 'No change $suffix';
    }
    final sign = change > 0 ? '+' : '';
    return '$sign${change.toStringAsFixed(1)}% $suffix';
  }
}
