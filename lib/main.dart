import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config/supabase_config.dart';
import 'services/deep_link_service.dart';
import 'services/session_service.dart';
import 'screens/welcome_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/forgot_password_screen.dart';
import 'screens/set_new_password_screen.dart';
import 'screens/home_screen.dart';
import 'screens/addresses_list_screen.dart';
import 'screens/address_form_screen.dart';
import 'screens/admin/admin_login_screen.dart';
import 'screens/admin/admin_home_screen.dart';
import 'screens/admin/users_management_screen.dart';
import 'screens/admin/furniture_management_screen.dart';
import 'screens/admin/materials_management_screen.dart';
import 'screens/admin/finishes_management_screen.dart';
import 'screens/admin/fabrics_management_screen.dart';
import 'screens/admin/add_ons_management_screen.dart';
import 'screens/admin/custom_designs_management_screen.dart';
import 'screens/admin/orders_management_screen.dart';
import 'screens/admin/payments_management_screen.dart';
import 'screens/admin/payment_qr_codes_management_screen.dart';
import 'screens/admin/warranties_management_screen.dart';
import 'screens/admin/shipping_management_screen.dart';
import 'screens/quality_controller/quality_controller_home_screen.dart';
import 'screens/quality_controller/quality_items_list_screen.dart';
import 'screens/quality_controller/quality_status_update_screen.dart';
import 'screens/quality_controller/quality_approval_screen.dart';
import 'screens/production/production_home_screen.dart';
import 'screens/production/production_orders_list_screen.dart';
import 'screens/production/production_status_update_screen.dart';
import 'screens/production/production_material_request_screen.dart';
import 'screens/delivery_driver/delivery_driver_home_screen.dart';
import 'screens/delivery_driver/delivery_assignments_list_screen.dart';
import 'screens/delivery_driver/delivery_status_update_screen.dart';
import 'screens/delivery_driver/delivery_proof_screen.dart';
import 'screens/profile_management_screen.dart';
import 'services/auth_service.dart';
import 'services/user_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables from .env file
  try {
    await dotenv.load(fileName: '.env');
  } catch (e) {
    debugPrint('Warning: Could not load .env file: $e');
    debugPrint('Please make sure .env file exists in the root directory.');
  }

  // Route to web app (admin/roles) or mobile app (customers)
  // Initialize Supabase BEFORE runApp() for web (no native plugins needed)
  // For mobile, initialize after runApp() to ensure plugins are registered
  if (kIsWeb) {
    // Initialize Supabase for web BEFORE running the app
    await _initializeSupabase();
    runApp(const AdminWebApp());
  } else {
    runApp(const CustomerMobileApp());
    // Initialize Supabase for mobile after a short delay to let plugins register
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 500), () {
        _initializeSupabase();
      });
    });
  }
}

// Initialize Supabase asynchronously without blocking app startup
Future<void> _initializeSupabase() async {
  try {
    await Supabase.initialize(
      url: SupabaseConfig.supabaseUrl,
      anonKey: SupabaseConfig.supabaseAnonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
        autoRefreshToken: true,
      ),
    );
    debugPrint('Supabase initialized successfully');
  } catch (e) {
    debugPrint('Error initializing Supabase: $e');
    // Don't rethrow - allow app to start and retry later
    // Services will handle gracefully when Supabase isn't available
    // Retry after a longer delay
    Future.delayed(const Duration(seconds: 2), () {
      _initializeSupabase();
    });
  }
}

// Customer Mobile App (Android)
class CustomerMobileApp extends StatefulWidget {
  const CustomerMobileApp({super.key});

  @override
  State<CustomerMobileApp> createState() => _CustomerMobileAppState();
}

