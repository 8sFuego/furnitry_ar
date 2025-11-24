import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'welcome_screen.dart';
import 'profile_screen.dart';
import 'addresses_list_screen.dart';
import 'browse_screen.dart';
import 'cart_screen.dart';
import 'checkout_screen.dart';
import 'orders_list_screen.dart';
import 'chat_list_screen.dart';
import 'returns_list_screen.dart';
import 'stock_requests_list_screen.dart';
import 'custom_designs_list_screen.dart';
import 'ar_settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _authService = AuthService();
  Map<String, dynamic>? _userProfile;
  bool _isLoadingProfile = true;

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  Future<void> _loadUserProfile() async {
    try {
      final profile = await _authService.getCustomerProfile();
      setState(() {
        _userProfile = profile;
        _isLoadingProfile = false;
      });
      
      // If profile doesn't exist, it's okay - user can still use the app
      // The profile might be created later or the user might need to complete registration
      if (profile == null) {
        debugPrint('Warning: User profile not found in database');
      }
    } catch (e) {
      debugPrint('Error loading user profile: $e');
      setState(() {
        _isLoadingProfile = false;
      });
      // Don't show error to user - allow them to use the app
      // Profile might be missing due to database issues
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
        await _authService.signOut();
        if (mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const WelcomeScreen()),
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

  void _showComingSoon(String featureName) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$featureName feature coming soon!'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _authService.currentUser;
    final userName = _userProfile?['full_name'] as String? ?? 
                     user?.email?.split('@')[0] ?? 
                     'User';

    return PopScope(
      canPop: false, // Prevent back button navigation
      onPopInvoked: (didPop) {
        // If back button is pressed, do nothing (user must logout)
        if (didPop) {
          // This shouldn't happen, but just in case
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('FurniTry AR'),
          automaticallyImplyLeading: false, // Disable back arrow
          actions: [
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: _handleLogout,
              tooltip: 'Logout',
            ),
          ],
        ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.brown.shade50,
              Colors.brown.shade100,
              Colors.white,
            ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Welcome Card
                Card(
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.brown.shade100,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.person,
                                color: Colors.brown.shade700,
                                size: 32,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Welcome back!',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  _isLoadingProfile
                                      ? SizedBox(
                                          height: 24,
                                          width: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor: AlwaysStoppedAnimation<Color>(
                                              Colors.brown.shade700,
                                            ),
                                          ),
                                        )
                                      : Text(
                                          userName,
                                          style: TextStyle(
                                            fontSize: 24,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.brown.shade700,
                                          ),
                                        ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (user?.email != null) ...[
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Icon(
                                Icons.email,
                                size: 16,
                                color: Colors.grey.shade600,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  user!.email!,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey.shade600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Shopping Section
                _buildSectionHeader('Shopping', Icons.shopping_bag),
                const SizedBox(height: 12),
                _buildActionCard(
                  icon: Icons.search,
                  title: 'Browse & Search Furniture',
                  description: 'Explore our furniture catalog',
                  color: Colors.brown.shade700,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const BrowseScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                _buildActionCard(
                  icon: Icons.view_in_ar,
                  title: 'View Furniture in AR',
                  description: 'Experience furniture in augmented reality',
                  color: Colors.brown.shade600,
                  onTap: () => _showComingSoon('AR View'),
                ),
                const SizedBox(height: 12),
                _buildActionCard(
                  icon: Icons.shopping_cart,
                  title: 'My Cart',
                  description: 'Manage your shopping cart',
                  color: Colors.brown.shade500,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const CartScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                _buildActionCard(
                  icon: Icons.payment,
                  title: 'Checkout',
                  description: 'Complete your purchase',
                  color: Colors.brown.shade400,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const CheckoutScreen(),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 24),

                // Orders Section
                _buildSectionHeader('Orders', Icons.receipt_long),
                const SizedBox(height: 12),
                _buildActionCard(
                  icon: Icons.track_changes,
                  title: 'Track Orders & Payments',
                  description: 'View order status and payment history',
                  color: Colors.blue.shade700,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const OrdersListScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                _buildActionCard(
                  icon: Icons.assignment_return,
                  title: 'Request Return/Refund',
                  description: 'Return items or request refunds',
                  color: Colors.orange.shade700,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ReturnsListScreen(),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 24),

                // Product Interaction Section
                _buildSectionHeader('Product Interaction', Icons.star_outline),
                const SizedBox(height: 12),
                _buildActionCard(
                  icon: Icons.rate_review,
                  title: 'Rate & Review Products',
                  description: 'Share your experience with products',
                  color: Colors.amber.shade700,
                  onTap: () => _showComingSoon('Reviews & Ratings'),
                ),
                const SizedBox(height: 12),
                _buildActionCard(
                  icon: Icons.notifications_active,
                  title: 'Stock Notifications',
                  description: 'Get notified when out-of-stock items are available',
                  color: Colors.green.shade700,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const StockRequestsListScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                _buildActionCard(
                  icon: Icons.design_services,
                  title: 'Submit Custom Design',
                  description: 'Request custom furniture design',
                  color: Colors.purple.shade700,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const CustomDesignsListScreen(),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 24),

                // Communication Section
                _buildSectionHeader('Communication', Icons.chat_bubble_outline),
                const SizedBox(height: 12),
                _buildActionCard(
                  icon: Icons.chat,
                  title: 'Chat with Shop Owner',
                  description: 'Get help and support',
                  color: Colors.teal.shade700,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ChatListScreen(),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 24),

                // Account & Settings Section
                _buildSectionHeader('Account & Settings', Icons.settings),
                const SizedBox(height: 12),
                _buildActionCard(
                  icon: Icons.person_outline,
                  title: 'Manage Profile',
                  description: 'Update your account information',
                  color: Colors.indigo.shade700,
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ProfileScreen(),
                      ),
                    );
                    _loadUserProfile();
                  },
                ),
                const SizedBox(height: 12),
                _buildActionCard(
                  icon: Icons.location_on,
                  title: 'Manage Addresses',
                  description: 'Add, edit, or delete your addresses',
                  color: Colors.blue.shade700,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AddressesListScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                _buildActionCard(
                  icon: Icons.tune,
                  title: 'AR Settings',
                  description: 'Toggle obstacle detection and AR preferences',
                  color: Colors.cyan.shade700,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ARSettingsScreen(),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: Colors.brown.shade700, size: 24),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.brown.shade700,
          ),
        ),
      ],
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String description,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.brown.shade700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                size: 16,
                color: Colors.grey.shade400,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
