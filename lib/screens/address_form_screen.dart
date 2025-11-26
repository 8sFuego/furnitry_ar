import 'package:flutter/material.dart';
import '../services/address_service.dart';
import '../data/cebu_locations.dart';

class AddressFormScreen extends StatefulWidget {
  final Map<String, dynamic>? address;

  const AddressFormScreen({super.key, this.address});

  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _addressService = AddressService();
  bool _isLoading = false;

  final _labelController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressLine1Controller = TextEditingController();
  final _purokController = TextEditingController();
  final _addressLine2Controller = TextEditingController();
  
  String? _selectedCity;
  String? _selectedBarangay;
  final _postalCodeController = TextEditingController();
  
  bool _setAsDefault = false;

  bool get isEditing => widget.address != null;

  @override
  void initState() {
    super.initState();
    if (isEditing) {
      final address = widget.address!;
      _labelController.text = address['label'] ?? '';
      _fullNameController.text = address['full_name'] ?? '';
      _phoneController.text = address['phone_number'] ?? '';
      _addressLine1Controller.text = address['address_line1'] ?? '';
      _addressLine2Controller.text = address['address_line2'] ?? '';
      
      // Set city and barangay from existing address
      final city = address['city'] ?? '';
      
      if (CebuLocations.cities.contains(city)) {
        _selectedCity = city;
        // Try to extract barangay from address_line1
        final addressLine1 = address['address_line1'] ?? '';
        final parts = addressLine1.split(',');
        for (final part in parts) {
          final trimmed = part.trim();
          if (CebuLocations.getBarangays(city).contains(trimmed)) {
            _selectedBarangay = trimmed;
            break;
          }
        }
        // Extract purok if present
        if (addressLine1.toLowerCase().contains('purok')) {
          final purokMatch = RegExp(r'purok\s+(\w+)', caseSensitive: false).firstMatch(addressLine1);
          if (purokMatch != null) {
            _purokController.text = purokMatch.group(1) ?? '';
          }
        }
      }
      
      _postalCodeController.text = address['postal_code'] ?? '';
      _setAsDefault = address['is_default'] ?? false;
    }
  }

  @override
  void dispose() {
    _labelController.dispose();
    _fullNameController.dispose();
    _phoneController.dispose();
    _addressLine1Controller.dispose();
    _purokController.dispose();
    _addressLine2Controller.dispose();
    _postalCodeController.dispose();
    super.dispose();
  }

  void _updateAddressLine1() {
    final parts = <String>[];
    
    if (_purokController.text.trim().isNotEmpty) {
      parts.add('Purok ${_purokController.text.trim()}');
    }
    
    if (_selectedBarangay != null) {
      parts.add(_selectedBarangay!);
    }
    
    if (_selectedCity != null) {
      parts.add(_selectedCity!);
    }
    
    _addressLine1Controller.text = parts.join(', ');
  }

  void _onCityChanged(String? city) {
    setState(() {
      _selectedCity = city;
      _selectedBarangay = null; // Reset barangay when city changes
      if (city != null) {
        _postalCodeController.text = CebuLocations.getPostalCode(city);
      } else {
        _postalCodeController.clear();
      }
      _updateAddressLine1();
    });
  }

  void _onBarangayChanged(String? barangay) {
    setState(() {
      _selectedBarangay = barangay;
      _updateAddressLine1();
    });
  }

  void _onPurokChanged(String value) {
    _updateAddressLine1();
  }