class _CustomerMobileAppState extends State<CustomerMobileApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _deepLinkService = DeepLinkService();
  final _sessionService = SessionService();

  bool _hasReceivedPasswordResetLink = false;

  @override
  void initState() {
    super.initState();
    _initializeServices();
  }

  @override
  void dispose() {
    _deepLinkService.dispose();
    _sessionService.dispose();
    super.dispose();
  }

  Future<void> _initializeServices() async {
    // Wait for Supabase to be initialized before initializing services
    await _waitForSupabaseToInitialize();

    // Initialize session service first
    _sessionService.initialize();

    // Initialize deep link service
    _deepLinkService.initialize();

    // Check if we already received a password reset link (from initial link)
    _hasReceivedPasswordResetLink =
        _deepLinkService.hasReceivedPasswordResetLink;

    // Listen to deep link stream - track when we receive a password reset link
    _deepLinkService.deepLinkStream.listen((uri) {
      if (_deepLinkService.isPasswordResetLink(uri)) {
        debugPrint('Password reset deep link detected: $uri');
        _hasReceivedPasswordResetLink = true;
        // The session service will handle the navigation via auth state changes
      }
    });

    // Listen to session state changes - only navigate if we received a password reset link
    _sessionService.sessionStream.listen((sessionState) {
      // Only navigate if we actually received a password reset link
      if (sessionState is SessionStatePasswordRecovery &&
          _hasReceivedPasswordResetLink) {
        debugPrint(
          'Password recovery session detected, navigating to set new password screen',
        );
        _navigateToSetPassword();
      }
    });
  }

  Future<void> _waitForSupabaseToInitialize() async {
    const maxWaitTime = Duration(seconds: 10);
    const checkInterval = Duration(milliseconds: 300);
    final startTime = DateTime.now();

    while (DateTime.now().difference(startTime) < maxWaitTime) {
      try {
        // Try to access Supabase to check if it's initialized
        final client = Supabase.instance.client;
        // Try a simple operation to verify it's really ready
        client.auth.currentSession;
        debugPrint('Supabase is ready for service initialization');
        return;
      } catch (e) {
        // Supabase not ready yet, wait and retry
        await Future.delayed(checkInterval);
      }
    }

    // If we get here, Supabase didn't initialize in time
    debugPrint(
      'Warning: Supabase not initialized after waiting ${maxWaitTime.inSeconds} seconds for services',
    );
    // Continue anyway - services will handle errors gracefully
  }

  void _navigateToSetPassword() {
    // Ensure the widget tree is ready
    WidgetsBinding.instance.ensureVisualUpdate();

    // Use multiple callbacks to ensure navigation happens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Add a small delay to ensure the app is fully ready
      Future.delayed(const Duration(milliseconds: 100), () {
        final navigator = _navigatorKey.currentState;
        if (navigator != null && navigator.mounted) {
          debugPrint('Navigating to set new password screen');
          navigator.pushNamedAndRemoveUntil(
            '/set-new-password',
            (route) => false,
          );
        } else {
          debugPrint('Navigator not ready, retrying...');
          // Retry after a longer delay
          Future.delayed(const Duration(milliseconds: 500), () {
            _navigateToSetPassword();
          });
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'FurniTry AR',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.brown,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          filled: true,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
      home: const CustomerAuthWrapper(),
      routes: {
        '/welcome': (context) => const WelcomeScreen(),
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/forgot-password': (context) => const ForgotPasswordScreen(),
        '/set-new-password': (context) {
          final args =
              ModalRoute.of(context)!.settings.arguments
                  as Map<String, dynamic>?;
          return SetNewPasswordScreen(
            accessToken: args?['accessToken'],
            refreshToken: args?['refreshToken'],
            type: args?['type'],
          );
        },
        '/home': (context) => const HomeScreen(),
        '/addresses': (context) => const AddressesListScreen(),
        '/address/add': (context) => const AddressFormScreen(),
        '/address/edit': (context) {
          final address =
              ModalRoute.of(context)!.settings.arguments
                  as Map<String, dynamic>?;
          return AddressFormScreen(address: address);
        },
        '/profile': (context) => const ProfileManagementScreen(),
        
        // Delivery Driver routes (for mobile app)
        '/delivery-driver/assignments': (context) =>
            const DeliveryAssignmentsListScreen(),
        '/delivery-driver/update-status': (context) =>
            const DeliveryAssignmentsListScreen(), // Redirects to assignments list
        '/delivery-driver/proof': (context) =>
            const DeliveryProofScreen(),
      },
    );
  }
}

// Mobile Role-Based Home - Routes users to appropriate dashboard based on role
class MobileRoleBasedHome extends StatefulWidget {
  const MobileRoleBasedHome({super.key});

  @override
  State<MobileRoleBasedHome> createState() => _MobileRoleBasedHomeState();
}

class _MobileRoleBasedHomeState extends State<MobileRoleBasedHome> {
  final _userService = UserService();
  bool _isCheckingRole = true;
  String? _userRole;

  @override
  void initState() {
    super.initState();
    _checkUserRole();
  }

  Future<void> _checkUserRole() async {
    try {
      final role = await _userService.getCurrentUserRole();
      if (mounted) {
        setState(() {
          _userRole = role;
          _isCheckingRole = false;
        });
      }
    } catch (e) {
      debugPrint('Error checking user role: $e');
      if (mounted) {
        setState(() {
          _isCheckingRole = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingRole) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text('Loading...', style: Theme.of(context).textTheme.bodyLarge),
            ],
          ),
        ),
      );
    }

    // Route to appropriate home screen based on role
    switch (_userRole) {
      case 'delivery_driver':
        return const DeliveryDriverHomeScreen();
      case 'customer':
      default:
        return const HomeScreen();
    }
  }
}

