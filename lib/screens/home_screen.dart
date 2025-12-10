import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/auth_service.dart';
import '../services/cart_service.dart';
import 'profile_screen.dart';
import 'addresses_list_screen.dart';
import 'browse_screen.dart';
import 'cart_screen.dart';
import 'orders_list_screen.dart';
import 'payments_list_screen.dart';
import 'chat_list_screen.dart';
import 'returns_list_screen.dart';
import 'stock_requests_list_screen.dart';
import 'custom_designs_list_screen.dart';
import 'warranties_list_screen.dart';
import 'ar_settings_screen.dart';
import 'orders_to_review_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _authService = AuthService();
  final _cartService = CartService();
  final _supabase = Supabase.instance.client;
  Map<String, dynamic>? _userProfile;
  bool _isLoadingProfile = true;
  int _cartItemCount = 0;
  RealtimeChannel? _cartChannel;

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
    _loadCartItemCount();
    _setupCartRealtimeListener();
  }

  @override
  void dispose() {
    _cartChannel?.unsubscribe();
    super.dispose();
  }

  Future<void> _setupCartRealtimeListener() async {
    try {
      final userId = _authService.currentUser?.id;
      if (userId == null) return;

      // Get cart ID first
      final cartId = await _cartService.getOrCreateCartId();
      
      // Set up realtime subscription for cart_items changes
      _cartChannel = _supabase
          .channel('cart_items_changes_$cartId')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'cart_items',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'cart_id',
              value: cartId,
            ),
            callback: (payload) {
              // Reload cart count when any change occurs
              _loadCartItemCount();
            },
          )
          .subscribe();

      debugPrint('Cart realtime listener set up');
    } catch (e) {
      debugPrint('Error setting up cart realtime listener: $e');
    }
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
      final errorString = e.toString();
      
      // Check if it's an authentication error (expired JWT)
      if (errorString.contains('JWT expired') || 
          errorString.contains('401') || 
          errorString.contains('Unauthorized') ||
          errorString.contains('PGRST303')) {
        debugPrint('Session expired while loading profile, signing out');
        // Sign out and redirect to welcome screen
        if (mounted) {
          try {
            await _authService.signOut();
            Navigator.of(context).pushNamedAndRemoveUntil('/welcome', (route) => false);
          } catch (signOutError) {
            debugPrint('Error signing out: $signOutError');
          }
        }
        return;
      }
      
      setState(() {
        _isLoadingProfile = false;
      });
      // Don't show error to user for other errors - allow them to use the app
      // Profile might be missing due to database issues
    }
  }

  Future<void> _loadCartItemCount() async {
    try {
      final count = await _cartService.getCartItemCount();
      if (mounted) {
        setState(() {
          _cartItemCount = count;
        });
      }
    } catch (e) {
      debugPrint('Error loading cart item count: $e');
      // Don't show error - just keep count at 0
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
          // Navigate to welcome screen and clear all previous routes
          Navigator.of(context).pushNamedAndRemoveUntil(
            '/welcome',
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
          leading: IconButton(
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(
                  Icons.shopping_cart_outlined,
                  size: 26,
                ),
                if (_cartItemCount > 0)
                  Positioned(
                    right: -8,
                    top: -8,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.red.shade600,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Theme.of(context).scaffoldBackgroundColor,
                          width: 2,
                        ),
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      child: Text(
                        _cartItemCount > 99 ? '99+' : _cartItemCount.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          height: 1.0,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const CartScreen(),
                ),
              ).then((_) {
                // Reload cart count when returning from cart screen
                _loadCartItemCount();
              });
            },
            tooltip: 'My Cart',
          ),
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
          color: Colors.grey.shade50,
        ),
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              // Welcome Section
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.brown.shade700,
                        Colors.brown.shade600,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.brown.withOpacity(0.25),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                        spreadRadius: 0,
                      ),
                    ],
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
                                color: Colors.white.withOpacity(0.25),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.4),
                                  width: 2,
                                ),
                              ),
                              child: const Icon(
                                Icons.person,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Welcome back',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.white.withOpacity(0.85),
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  _isLoadingProfile
                                      ? SizedBox(
                                          height: 24,
                                          width: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            valueColor: const AlwaysStoppedAnimation<Color>(
                                              Colors.white,
                                            ),
                                          ),
                                        )
                                      : Text(
                                          userName,
                                          style: const TextStyle(
                                            fontSize: 24,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                            letterSpacing: 0.2,
                                            height: 1.2,
                                          ),
                                        ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (user?.email != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.email_outlined,
                                  size: 16,
                                  color: Colors.white.withOpacity(0.9),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    user!.email!,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.white.withOpacity(0.9),
                                      fontWeight: FontWeight.w500,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // Shopping Section
              SliverToBoxAdapter(
                child: _buildSection(
                  context,
                  title: 'Shopping',
                  icon: Icons.shopping_bag,
                  children: [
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
                  ],
                ),
              ),

              // Orders Section
              SliverToBoxAdapter(
                child: _buildSection(
                  context,
                  title: 'Orders',
                  icon: Icons.receipt_long,
                  children: [
                    _buildActionCard(
                      icon: Icons.track_changes,
                      title: 'Track Orders',
                      description: 'View order status and tracking',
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
                      icon: Icons.payment,
                      title: 'Track Payments & Transactions',
                      description: 'View payment history and transactions',
                      color: Colors.green.shade700,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const PaymentsListScreen(),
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
                    const SizedBox(height: 12),
                    _buildActionCard(
                      icon: Icons.verified_user,
                      title: 'My Warranties',
                      description: 'View warranties and file claims',
                      color: Colors.teal.shade700,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const WarrantiesListScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),

              // Communication Section
              SliverToBoxAdapter(
                child: _buildSection(
                  context,
                  title: 'Communication',
                  icon: Icons.chat_bubble_outline,
                  children: [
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
                  ],
                ),
              ),

              // Product Interaction Section
              SliverToBoxAdapter(
                child: _buildSection(
                  context,
                  title: 'Product Interaction',
                  icon: Icons.star_outline,
                  children: [
                    _buildActionCard(
                      icon: Icons.rate_review,
                      title: 'Rate & Review Products',
                      description: 'Share your experience with products',
                      color: Colors.amber.shade700,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const OrdersToReviewScreen(),
                          ),
                        );
                      },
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
                  ],
                ),
              ),

              // Account & Settings Section
              SliverToBoxAdapter(
                child: _buildSection(
                  context,
                  title: 'Account & Settings',
                  icon: Icons.settings,
                  children: [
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
                  ],
                ),
              ),

              // Bottom padding
              const SliverToBoxAdapter(
                child: SizedBox(height: 24),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildSection(
    BuildContext context, {
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.brown.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  color: Colors.brown.shade700,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade800,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: children,
          ),
        ),
        const SizedBox(height: 24),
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
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.grey.shade200,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
                spreadRadius: 0,
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade900,
                        letterSpacing: -0.2,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                        height: 1.4,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Icon(
                Icons.chevron_right,
                color: Colors.grey.shade400,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
