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
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _labelController,
              decoration: const InputDecoration(
                labelText: 'Label (e.g., Home, Work)',
                hintText: 'Home',
                prefixIcon: Icon(Icons.label_outline),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _fullNameController,
              decoration: const InputDecoration(
                labelText: 'Full Name *',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter full name';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _phoneController,
              decoration: const InputDecoration(
                labelText: 'Phone Number',
                prefixIcon: Icon(Icons.phone_outlined),
                hintText: '+63XXXXXXXXXX',
              ),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 24),
            // State (Fixed to Cebu)
            TextFormField(
              initialValue: CebuLocations.state,
              enabled: false,
              decoration: const InputDecoration(
                labelText: 'State/Province *',
                prefixIcon: Icon(Icons.map_outlined),
                filled: true,
                fillColor: Colors.grey,
              ),
            ),
            const SizedBox(height: 16),
            // City Dropdown
            DropdownButtonFormField<String>(
              initialValue: _selectedCity,
              decoration: const InputDecoration(
                labelText: 'City/Municipality *',
                prefixIcon: Icon(Icons.location_city_outlined),
                border: OutlineInputBorder(),
              ),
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
            DropdownButtonFormField<String>(
              initialValue: _selectedBarangay,
              decoration: InputDecoration(
                labelText: 'Barangay *',
                prefixIcon: const Icon(Icons.location_on_outlined),
                border: const OutlineInputBorder(),
                hintText: _selectedCity == null
                    ? 'Select city first'
                    : 'Select barangay',
              ),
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
            TextFormField(
              controller: _purokController,
              decoration: const InputDecoration(
                labelText: 'Purok (Optional)',
                prefixIcon: Icon(Icons.home_outlined),
                hintText: 'Enter purok number or name',
              ),
              onChanged: _onPurokChanged,
            ),
            const SizedBox(height: 16),
            // Address Line 1 (Auto-filled, but editable)
            TextFormField(
              controller: _addressLine1Controller,
              decoration: const InputDecoration(
                labelText: 'Address Line 1 *',
                prefixIcon: Icon(Icons.home_outlined),
                helperText: 'Auto-filled from selections above',
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter address';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            // Address Line 2 (Optional)
            TextFormField(
              controller: _addressLine2Controller,
              decoration: const InputDecoration(
                labelText: 'Address Line 2 (Optional)',
                prefixIcon: Icon(Icons.home_work_outlined),
                hintText: 'Additional address details',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _postalCodeController,
                    decoration: const InputDecoration(
                      labelText: 'Postal Code *',
                      prefixIcon: Icon(Icons.markunread_mailbox_outlined),
                    ),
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
                  child: TextFormField(
                    initialValue: CebuLocations.country,
                    enabled: false,
                    decoration: const InputDecoration(
                      labelText: 'Country *',
                      prefixIcon: Icon(Icons.public_outlined),
                      filled: true,
                      fillColor: Colors.grey,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            SwitchListTile(
              title: const Text('Set as default address'),
              subtitle: const Text('Use this address for future orders'),
              value: _setAsDefault,
              onChanged: (value) {
                setState(() => _setAsDefault = value);
              },
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isLoading ? null : _saveAddress,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(isEditing ? 'Update Address' : 'Add Address'),
            ),
          ],
        ),
      ),
    );
  }
}
