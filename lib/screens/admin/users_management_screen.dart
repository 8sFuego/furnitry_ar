import 'package:flutter/material.dart';
import '../../services/admin_user_service.dart';
import '../../services/admin_service.dart';
import '../../services/user_service.dart';

enum _UserMenuAction { edit, toggleStatus }

class UsersManagementScreen extends StatefulWidget {
  const UsersManagementScreen({super.key});

  @override
  State<UsersManagementScreen> createState() => _UsersManagementScreenState();
}

class _UsersManagementScreenState extends State<UsersManagementScreen> {
  final _adminUserService = AdminUserService();
  final _userService = UserService();
  List<Map<String, dynamic>> _users = [];
  Map<String, dynamic>? _stats;
  bool _isLoading = true;
  String? _selectedRole;
  bool? _selectedActiveStatus;
  final _searchController = TextEditingController();
  bool _canCreateUsers = false;

  @override
  void initState() {
    super.initState();
    _checkUserPermissions();
    _loadData();
  }

  Future<void> _checkUserPermissions() async {
    final role = await _userService.getCurrentUserRole();
    setState(() {
      _canCreateUsers = role == 'admin' || role == 'super_admin';
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final users = await _adminUserService.getAllUsers(
        role: _selectedRole,
        isActive: _selectedActiveStatus,
        searchQuery: _searchController.text.isEmpty ? null : _searchController.text,
      );
      final stats = await _adminUserService.getUserStats();
      setState(() {
        _users = users;
        _stats = stats;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _toggleUserStatus(String userId, bool currentStatus) async {
    try {
      await _adminUserService.setUserActiveStatus(userId, !currentStatus);
      _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('User ${!currentStatus ? 'activated' : 'deactivated'}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('User Management'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Container(
        color: const Color(0xFFF8FAFC),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(24),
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
                  const Text(
                    'User Management',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  // Create User Button (only for admin/super_admin)
                  if (_canCreateUsers) ...[
                    ElevatedButton.icon(
                      onPressed: () => _showCreateUserDialog(),
                      icon: const Icon(Icons.person_add, size: 18),
                      label: const Text('Create User'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.brown.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                  ],
                  // Search
                  SizedBox(
                    width: 300,
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search users...',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                      onSubmitted: (_) => _loadData(),
                    ),
                  ),
                  const SizedBox(width: 16),
                  // Filters
                  DropdownButton<String>(
                    value: _selectedRole,
                    hint: const Text('All Roles'),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('All Roles')),
                      DropdownMenuItem(value: 'customer', child: Text('Customer')),
                      DropdownMenuItem(value: 'admin', child: Text('Admin')),
                      DropdownMenuItem(value: 'super_admin', child: Text('Super Admin')),
                      DropdownMenuItem(value: 'quality_controller', child: Text('QC')),
                      DropdownMenuItem(value: 'production_team', child: Text('Production')),
                      DropdownMenuItem(value: 'delivery_driver', child: Text('Driver')),
                    ],
                    onChanged: (value) {
                      setState(() => _selectedRole = value);
                      _loadData();
                    },
                  ),
                  const SizedBox(width: 8),
                  DropdownButton<bool>(
                    value: _selectedActiveStatus,
                    hint: const Text('All Status'),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('All Status')),
                      DropdownMenuItem(value: true, child: Text('Active')),
                      DropdownMenuItem(value: false, child: Text('Inactive')),
                    ],
                    onChanged: (value) {
                      setState(() => _selectedActiveStatus = value);
                      _loadData();
                    },
                  ),
                ],
              ),
            ),

            // Stats Cards
            if (_stats != null)
              Container(
                padding: const EdgeInsets.all(24),
                child: Row(
                  children: [
                    _buildStatCard('Total Users', '${_stats!['total']}', Colors.blue),
                    const SizedBox(width: 16),
                    _buildStatCard('Customers', '${_stats!['customers']}', Colors.green),
                    const SizedBox(width: 16),
                    _buildStatCard('Admins', '${_stats!['admins']}', Colors.orange),
                    const SizedBox(width: 16),
                    _buildStatCard('Active', '${_stats!['active']}', Colors.teal),
                  ],
                ),
              ),

            // Users List
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _users.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.people_outline, size: 64, color: Colors.grey.shade400),
                              const SizedBox(height: 16),
                              Text(
                                'No users found',
                                style: TextStyle(color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(24),
                          itemCount: _users.length,
                          itemBuilder: (context, index) {
                            final user = _users[index];
                            return _buildUserCard(user);
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String value, Color color) {
    return Expanded(
      child: Container(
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
                fontSize: 28,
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
      ),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> user) {
    final isActive = user['is_active'] as bool? ?? false;
    final role = user['role'] as String? ?? 'customer';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: _getRoleColor(role),
          child: Text(
            (user['full_name'] as String? ?? 'U')[0].toUpperCase(),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
        title: Text(
          user['full_name'] ?? 'Unknown',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(user['email'] ?? ''),
            const SizedBox(height: 4),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: _getRoleColor(role).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    role.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: _getRoleColor(role),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: isActive ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    isActive ? 'ACTIVE' : 'INACTIVE',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: isActive ? Colors.green : Colors.red,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        trailing: PopupMenuButton<_UserMenuAction>(
          onSelected: (action) {
            switch (action) {
              case _UserMenuAction.edit:
                _showEditUserDialog(user);
                break;
              case _UserMenuAction.toggleStatus:
                _toggleUserStatus(user['id'], isActive);
                break;
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: _UserMenuAction.edit,
              child: Row(
                children: [
                  Icon(Icons.edit, size: 20, color: Colors.grey.shade700),
                  const SizedBox(width: 8),
                  const Text('Edit'),
                ],
              ),
            ),
            PopupMenuItem(
              value: _UserMenuAction.toggleStatus,
              child: Row(
                children: [
                  Icon(
                    isActive ? Icons.block : Icons.check_circle,
                    size: 20,
                    color: isActive ? Colors.red : Colors.green,
                  ),
                  const SizedBox(width: 8),
                  Text(isActive ? 'Deactivate' : 'Activate'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getRoleColor(String role) {
    switch (role) {
      case 'admin':
      case 'super_admin':
        return Colors.orange;
      case 'customer':
        return Colors.blue;
      case 'quality_controller':
        return Colors.purple;
      case 'production_team':
        return Colors.teal;
      case 'delivery_driver':
        return Colors.indigo;
      default:
        return Colors.grey;
    }
  }

  void _showCreateUserDialog() {
    showDialog(
      context: context,
      builder: (context) => _CreateUserDialog(
        onUserSaved: _loadData,
      ),
    );
  }

  void _showEditUserDialog(Map<String, dynamic> user) {
    showDialog(
      context: context,
      builder: (context) => _CreateUserDialog(
        isEdit: true,
        existingUser: user,
        onUserSaved: _loadData,
      ),
    );
  }

}

class _CreateUserDialog extends StatefulWidget {
  final VoidCallback onUserSaved;
  final bool isEdit;
  final Map<String, dynamic>? existingUser;

  const _CreateUserDialog({
    required this.onUserSaved,
    this.isEdit = false,
    this.existingUser,
  });

  @override
  State<_CreateUserDialog> createState() => _CreateUserDialogState();
}

class _CreateUserDialogState extends State<_CreateUserDialog> {
  final _formKey = GlobalKey<FormState>();
  final _adminService = AdminService();
  final _adminUserService = AdminUserService();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _departmentController = TextEditingController();
  final _specializationController = TextEditingController();
  final _supervisorIdController = TextEditingController();
  final _adminNotesController = TextEditingController();
  final _qualityCoverageController = TextEditingController();
  final _driverLicenseController = TextEditingController();
  final _driverVehicleTypeController = TextEditingController();
  final _driverPlateNumberController = TextEditingController();
  final _customerNotesController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  String _selectedRole = 'admin';
  String _selectedProductionRole = 'general';
  bool _activateEmail = true;
  bool _isActive = true;

  static const List<Map<String, String>> _productionRoles = [
    {'value': 'head_carpenter', 'label': 'Head Carpenter'},
    {'value': 'carpenter', 'label': 'Carpenter'},
    {'value': 'carver', 'label': 'Carver'},
    {'value': 'head_polisher', 'label': 'Head Polisher'},
    {'value': 'polisher', 'label': 'Polisher'},
    {'value': 'sander', 'label': 'Sander'},
    {'value': 'general', 'label': 'General Team Member'},
  ];

  final _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  final _phoneRegex = RegExp(r'^(?:09|\+639)\d{9}$');

  @override
  void initState() {
    super.initState();
    _initializeForm();
  }

  void _initializeForm() {
    if (widget.isEdit && widget.existingUser != null) {
      final user = widget.existingUser!;
      _fullNameController.text = user['full_name'] ?? '';
      _emailController.text = user['email'] ?? '';
      _phoneController.text = user['phone_number'] ?? '';
      _selectedRole = user['role'] as String? ?? 'admin';
      _selectedProductionRole = user['production_role'] as String? ?? 'general';
      _departmentController.text = user['department'] ?? '';
      _specializationController.text = user['specialization'] ?? '';
      _supervisorIdController.text = user['supervisor_id'] ?? '';
      _isActive = user['is_active'] as bool? ?? true;

      final roleData = user['role_data'];
      if (roleData is Map) {
        final data = Map<String, dynamic>.from(roleData as Map);
        _adminNotesController.text = data['notes']?.toString() ?? '';
        _qualityCoverageController.text = data['coverage_area']?.toString() ?? '';
        _driverLicenseController.text = data['license_number']?.toString() ?? '';
        _driverVehicleTypeController.text = data['vehicle_type']?.toString() ?? '';
        _driverPlateNumberController.text = data['plate_number']?.toString() ?? '';
        if (_selectedRole == 'customer') {
          _customerNotesController.text = data['notes']?.toString() ?? '';
        }
        if (_selectedRole == 'production_team') {
          final roleValue = data['production_role']?.toString();
          if (roleValue != null && roleValue.isNotEmpty) {
            _selectedProductionRole = roleValue;
          }
        }
      }
    } else {
      _activateEmail = true;
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _departmentController.dispose();
    _specializationController.dispose();
    _supervisorIdController.dispose();
    _adminNotesController.dispose();
    _qualityCoverageController.dispose();
    _driverLicenseController.dispose();
    _driverVehicleTypeController.dispose();
    _driverPlateNumberController.dispose();
    _customerNotesController.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    if (widget.isEdit) {
      _handleUpdateUser();
    } else {
      _handleCreateUser();
    }
  }

  Future<void> _handleCreateUser() async {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final normalizedPhone = _normalizePhilippinePhone(_phoneController.text.trim());
      final department = _needsDepartment ? _trimmedValue(_departmentController) : null;
      final specialization = _needsSpecialization ? _trimmedValue(_specializationController) : null;
      final supervisorId = _needsSupervisorId ? _trimmedValue(_supervisorIdController) : null;
      final productionRole = _needsProductionRole ? _selectedProductionRole : null;
      final roleData = _buildRoleData();

      await _adminService.register(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        fullName: _fullNameController.text.trim(),
        phoneNumber: normalizedPhone,
        role: _selectedRole,
        isActive: _activateEmail,
        department: department,
        specialization: specialization,
        productionRole: productionRole,
        supervisorId: supervisorId,
        roleData: roleData.isEmpty ? null : roleData,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _activateEmail
                  ? 'User created and activated successfully!'
                  : 'User created successfully. Activation is pending.',
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
        widget.onUserSaved();
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to create user: ${e.toString()}'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleUpdateUser() async {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid || widget.existingUser == null) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final userId = widget.existingUser!['id'] as String;
      final normalizedPhone = _normalizePhilippinePhone(_phoneController.text.trim());
      final department = _needsDepartment ? _trimmedValue(_departmentController) : null;
      final specialization = _needsSpecialization ? _trimmedValue(_specializationController) : null;
      final supervisorId = _needsSupervisorId ? _trimmedValue(_supervisorIdController) : null;
      final roleData = _buildRoleData();

      final updates = <String, dynamic>{
        'full_name': _fullNameController.text.trim(),
        'phone_number': normalizedPhone,
        'role': _selectedRole,
        'is_active': _isActive,
        'role_data': roleData,
        'department': department,
        'specialization': specialization,
        'production_role': _needsProductionRole ? _selectedProductionRole : null,
        'supervisor_id': supervisorId,
      };

      await _adminUserService.updateUserProfile(userId, updates);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('User updated successfully!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
        widget.onUserSaved();
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update user: ${e.toString()}'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Container(
        width: 500,
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Row(
                  children: [
                    Icon(Icons.person_add, color: Colors.brown.shade700, size: 28),
                    const SizedBox(width: 12),
                    Text(
                      widget.isEdit ? 'Edit User Account' : 'Create User Account',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 24),

                // Full Name Field
                TextFormField(
                  controller: _fullNameController,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'Full Name *',
                    hintText: 'John Doe',
                    prefixIcon: const Icon(Icons.person_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                  ),
                  validator: _validateFullName,
                ),
                const SizedBox(height: 16),

                // Email Field
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  readOnly: widget.isEdit,
                  decoration: InputDecoration(
                    labelText: 'Email *',
                    hintText: 'user@example.com',
                    prefixIcon: const Icon(Icons.email_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                  ),
                  validator: _validateEmail,
                ),
                const SizedBox(height: 16),

                // Phone Field
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'Phone Number (Optional)',
                    hintText: '09XXXXXXXXX or +639XXXXXXXXX',
                    prefixIcon: const Icon(Icons.phone_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                  ),
                  validator: _validatePhoneNumber,
                ),
                const SizedBox(height: 16),

                // Role Dropdown
                DropdownButtonFormField<String>(
                  value: _selectedRole,
                  decoration: InputDecoration(
                    labelText: 'Role *',
                    prefixIcon: const Icon(Icons.badge_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'admin',
                      child: Text('Admin'),
                    ),
                    DropdownMenuItem(
                      value: 'super_admin',
                      child: Text('Super Admin'),
                    ),
                    DropdownMenuItem(
                      value: 'quality_controller',
                      child: Text('Quality Controller'),
                    ),
                    DropdownMenuItem(
                      value: 'production_team',
                      child: Text('Production Team'),
                    ),
                    DropdownMenuItem(
                      value: 'delivery_driver',
                      child: Text('Delivery Driver'),
                    ),
                    DropdownMenuItem(
                      value: 'customer',
                      child: Text('Customer'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      _handleRoleSelection(value);
                    }
                  },
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please choose a role';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                ..._buildRoleSpecificFields(),
                if (widget.isEdit)
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Account Active'),
                    subtitle: const Text('Turn off to deactivate this account.'),
                    value: _isActive,
                    onChanged: (value) {
                      setState(() {
                        _isActive = value;
                      });
                    },
                  )
                else
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Activate user immediately'),
                    subtitle: const Text('Enable to allow login right after creation.'),
                    value: _activateEmail,
                    onChanged: (value) {
                      setState(() {
                        _activateEmail = value;
                      });
                    },
                  ),
                const SizedBox(height: 8),

                if (!widget.isEdit) ...[
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: 'Password *',
                      hintText: 'Enter password',
                      prefixIcon: const Icon(Icons.lock_outlined),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () {
                          setState(() {
                            _obscurePassword = !_obscurePassword;
                          });
                        },
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                    validator: _validatePassword,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _confirmPasswordController,
                    obscureText: _obscureConfirmPassword,
                    decoration: InputDecoration(
                      labelText: 'Confirm Password *',
                      hintText: 'Confirm password',
                      prefixIcon: const Icon(Icons.lock_outlined),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirmPassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () {
                          setState(() {
                            _obscureConfirmPassword = !_obscureConfirmPassword;
                          });
                        },
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                    validator: _validateConfirmPassword,
                  ),
                  const SizedBox(height: 24),
                ] else
                  const SizedBox(height: 16),

                // Buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: _isLoading ? null : _handleSubmit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.brown.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Text(widget.isEdit ? 'Save Changes' : 'Create User'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _handleRoleSelection(String role) {
    setState(() {
      _selectedRole = role;
      _selectedProductionRole = 'general';
      _departmentController.clear();
      _specializationController.clear();
      _supervisorIdController.clear();
      _adminNotesController.clear();
      _qualityCoverageController.clear();
      _driverLicenseController.clear();
      _driverVehicleTypeController.clear();
      _driverPlateNumberController.clear();
      _customerNotesController.clear();
    });
  }

  List<Widget> _buildRoleSpecificFields() {
    switch (_selectedRole) {
      case 'admin':
      case 'super_admin':
        return [
          _buildSectionHeading('Admin Details'),
          const SizedBox(height: 8),
          TextFormField(
            controller: _departmentController,
            textInputAction: TextInputAction.next,
            decoration: _buildInputDecoration(
              label: 'Department *',
              hint: 'Operations, Finance, etc.',
              icon: Icons.apartment_outlined,
            ),
            validator: _validateDepartment,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _adminNotesController,
            decoration: _buildInputDecoration(
              label: 'Admin Notes (Optional)',
              hint: 'Access scope, onboarding notes',
              icon: Icons.note_alt_outlined,
            ),
            maxLines: 3,
            textInputAction: TextInputAction.newline,
          ),
          const SizedBox(height: 16),
        ];
      case 'quality_controller':
        return [
          _buildSectionHeading('Quality Controller Details'),
          const SizedBox(height: 8),
          TextFormField(
            controller: _departmentController,
            textInputAction: TextInputAction.next,
            decoration: _buildInputDecoration(
              label: 'Department *',
              hint: 'Quality Assurance',
              icon: Icons.factory_outlined,
            ),
            validator: _validateDepartment,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _specializationController,
            textInputAction: TextInputAction.next,
            decoration: _buildInputDecoration(
              label: 'Specialization *',
              hint: 'Finishing, Upholstery, etc.',
              icon: Icons.rule_folder_outlined,
            ),
            validator: _validateSpecialization,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _qualityCoverageController,
            textInputAction: TextInputAction.done,
            decoration: _buildInputDecoration(
              label: 'Coverage Area *',
              hint: 'E.g., Final inspection, Material intake',
              icon: Icons.map_outlined,
            ),
            validator: _validateCoverageArea,
          ),
          const SizedBox(height: 16),
        ];
      case 'production_team':
        return [
          _buildSectionHeading('Production Team Details'),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _selectedProductionRole,
            decoration: _buildInputDecoration(
              label: 'Production Role *',
              icon: Icons.handyman_outlined,
            ),
            items: _productionRoles
                .map(
                  (role) => DropdownMenuItem(
                    value: role['value'],
                    child: Text(role['label'] ?? ''),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  _selectedProductionRole = value;
                });
              }
            },
            validator: _validateProductionRole,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _specializationController,
            textInputAction: TextInputAction.next,
            decoration: _buildInputDecoration(
              label: 'Specialization *',
              hint: 'Woodworking, Finishing, etc.',
              icon: Icons.build_circle_outlined,
            ),
            validator: _validateSpecialization,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _departmentController,
            textInputAction: TextInputAction.next,
            decoration: _buildInputDecoration(
              label: 'Department *',
              hint: 'Carpentry, Finishing, etc.',
              icon: Icons.groups_2_outlined,
            ),
            validator: _validateDepartment,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _supervisorIdController,
            textInputAction: TextInputAction.done,
            decoration: _buildInputDecoration(
              label: 'Supervisor ID (Optional)',
              hint: 'Supervisor user ID (UUID)',
              icon: Icons.supervisor_account_outlined,
            ),
            validator: _validateSupervisorId,
          ),
          const SizedBox(height: 16),
        ];
      case 'delivery_driver':
        return [
          _buildSectionHeading('Delivery Driver Details'),
          const SizedBox(height: 8),
          TextFormField(
            controller: _driverLicenseController,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.next,
            decoration: _buildInputDecoration(
              label: 'License Number *',
              hint: 'e.g., N12-34-567890',
              icon: Icons.credit_card_outlined,
            ),
            validator: _validateDriverLicense,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _driverVehicleTypeController,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: _buildInputDecoration(
              label: 'Vehicle Type *',
              hint: 'L300, Motorcycle, etc.',
              icon: Icons.local_shipping_outlined,
            ),
            validator: _validateVehicleType,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _driverPlateNumberController,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            decoration: _buildInputDecoration(
              label: 'Plate Number *',
              hint: 'ABC-1234',
              icon: Icons.directions_car_filled_outlined,
            ),
            validator: _validatePlateNumber,
          ),
          const SizedBox(height: 16),
        ];
      case 'customer':
        return [
          _buildSectionHeading('Customer Notes'),
          const SizedBox(height: 8),
          TextFormField(
            controller: _customerNotesController,
            decoration: _buildInputDecoration(
              label: 'Internal Notes (Optional)',
              hint: 'Preferred contact time, VIP level, etc.',
              icon: Icons.chat_bubble_outline,
            ),
            maxLines: 3,
            textInputAction: TextInputAction.newline,
          ),
          const SizedBox(height: 16),
        ];
      default:
        return [];
    }
  }

  Widget _buildSectionHeading(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  InputDecoration _buildInputDecoration({
    required String label,
    String? hint,
    IconData? icon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: icon != null ? Icon(icon) : null,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
      ),
      filled: true,
      fillColor: Colors.grey.shade50,
    );
  }

  bool get _needsDepartment =>
      _selectedRole == 'admin' ||
      _selectedRole == 'super_admin' ||
      _selectedRole == 'quality_controller' ||
      _selectedRole == 'production_team';

  bool get _needsSpecialization =>
      _selectedRole == 'quality_controller' || _selectedRole == 'production_team';

  bool get _needsCoverageArea => _selectedRole == 'quality_controller';

  bool get _needsDriverDetails => _selectedRole == 'delivery_driver';

  bool get _needsProductionRole => _selectedRole == 'production_team';

  bool get _needsSupervisorId => _selectedRole == 'production_team';

  String? _trimmedValue(TextEditingController controller) {
    final value = controller.text.trim();
    return value.isEmpty ? null : value;
  }

  String? _normalizePhilippinePhone(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    final sanitized = trimmed.replaceAll(RegExp(r'[^0-9+]'), '');
    if (sanitized.startsWith('+639') && sanitized.length == 13) {
      return sanitized;
    }
    if (sanitized.startsWith('09') && sanitized.length == 11) {
      return '+639${sanitized.substring(2)}';
    }
    return sanitized;
  }

  Map<String, dynamic> _buildRoleData() {
    final data = <String, dynamic>{};

    void addValue(String key, TextEditingController controller) {
      final value = controller.text.trim();
      if (value.isNotEmpty) {
        data[key] = value;
      }
    }

    switch (_selectedRole) {
      case 'admin':
      case 'super_admin':
        addValue('notes', _adminNotesController);
        break;
      case 'quality_controller':
        addValue('coverage_area', _qualityCoverageController);
        break;
      case 'production_team':
        data['production_role'] = _selectedProductionRole;
        addValue('specialization', _specializationController);
        addValue('department', _departmentController);
        addValue('supervisor_id', _supervisorIdController);
        break;
      case 'delivery_driver':
        addValue('license_number', _driverLicenseController);
        addValue('vehicle_type', _driverVehicleTypeController);
        addValue('plate_number', _driverPlateNumberController);
        break;
      case 'customer':
        addValue('notes', _customerNotesController);
        break;
      default:
        break;
    }

    return data;
  }

  String? _validateFullName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter full name';
    }
    final trimmed = value.trim();
    if (trimmed.length < 3) {
      return 'Full name must be at least 3 characters';
    }
    if (!RegExp(r"^[a-zA-Z\s'.-]+$").hasMatch(trimmed)) {
      return 'Full name contains invalid characters';
    }
    return null;
  }

  String? _validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter email';
    }
    final trimmed = value.trim();
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  String? _validatePhoneNumber(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    final sanitized = value.trim().replaceAll(RegExp(r'[^0-9+]'), '');
    if (!_phoneRegex.hasMatch(sanitized)) {
      return 'Use 09XXXXXXXXX or +639XXXXXXXXX';
    }
    return null;
  }

  String? _validateDepartment(String? value) {
    if (!_needsDepartment) {
      return null;
    }
    if (value == null || value.trim().isEmpty) {
      return 'Please enter department';
    }
    return null;
  }

  String? _validateSpecialization(String? value) {
    if (!_needsSpecialization) {
      return null;
    }
    if (value == null || value.trim().isEmpty) {
      return 'Please enter specialization';
    }
    return null;
  }

  String? _validateCoverageArea(String? value) {
    if (!_needsCoverageArea) {
      return null;
    }
    if (value == null || value.trim().isEmpty) {
      return 'Please describe coverage area';
    }
    return null;
  }

  String? _validateProductionRole(String? value) {
    if (!_needsProductionRole) {
      return null;
    }
    if (value == null || value.isEmpty) {
      return 'Select a production role';
    }
    return null;
  }

  String? _validateSupervisorId(String? value) {
    if (!_needsSupervisorId) {
      return null;
    }
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    final trimmed = value.trim();
    final uuidRegex = RegExp(r'^[0-9a-fA-F-]{36}$');
    if (!uuidRegex.hasMatch(trimmed)) {
      return 'Supervisor ID must be a valid UUID';
    }
    return null;
  }

  String? _validateDriverLicense(String? value) {
    if (!_needsDriverDetails) {
      return null;
    }
    if (value == null || value.trim().isEmpty) {
      return 'Please enter license number';
    }
    return null;
  }

  String? _validateVehicleType(String? value) {
    if (!_needsDriverDetails) {
      return null;
    }
    if (value == null || value.trim().isEmpty) {
      return 'Please enter vehicle type';
    }
    return null;
  }

  String? _validatePlateNumber(String? value) {
    if (!_needsDriverDetails) {
      return null;
    }
    if (value == null || value.trim().isEmpty) {
      return 'Please enter plate number';
    }
    final trimmed = value.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9-]{5,10}$').hasMatch(trimmed)) {
      return 'Plate number should contain letters, numbers, or -';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter password';
    }
    if (value.length < 8) {
      return 'Password must be at least 8 characters';
    }
    if (!RegExp(r'[A-Z]').hasMatch(value)) {
      return 'Add at least one uppercase letter';
    }
    if (!RegExp(r'[a-z]').hasMatch(value)) {
      return 'Add at least one lowercase letter';
    }
    if (!RegExp(r'[0-9]').hasMatch(value)) {
      return 'Add at least one number';
    }
    return null;
  }

  String? _validateConfirmPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please confirm password';
    }
    if (value != _passwordController.text) {
      return 'Passwords do not match';
    }
    return null;
  }
}