// Customer Mobile App Auth Wrapper
class CustomerAuthWrapper extends StatefulWidget {
  const CustomerAuthWrapper({super.key});

  @override
  State<CustomerAuthWrapper> createState() => _CustomerAuthWrapperState();
}

class _CustomerAuthWrapperState extends State<CustomerAuthWrapper> {
  AuthService? _authService;
  bool _isCheckingSession = true;
  bool _isSupabaseReady = false;

  @override
  void initState() {
    super.initState();
    _checkSessionState();
  }

  Future<void> _checkSessionState() async {
    // Wait for Supabase to be initialized
    await _waitForSupabase();

    // Now create AuthService after Supabase is ready
    if (mounted) {
      setState(() {
        _authService = AuthService();
        _isSupabaseReady = true;
        _isCheckingSession = false;
      });
    }
  }

  Future<void> _waitForSupabase() async {
    const maxWaitTime = Duration(seconds: 10);
    const checkInterval = Duration(milliseconds: 300);
    final startTime = DateTime.now();

    while (DateTime.now().difference(startTime) < maxWaitTime) {
      try {
        // Try to access Supabase to check if it's initialized
        final client = Supabase.instance.client;
        // Try a simple operation to verify it's really ready
        client.auth.currentSession;
        debugPrint('Supabase is ready in CustomerAuthWrapper');
        return;
      } catch (e) {
        // Supabase not ready yet, wait and retry
        await Future.delayed(checkInterval);
      }
    }

    // If we get here, Supabase didn't initialize in time
    debugPrint(
      'Warning: Supabase not initialized after waiting ${maxWaitTime.inSeconds} seconds',
    );
    // Continue anyway - will show welcome screen
  }

  @override
  Widget build(BuildContext context) {
    final bool isNotReady = _isCheckingSession || !_isSupabaseReady || _authService == null;
    if (isNotReady) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text('Loading...', style: Theme.of(context).textTheme.bodyLarge),
            ],
          ),
        ),
      );
    }

    // Check if user is already logged in - route based on role
    try {
      final bool isLoggedIn = _authService!.isLoggedIn;
      if (isLoggedIn) {
        return const MobileRoleBasedHome();
      }
    } catch (e) {
      debugPrint('Error checking login status: $e');
      // Fallback to WelcomeScreen if there's an error
      return const WelcomeScreen();
    }

    // Show welcome screen if not logged in
    return const WelcomeScreen();
  }
}

// Web App Auth Wrapper (Admin/Roles)
class WebAuthWrapper extends StatefulWidget {
  const WebAuthWrapper({super.key});

  @override
  State<WebAuthWrapper> createState() => _WebAuthWrapperState();
}

class _WebAuthWrapperState extends State<WebAuthWrapper> {
  final _userService = UserService();
  bool _isChecking = true;
  String? _userRole;
  bool _isSupabaseReady = false;

  @override
  void initState() {
    super.initState();
    _checkUserRole();
  }

  Future<void> _checkUserRole() async {
    // Wait for Supabase to be initialized
    await _waitForSupabase();

    if (mounted) {
      try {
        final currentUser = Supabase.instance.client.auth.currentUser;
        if (currentUser != null) {
          final role = await _userService.getCurrentUserRole();
          setState(() {
            _userRole = role;
            _isChecking = false;
          });
        } else {
          setState(() {
            _isChecking = false;
          });
        }
      } catch (e) {
        debugPrint('Error checking user role: $e');
        setState(() {
          _isChecking = false;
        });
      }
    }
  }

