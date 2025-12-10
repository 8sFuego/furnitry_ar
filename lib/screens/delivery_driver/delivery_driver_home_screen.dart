import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import '../../services/profile_service.dart';
import '../../services/delivery_service.dart';

class DeliveryDriverHomeScreen extends StatefulWidget {
  const DeliveryDriverHomeScreen({super.key});

  @override
  State<DeliveryDriverHomeScreen> createState() => _DeliveryDriverHomeScreenState();
}

class _DeliveryDriverHomeScreenState extends State<DeliveryDriverHomeScreen> {
  final _authService = AuthService();
  final _profileService = ProfileService();
  final _deliveryService = DeliveryService();
  Map<String, dynamic>? _profile;
  bool _isLoading = true;
  int _selectedIndex = 0;
  Map<String, dynamic>? _stats;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadStats();
  }

  Future<void> _loadProfile() async {
    debugPrint('[DeliveryDriverHomeScreen] Loading driver profile...');
    try {
      final profile = await _profileService.getProfile();
      debugPrint('[DeliveryDriverHomeScreen] Profile loaded: ${profile != null}');
      if (mounted) {
        setState(() {
          _profile = profile;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[DeliveryDriverHomeScreen] Error loading profile: $e');
      if (mounted) {
    setState(() {
          _profile = {
            'full_name': _authService.currentUser?.email?.split('@')[0] ?? 'Delivery Driver',
            'email': _authService.currentUser?.email ?? 'driver@furnitry.com'
          };
      _isLoading = false;
    });
      }
    }
  }

  Future<void> _loadStats() async {
    debugPrint('[DeliveryDriverHomeScreen] Loading delivery stats...');
    try {
      // Fetch ALL assignments (no status filter) to get accurate stats
      final allAssignments = await _deliveryService.getAssignments(status: null);
      
      // Calculate stats based on delivery assignment status (not order status)
      final stats = {
        'total': allAssignments.length,
        'ready': allAssignments.where((a) => a['status'] == 'assigned').length,
        'in_transit': allAssignments.where((a) => 
          ['picked_up', 'in_transit', 'out_for_delivery'].contains(a['status'])
        ).length,
        'delivered': allAssignments.where((a) => 
          ['delivered', 'completed'].contains(a['status'])
        ).length,
      };
      debugPrint('[DeliveryDriverHomeScreen] Stats loaded: $stats');
      debugPrint('[DeliveryDriverHomeScreen] Total assignments: ${allAssignments.length}');
      if (mounted) {
        setState(() {
          _stats = stats;
        });
      }
    } catch (e) {
      debugPrint('[DeliveryDriverHomeScreen] Error loading stats: $e');
      // Set default stats on error
      if (mounted) {
        setState(() {
          _stats = {
            'total': 0,
            'ready': 0,
            'in_transit': 0,
            'delivered': 0,
          };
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

    if (confirm == true && mounted) {
      try {
        await _authService.signOut();
        if (mounted) {
          Navigator.of(context).pushNamedAndRemoveUntil(
            '/welcome',
            (route) => false,
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error logging out: $e'),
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

    final name = _profile?['full_name'] as String? ?? 'Delivery Driver';
    final email = _profile?['email'] as String? ?? '';
    final isMobile = MediaQuery.of(context).size.width < 768;

    if (isMobile) {
      // Mobile layout with bottom navigation
      return Scaffold(
        appBar: AppBar(
          title: const Text('Delivery Dashboard'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () {
                _loadStats();
                _loadProfile();
              },
              tooltip: 'Refresh',
            ),
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: _handleLogout,
              tooltip: 'Logout',
            ),
          ],
        ),
        body: _buildDashboardContent(),
        bottomNavigationBar: _buildBottomNavigation(),
        drawer: _buildMobileDrawer(name, email),
      );
    } else {
      // Desktop layout with sidebar
      return Scaffold(
        body: Row(
          children: [
            // Sidebar Navigation
            _buildSidebar(name, email),
            
            // Main Content Area
            Expanded(
              child: Column(
                children: [
                  // Top Header
                  _buildHeader(name),
                  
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
  }

  Widget _buildSidebar(String name, String email) {
    return Container(
      width: 260,
      color: const Color(0xFF1E293B),
      child: Column(
        children: [
          // Logo/Header
          Container(
            padding: const EdgeInsets.all(24),
            child: Row(
              children: [
                Icon(
                  Icons.local_shipping_outlined,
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
                      backgroundColor: Colors.blue.shade400,
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : 'D',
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
                    color: Colors.blue.shade600,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'DELIVERY DRIVER',
                    style: TextStyle(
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
                  icon: Icons.assignment_outlined,
                  selectedIcon: Icons.assignment,
                  title: 'Assigned Deliveries',
                  index: 1,
                  route: '/delivery-driver/assignments',
                ),
                _buildNavItem(
                  icon: Icons.update_outlined,
                  selectedIcon: Icons.update,
                  title: 'Update Delivery Status',
                  index: 2,
                  route: '/delivery-driver/update-status',
                ),
                _buildNavItem(
                  icon: Icons.camera_alt_outlined,
                  selectedIcon: Icons.camera_alt,
                  title: 'Submit Proof of Delivery',
                  index: 3,
                  route: '/delivery-driver/proof',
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
            return;
          } else if (route != null) {
            Navigator.pushNamed(context, route);
          }
        },
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        selectedTileColor: Colors.blue.shade700,
      ),
    );
  }

  Widget _buildHeader(String name) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 16),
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
          Expanded(
            child: Text(
              'Delivery Dashboard',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade900,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            icon: Icon(Icons.notifications_outlined, color: Colors.grey.shade700),
            onPressed: () {},
            tooltip: 'Notifications',
          ),
          const SizedBox(width: 4),
          PopupMenuButton<String>(
            icon: CircleAvatar(
              radius: 16,
              backgroundColor: Colors.blue.shade400,
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : 'D',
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
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMobileDrawer(String name, String email) {
    return Drawer(
      child: Column(
        children: [
          // Header
          DrawerHeader(
            decoration: BoxDecoration(
              color: Colors.brown.shade700,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: Colors.white,
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : 'D',
                    style: TextStyle(
                      color: Colors.brown.shade700,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  email,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.8),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          // Menu Items
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                ListTile(
                  leading: const Icon(Icons.dashboard),
                  title: const Text('Dashboard'),
                  selected: _selectedIndex == 0,
                  onTap: () {
                    setState(() => _selectedIndex = 0);
                    Navigator.pop(context);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.assignment),
                  title: const Text('Assigned Deliveries'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.pushNamed(context, '/delivery-driver/assignments');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.update),
                  title: const Text('Update Delivery Status'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.pushNamed(context, '/delivery-driver/update-status');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.camera_alt),
                  title: const Text('Submit Proof of Delivery'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.pushNamed(context, '/delivery-driver/proof');
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.person),
                  title: const Text('Profile'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.pushNamed(context, '/profile');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.logout, color: Colors.red),
                  title: const Text('Logout', style: TextStyle(color: Colors.red)),
                  onTap: _handleLogout,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavigation() {
    return BottomNavigationBar(
      currentIndex: _selectedIndex,
      onTap: (index) {
        setState(() => _selectedIndex = index);
        switch (index) {
          case 0:
            // Dashboard - already here
            break;
          case 1:
            Navigator.pushNamed(context, '/delivery-driver/assignments');
            break;
          case 2:
            Navigator.pushNamed(context, '/delivery-driver/update-status');
            break;
          case 3:
            Navigator.pushNamed(context, '/delivery-driver/proof');
            break;
        }
      },
      type: BottomNavigationBarType.fixed,
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.dashboard),
          label: 'Dashboard',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.assignment),
          label: 'Deliveries',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.update),
          label: 'Update',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.camera_alt),
          label: 'Proof',
        ),
      ],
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
            Text(
              'Welcome back, ${_profile?['full_name'] ?? 'Delivery Driver'}!',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Manage your delivery assignments and track deliveries.',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 32),

            // Stats Cards
            if (_stats != null) ...[
              Text(
                'Delivery Overview',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade900,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard('Total', '${_stats!['total']}', Colors.blue),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildStatCard('Ready', '${_stats!['ready']}', Colors.orange),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildStatCard('In Transit', '${_stats!['in_transit']}', Colors.purple),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildStatCard('Delivered', '${_stats!['delivered']}', Colors.green),
                  ),
                ],
              ),
              const SizedBox(height: 32),
            ],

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
                  'View Assigned Deliveries',
                  Icons.assignment_outlined,
                  Colors.blue,
                  () {
                    debugPrint('[DeliveryDriverHomeScreen] Navigating to assignments list');
                    Navigator.pushNamed(context, '/delivery-driver/assignments');
                  },
                ),
                _buildQuickActionCard(
                  'Update Delivery Status',
                  Icons.update_outlined,
                  Colors.orange,
                  () {
                    debugPrint('[DeliveryDriverHomeScreen] Navigating to assignments list for status update');
                    Navigator.pushNamed(context, '/delivery-driver/assignments');
                  },
                ),
                _buildQuickActionCard(
                  'Submit Proof of Delivery',
                  Icons.camera_alt_outlined,
                  Colors.green,
                  () {
                    debugPrint('[DeliveryDriverHomeScreen] Navigating to proof submission screen');
                    Navigator.pushNamed(context, '/delivery-driver/proof');
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String value, Color color) {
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
          Text(
            value,
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: color,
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
        width: 200,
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
}

