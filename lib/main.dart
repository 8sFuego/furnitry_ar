import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config/supabase_config.dart';
import 'screens/welcome_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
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

  // Initialize Supabase with values from .env
  try {
    await Supabase.initialize(
      url: SupabaseConfig.supabaseUrl,
      anonKey: SupabaseConfig.supabaseAnonKey,
    );
  } catch (e) {
    debugPrint('Error initializing Supabase: $e');
    rethrow;
  }

  // Route to web app (admin/roles) or mobile app (customers)
  if (kIsWeb) {
    runApp(const AdminWebApp());
  } else {
    runApp(const CustomerMobileApp());
  }
}

// Customer Mobile App (Android)
class CustomerMobileApp extends StatelessWidget {
  const CustomerMobileApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FurniTry AR',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.brown,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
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
        '/home': (context) => const HomeScreen(),
        '/addresses': (context) => const AddressesListScreen(),
        '/address/add': (context) => const AddressFormScreen(),
        '/address/edit': (context) {
          final address = ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;
          return AddressFormScreen(address: address);
        },
        '/profile': (context) => const ProfileManagementScreen(),
      },
    );
  }
}

// Customer Mobile App Auth Wrapper
class CustomerAuthWrapper extends StatelessWidget {
  const CustomerAuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();

    // Check if user is already logged in
    if (authService.isLoggedIn) {
      return const HomeScreen();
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

  @override
  void initState() {
    super.initState();
    _checkUserRole();
  }

  Future<void> _checkUserRole() async {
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
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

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
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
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
        '/admin/custom-designs': (context) => const CustomDesignsManagementScreen(),
        '/admin/orders': (context) => const OrdersManagementScreen(),
        '/admin/payments': (context) => const PaymentsManagementScreen(),
        '/admin/payment-qr-codes': (context) => const PaymentQRCodesManagementScreen(),
        '/admin/shipping': (context) => const ShippingManagementScreen(),
        // Quality Controller routes
        '/quality-controller/home': (context) => const QualityControllerHomeScreen(),
        '/quality-controller/items': (context) => const QualityItemsListScreen(),
        '/quality-controller/update-status': (context) => const QualityStatusUpdateScreen(),
        '/quality-controller/approve': (context) => const QualityApprovalScreen(),
        // Production Team routes
        '/production/home': (context) => const ProductionHomeScreen(),
        '/production/orders': (context) => const ProductionOrdersListScreen(),
        '/production/update-status': (context) => const ProductionStatusUpdateScreen(),
        '/production/request-materials': (context) => const ProductionMaterialRequestScreen(),
        // Delivery Driver routes
        '/delivery-driver/home': (context) => const DeliveryDriverHomeScreen(),
        '/delivery-driver/assignments': (context) => const DeliveryAssignmentsListScreen(),
        '/delivery-driver/update-status': (context) => const DeliveryStatusUpdateScreen(),
        '/delivery-driver/proof': (context) => const DeliveryProofScreen(),
        // Profile route for all roles
        '/profile': (context) => const ProfileManagementScreen(),
      },
    );
  }
}