  Future<void> _waitForSupabase() async {
    const maxWaitTime = Duration(seconds: 10);
    const checkInterval = Duration(milliseconds: 300);
    final startTime = DateTime.now();

    while (DateTime.now().difference(startTime) < maxWaitTime) {
      try {
        // Try to access Supabase to check if it's initialized
        final client = Supabase.instance.client;
        // Try a simple operation to verify it's really ready
        client.auth.currentSession;
        if (mounted) {
          setState(() {
            _isSupabaseReady = true;
          });
        }
        debugPrint('Supabase is ready in WebAuthWrapper');
        return;
      } catch (e) {
        // Supabase not ready yet, wait and retry
        await Future.delayed(checkInterval);
      }
    }

    // If we get here, Supabase didn't initialize in time
    debugPrint(
      'Warning: Supabase not initialized after waiting ${maxWaitTime.inSeconds} seconds in WebAuthWrapper',
    );
    // Continue anyway - will show login screen
    if (mounted) {
      setState(() {
        _isSupabaseReady = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking || !_isSupabaseReady) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    try {
      final currentUser = Supabase.instance.client.auth.currentUser;
      if (currentUser != null && _userRole != null) {
        // Route to appropriate home screen based on role
        switch (_userRole) {
          case 'admin':
          case 'super_admin':
            return const AdminHomeScreen();
          case 'quality_controller':
            return const QualityControllerHomeScreen();
          case 'production_team':
            return const ProductionHomeScreen();
          case 'delivery_driver':
            return const DeliveryDriverHomeScreen();
          default:
            // Unknown role, show login
            return const AdminLoginScreen();
        }
      }
      return const AdminLoginScreen();
    } catch (e) {
      debugPrint('Error accessing Supabase in WebAuthWrapper build: $e');
      return const AdminLoginScreen();
    }
  }
}

// Web App - Admin/Roles Portal
class AdminWebApp extends StatelessWidget {
  const AdminWebApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FurniTry AR - Admin Portal',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.brown,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          filled: true,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
      home: const WebAuthWrapper(),

      routes: {
        '/admin/login': (context) => const AdminLoginScreen(),

        '/admin/home': (context) => const AdminHomeScreen(),

        '/admin/users': (context) => const UsersManagementScreen(),

        '/admin/furniture': (context) => const FurnitureManagementScreen(),

        '/admin/materials': (context) => const MaterialsManagementScreen(),

        '/admin/finishes': (context) => const FinishesManagementScreen(),

        '/admin/fabrics': (context) => const FabricsManagementScreen(),

        '/admin/add-ons': (context) => const AddOnsManagementScreen(),

        '/admin/custom-designs': (context) =>
            const CustomDesignsManagementScreen(),

        '/admin/orders': (context) {
          final args = ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;
          return OrdersManagementScreen(
            initialStatusFilter: args?['status'],
          );
        },

        '/admin/payments': (context) => const PaymentsManagementScreen(),

        '/admin/payment-qr-codes': (context) =>
            const PaymentQRCodesManagementScreen(),

        '/admin/warranties': (context) => const WarrantiesManagementScreen(),

        '/admin/shipping': (context) => const ShippingManagementScreen(),

        // Quality Controller routes
        '/quality-controller/home': (context) =>
            const QualityControllerHomeScreen(),

        '/quality-controller/items': (context) =>
            const QualityItemsListScreen(),

        '/quality-controller/update-status': (context) =>
            const QualityStatusUpdateScreen(),

        '/quality-controller/approve': (context) =>
            const QualityApprovalScreen(),

        // Production Team routes
        '/production/home': (context) => const ProductionHomeScreen(),

        '/production/orders': (context) => const ProductionOrdersListScreen(),

        '/production/update-status': (context) =>
            const ProductionStatusUpdateScreen(),

        '/production/request-materials': (context) =>
            const ProductionMaterialRequestScreen(),

        // Delivery Driver routes
        '/delivery-driver/home': (context) => const DeliveryDriverHomeScreen(),

        '/delivery-driver/assignments': (context) =>
            const DeliveryAssignmentsListScreen(),

        '/delivery-driver/update-status': (context) =>
            const DeliveryStatusUpdateScreen(),

        '/delivery-driver/proof': (context) => const DeliveryProofScreen(),

        // Profile route for all roles
        '/profile': (context) => const ProfileManagementScreen(),
      },
    );
  }
}