  Future<void> _saveAddress() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedCity == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a city'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_selectedBarangay == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a barangay'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      if (isEditing) {
        await _addressService.updateAddress(
          addressId: widget.address!['id'],
          label: _labelController.text.trim().isEmpty
              ? null
              : _labelController.text.trim(),
          fullName: _fullNameController.text.trim(),
          phoneNumber: _phoneController.text.trim().isEmpty
              ? null
              : _phoneController.text.trim(),
          addressLine1: _addressLine1Controller.text.trim(),
          addressLine2: _addressLine2Controller.text.trim().isEmpty
              ? null
              : _addressLine2Controller.text.trim(),
          city: _selectedCity!,
          state: CebuLocations.state,
          postalCode: _postalCodeController.text.trim(),
          country: CebuLocations.country,
          setAsDefault: _setAsDefault,
        );
      } else {
        await _addressService.addAddress(
          label: _labelController.text.trim().isEmpty
              ? 'Home'
              : _labelController.text.trim(),
          fullName: _fullNameController.text.trim(),
          phoneNumber: _phoneController.text.trim().isEmpty
              ? null
              : _phoneController.text.trim(),
          addressLine1: _addressLine1Controller.text.trim(),
          addressLine2: _addressLine2Controller.text.trim().isEmpty
              ? null
              : _addressLine2Controller.text.trim(),
          city: _selectedCity!,
          state: CebuLocations.state,
          postalCode: _postalCodeController.text.trim(),
          country: CebuLocations.country,
          setAsDefault: _setAsDefault,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isEditing
                  ? 'Address updated successfully'
                  : 'Address added successfully',
            ),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Address' : 'Add Address'),
        backgroundColor: Colors.brown.shade700,
        foregroundColor: Colors.white,
      ),
      body: Container(
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
        ),
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // Contact Information Section
              _buildSectionHeader(
                icon: Icons.person_outline,
                title: 'Contact Information',
              ),
              const SizedBox(height: 16),
              _buildTextField(
                controller: _labelController,
                label: 'Label (e.g., Home, Work)',
                hint: 'Home',
                icon: Icons.label_outline,
                isRequired: false,
              ),
              const SizedBox(height: 16),
              _buildTextField(
                controller: _fullNameController,
                label: 'Full Name',
                icon: Icons.person_outline,
                isRequired: true,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter full name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              _buildTextField(
                controller: _phoneController,
                label: 'Phone Number',
                hint: '+63XXXXXXXXXX',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                isRequired: false,
              ),
              const SizedBox(height: 32),
              // Location Information Section
              _buildSectionHeader(
                icon: Icons.location_on_outlined,
                title: 'Location Information',
              ),
              const SizedBox(height: 16),
              // State (Fixed to Cebu)
              _buildTextField(
                initialValue: CebuLocations.state,
                enabled: false,
                label: 'State/Province',
                icon: Icons.map_outlined,
                isRequired: true,
              ),
              const SizedBox(height: 16),
              // City Dropdown
              _buildDropdownField<String>(
                value: _selectedCity,
                label: 'City/Municipality',
                icon: Icons.location_city_outlined,
                items: CebuLocations.cities.map((city) {
                  return DropdownMenuItem<String>(
                    value: city,
                    child: Text(city),
                  );
                }).toList(),
                onChanged: _onCityChanged,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select a city';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              // Barangay Dropdown
              _buildDropdownField<String>(
                value: _selectedBarangay,
                label: 'Barangay',
                icon: Icons.location_on_outlined,
                hint: _selectedCity == null
                    ? 'Select city first'
                    : 'Select barangay',
                items: _selectedCity == null
                    ? null
                    : CebuLocations.getBarangays(_selectedCity!)
                        .map((barangay) {
                          return DropdownMenuItem<String>(
                            value: barangay,
                            child: Text(barangay),
                          );
                        }).toList(),
                onChanged: _selectedCity == null ? null : _onBarangayChanged,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select a barangay';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              // Purok (Manual Input)
              _buildTextField(
                controller: _purokController,
                label: 'Purok (Optional)',
                hint: 'Enter purok number or name',
                icon: Icons.home_outlined,
                onChanged: _onPurokChanged,
                isRequired: false,
              ),
              const SizedBox(height: 32),
              // Address Details Section
              _buildSectionHeader(
                icon: Icons.home_outlined,
                title: 'Address Details',
              ),
              const SizedBox(height: 16),
              // Address Line 1 (Auto-filled, but editable)
              _buildTextField(
                controller: _addressLine1Controller,
                label: 'Address Line 1',
                icon: Icons.home_outlined,
                helperText: 'Auto-filled from selections above',
                isRequired: true,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter address';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              // Address Line 2 (Optional)
              _buildTextField(
                controller: _addressLine2Controller,
                label: 'Address Line 2 (Optional)',
                hint: 'Additional address details',
                icon: Icons.home_work_outlined,
                isRequired: false,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _buildTextField(
                      controller: _postalCodeController,
                      label: 'Postal Code',
                      icon: Icons.markunread_mailbox_outlined,
                      isRequired: true,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Required';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildTextField(
                      initialValue: CebuLocations.country,
                      enabled: false,
                      label: 'Country',
                      icon: Icons.public_outlined,
                      isRequired: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              // Default Address Option
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Set as default address',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade900,
                    ),
                  ),
                  subtitle: Text(
                    'Use this address for future orders',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  value: _setAsDefault,
                  activeColor: Colors.brown.shade700,
                  onChanged: (value) {
                    setState(() => _setAsDefault = value);
                  },
                ),
              ),
              const SizedBox(height: 32),
              // Save Button
              ElevatedButton(
                onPressed: _isLoading ? null : _saveAddress,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.brown.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 2,
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Text(
                        isEditing ? 'Update Address' : 'Add Address',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader({required IconData icon, required String title}) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.brown.shade100,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            color: Colors.brown.shade700,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.grey.shade900,
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    TextEditingController? controller,
    String? initialValue,
    String? label,
    String? hint,
    IconData? icon,
    bool enabled = true,
    bool isRequired = false,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    void Function(String)? onChanged,
    String? helperText,
  }) {
    return TextFormField(
      controller: controller,
      initialValue: initialValue,
      enabled: enabled,
      keyboardType: keyboardType,
      validator: validator,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label != null && isRequired ? '$label *' : label,
        hintText: hint,
        helperText: helperText,
        prefixIcon: icon != null ? Icon(icon) : null,
        filled: !enabled,
        fillColor: enabled ? Colors.white : Colors.grey.shade200,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.brown.shade700, width: 2),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade400),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }

  Widget _buildDropdownField<T>({
    required T? value,
    required String label,
    IconData? icon,
    String? hint,
    List<DropdownMenuItem<T>>? items,
    void Function(T?)? onChanged,
    String? Function(T?)? validator,
    bool isRequired = false,
  }) {
    return DropdownButtonFormField<T>(
      value: value,
      decoration: InputDecoration(
        labelText: isRequired ? '$label *' : label,
        hintText: hint,
        prefixIcon: icon != null ? Icon(icon) : null,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.brown.shade700, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      items: items,
      onChanged: onChanged,
      validator: validator,
      borderRadius: BorderRadius.circular(12),
    );
  }
}
