import 'package:flutter/material.dart';
import 'package:email_validator/email_validator.dart';
import '../services/profile_service.dart';
import '../services/user_service.dart';
import '../services/auth_service.dart';
import 'addresses_list_screen.dart';

/// Unified profile management screen for all roles
class ProfileManagementScreen extends StatefulWidget {
  const ProfileManagementScreen({super.key});

  @override
  State<ProfileManagementScreen> createState() => _ProfileManagementScreenState();
}

class _ProfileManagementScreenState extends State<ProfileManagementScreen> {
  final _formKey = GlobalKey<FormState>();
  final _profileService = ProfileService();
  final _userService = UserService();
  final _authService = AuthService();
  
  Map<String, dynamic>? _profile;
  String? _userRole;
  bool _isLoading = true;
  bool _isEditing = false;
  bool _isSaving = false;
  bool _obscurePassword = true;

  // Controllers
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  
  // Role-specific controllers
  final _departmentController = TextEditingController(); // production_team
  final _licenseNumberController = TextEditingController(); // delivery_driver
  final _vehicleTypeController = TextEditingController(); // delivery_driver
  final _vehiclePlateController = TextEditingController(); // delivery_driver
  final _vehicleCapacityController = TextEditingController(); // delivery_driver
  
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _departmentController.dispose();
    _licenseNumberController.dispose();
    _vehicleTypeController.dispose();
    _vehiclePlateController.dispose();
    _vehicleCapacityController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    try {
      final role = await _userService.getCurrentUserRole();
      final profile = await _profileService.getProfile();
      
      setState(() {
        _profile = profile;
        _userRole = role;
        _isLoading = false;
        _populateFields();
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading profile: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _populateFields() {
    if (_profile != null) {
      _fullNameController.text = _profile!['full_name'] ?? '';
      _emailController.text = _profile!['email'] ?? _authService.currentUser?.email ?? '';
      _phoneController.text = _profile!['phone_number'] ?? '';
      
      // Role-specific fields
      // For production_team: use separate columns (production_role, supervisor_id, specialization, department)
      if (_userRole == 'production_team') {
        _departmentController.text = _profile!['department'] ?? '';
      }
      
      // For other roles: use role_data JSONB
      final roleData = _profile!['role_data'] as Map<String, dynamic>? ?? {};
      
      if (_userRole == 'delivery_driver') {
        _licenseNumberController.text = roleData['license_number'] ?? '';
        final vehicleInfo = roleData['vehicle_info'] as Map<String, dynamic>? ?? {};
        _vehicleTypeController.text = vehicleInfo['type'] ?? '';
        _vehiclePlateController.text = vehicleInfo['plate_number'] ?? '';
        _vehicleCapacityController.text = vehicleInfo['capacity']?.toString() ?? '';
      }
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      // Update common profile fields
      // Note: Address fields are managed separately via addresses table for customers
      await _profileService.updateProfile(
        fullName: _fullNameController.text.trim(),
        phoneNumber: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
      );

      // Update email if changed
      final currentEmail = _authService.currentUser?.email ?? '';
      if (_emailController.text.trim() != currentEmail) {
        await _profileService.updateEmail(_emailController.text.trim());
      }

      // Update role-specific fields
      if (_userRole == 'production_team' || _userRole == 'delivery_driver') {
        await _updateRoleSpecificData();
      }

      setState(() {
        _isEditing = false;
        _isSaving = false;
      });

      await _loadProfile();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isSaving = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating profile: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _updateRoleSpecificData() async {
    final supabase = _profileService.currentUser;
    if (supabase == null) return;

    if (_userRole == 'production_team') {
      // Use separate columns for production_team organizational roles
      await _profileService.updateProductionRole(
        department: _departmentController.text.trim().isEmpty 
            ? null 
            : _departmentController.text.trim(),
      );
    } else if (_userRole == 'delivery_driver') {
      // Use role_data JSONB for delivery_driver (license_number, vehicle_info)
      final roleData = <String, dynamic>{};
      
      if (_licenseNumberController.text.trim().isNotEmpty) {
        roleData['license_number'] = _licenseNumberController.text.trim();
      }
      
      final vehicleInfo = <String, dynamic>{};
      if (_vehicleTypeController.text.trim().isNotEmpty) {
        vehicleInfo['type'] = _vehicleTypeController.text.trim();
      }
      if (_vehiclePlateController.text.trim().isNotEmpty) {
        vehicleInfo['plate_number'] = _vehiclePlateController.text.trim();
      }
      if (_vehicleCapacityController.text.trim().isNotEmpty) {
        vehicleInfo['capacity'] = int.tryParse(_vehicleCapacityController.text.trim());
      }
      
      if (vehicleInfo.isNotEmpty) {
        roleData['vehicle_info'] = vehicleInfo;
      }
      
      if (roleData.isNotEmpty) {
        // Get current role_data and merge
        final currentRoleData = _profile?['role_data'] as Map<String, dynamic>? ?? {};
        final updatedRoleData = {...currentRoleData, ...roleData};
        
        await _profileService.updateRoleData(updatedRoleData);
      }
    }
  }

  Future<void> _changePassword() async {
    if (_newPasswordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('New passwords do not match'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_newPasswordController.text.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password must be at least 6 characters'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      await _profileService.changePassword(_newPasswordController.text);
      
      _newPasswordController.clear();
      _confirmPasswordController.clear();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Password changed successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.of(context).pop(); // Close password dialog
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error changing password: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showChangePasswordDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Change Password'),
        content: SingleChildScrollView(
          child: Form(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _newPasswordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'New Password',
                    prefixIcon: const Icon(Icons.lock),
                    suffixIcon: IconButton(
                      icon: Icon(_obscurePassword ? Icons.visibility : Icons.visibility_off),
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter new password';
                    }
                    if (value.length < 6) {
                      return 'Password must be at least 6 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _confirmPasswordController,
                  obscureText: _obscurePassword,
                  decoration: const InputDecoration(
                    labelText: 'Confirm New Password',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please confirm password';
                    }
                    if (value != _newPasswordController.text) {
                      return 'Passwords do not match';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: _changePassword,
            child: const Text('Change Password'),
          ),
        ],
      ),
    );
  }

  String _getRoleDisplayName() {
    switch (_userRole) {
      case 'admin':
      case 'super_admin':
        return 'Admin';
      case 'quality_controller':
        return 'Quality Controller';
      case 'production_team':
        return 'Production Team';
      case 'delivery_driver':
        return 'Delivery Driver';
      case 'customer':
        return 'Customer';
      default:
        return 'User';
    }
  }

  MaterialColor _getRoleColor() {
    switch (_userRole) {
      case 'admin':
      case 'super_admin':
        return Colors.brown;
      case 'quality_controller':
        return Colors.green;
      case 'production_team':
        return Colors.orange;
      case 'delivery_driver':
        return Colors.blue;
      case 'customer':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Profile'),
        ),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        actions: [
          if (!_isEditing)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () {
                setState(() {
                  _isEditing = true;
                });
              },
            )
          else
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                setState(() {
                  _isEditing = false;
                  _populateFields(); // Reset to original values
                });
              },
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Profile Picture Section
              Center(
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 60,
                      backgroundColor: _getRoleColor().shade100,
                      backgroundImage: _profile?['avatar_url'] != null
                          ? NetworkImage(_profile!['avatar_url'])
                          : null,
                      child: _profile?['avatar_url'] == null
                          ? Icon(
                              Icons.person,
                              size: 60,
                              color: _getRoleColor().shade700,
                            )
                          : null,
                    ),
                    if (_isEditing)
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: CircleAvatar(
                          radius: 20,
                          backgroundColor: _getRoleColor().shade700,
                          child: IconButton(
                            icon: const Icon(Icons.camera_alt, color: Colors.white, size: 20),
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Avatar upload feature coming soon!'),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              
              // Role Badge
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: _getRoleColor().shade100,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _getRoleDisplayName().toUpperCase(),
                    style: TextStyle(
                      color: _getRoleColor().shade700,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Full Name
              TextFormField(
                controller: _fullNameController,
                enabled: _isEditing,
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  prefixIcon: Icon(Icons.person),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter your full name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Email
              TextFormField(
                controller: _emailController,
                enabled: _isEditing,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.email),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter your email';
                  }
                  if (!EmailValidator.validate(value)) {
                    return 'Please enter a valid email';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Phone Number
              TextFormField(
                controller: _phoneController,
                enabled: _isEditing,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone Number',
                  prefixIcon: Icon(Icons.phone),
                ),
              ),
              const SizedBox(height: 16),

              // Role-specific fields
              if (_userRole == 'production_team') ...[
                TextFormField(
                  controller: _departmentController,
                  enabled: _isEditing,
                  decoration: const InputDecoration(
                    labelText: 'Department',
                    prefixIcon: Icon(Icons.business),
                    helperText: 'e.g., woodworking, upholstery, finishing',
                  ),
                ),
                const SizedBox(height: 16),
              ],

              if (_userRole == 'delivery_driver') ...[
                TextFormField(
                  controller: _licenseNumberController,
                  enabled: _isEditing,
                  decoration: const InputDecoration(
                    labelText: 'License Number',
                    prefixIcon: Icon(Icons.badge),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Vehicle Information',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _vehicleTypeController,
                  enabled: _isEditing,
                  decoration: const InputDecoration(
                    labelText: 'Vehicle Type',
                    prefixIcon: Icon(Icons.directions_car),
                    helperText: 'e.g., Van, Truck',
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _vehiclePlateController,
                  enabled: _isEditing,
                  decoration: const InputDecoration(
                    labelText: 'Plate Number',
                    prefixIcon: Icon(Icons.confirmation_number),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _vehicleCapacityController,
                  enabled: _isEditing,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Capacity (kg)',
                    prefixIcon: Icon(Icons.scale),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Address Management (for customers only)
              if (_userRole == 'customer' && !_isEditing) ...[
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.location_on),
                    title: const Text('Manage Addresses'),
                    subtitle: const Text('Add, edit, or delete your addresses'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const AddressesListScreen(),
                        ),
                      ).then((_) => _loadProfile());
                    },
                  ),
                ),
                const SizedBox(height: 16),
              ],

              const SizedBox(height: 24),

              // Save Button (only when editing)
              if (_isEditing) ...[
                ElevatedButton(
                  onPressed: _isSaving ? null : _saveProfile,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _getRoleColor().shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text('Save Changes'),
                ),
                const SizedBox(height: 16),
              ],

              // Change Password Button
              OutlinedButton.icon(
                onPressed: _showChangePasswordDialog,
                icon: const Icon(Icons.lock),
                label: const Text('Change Password'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

