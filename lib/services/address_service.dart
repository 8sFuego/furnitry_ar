import 'package:supabase_flutter/supabase_flutter.dart';

class AddressService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user ID
  String? get currentUserId => _supabase.auth.currentUser?.id;

  // Get all addresses for current user
  Future<List<Map<String, dynamic>>> getUserAddresses() async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final addresses = await _supabase
          .from('addresses')
          .select()
          .eq('user_id', currentUserId!)
          .order('is_default', ascending: false)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(addresses);
    } catch (e) {
      throw Exception('Failed to fetch addresses: $e');
    }
  }

  // Get default address
  Future<Map<String, dynamic>?> getDefaultAddress() async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final address = await _supabase
          .from('addresses')
          .select()
          .eq('user_id', currentUserId!)
          .eq('is_default', true)
          .maybeSingle();

      return address;
    } catch (e) {
      return null;
    }
  }

  // Get address by ID
  Future<Map<String, dynamic>?> getAddressById(String addressId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final address = await _supabase
          .from('addresses')
          .select()
          .eq('id', addressId)
          .eq('user_id', currentUserId!)
          .maybeSingle();

      return address;
    } catch (e) {
      return null;
    }
  }

  // Add new address
  Future<Map<String, dynamic>> addAddress({
    required String label,
    required String fullName,
    String? phoneNumber,
    required String addressLine1,
    String? addressLine2,
    required String city,
    required String state,
    required String postalCode,
    String country = 'US',
    bool setAsDefault = false,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // If this is the first address or setAsDefault is true, make it default
      final existingAddresses = await getUserAddresses();
      if (existingAddresses.isEmpty || setAsDefault) {
        setAsDefault = true;
      }

      final address = await _supabase
          .from('addresses')
          .insert({
            'user_id': currentUserId!,
            'label': label,
            'full_name': fullName,
            'phone_number': phoneNumber,
            'address_line1': addressLine1,
            'address_line2': addressLine2,
            'city': city,
            'state': state,
            'postal_code': postalCode,
            'country': country,
            'is_default': setAsDefault,
          })
          .select()
          .single();

      return address;
    } catch (e) {
      throw Exception('Failed to add address: $e');
    }
  }

  // Update address
  Future<Map<String, dynamic>> updateAddress({
    required String addressId,
    String? label,
    String? fullName,
    String? phoneNumber,
    String? addressLine1,
    String? addressLine2,
    String? city,
    String? state,
    String? postalCode,
    String? country,
    bool? setAsDefault,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Verify address belongs to user
      final existingAddress = await getAddressById(addressId);
      if (existingAddress == null) {
        throw Exception('Address not found');
      }

      final updates = <String, dynamic>{};
      if (label != null) updates['label'] = label;
      if (fullName != null) updates['full_name'] = fullName;
      if (phoneNumber != null) updates['phone_number'] = phoneNumber;
      if (addressLine1 != null) updates['address_line1'] = addressLine1;
      if (addressLine2 != null) updates['address_line2'] = addressLine2;
      if (city != null) updates['city'] = city;
      if (state != null) updates['state'] = state;
      if (postalCode != null) updates['postal_code'] = postalCode;
      if (country != null) updates['country'] = country;
      if (setAsDefault != null) updates['is_default'] = setAsDefault;

      if (updates.isEmpty) {
        throw Exception('No fields to update');
      }

      final address = await _supabase
          .from('addresses')
          .update(updates)
          .eq('id', addressId)
          .eq('user_id', currentUserId!)
          .select()
          .single();

      return address;
    } catch (e) {
      throw Exception('Failed to update address: $e');
    }
  }

  // Delete address
  Future<void> deleteAddress(String addressId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Verify address belongs to user
      final existingAddress = await getAddressById(addressId);
      if (existingAddress == null) {
        throw Exception('Address not found');
      }

      final wasDefault = existingAddress['is_default'] as bool? ?? false;

      // Delete the address
      await _supabase
          .from('addresses')
          .delete()
          .eq('id', addressId)
          .eq('user_id', currentUserId!);

      // If deleted address was default, set the most recent address as default
      if (wasDefault) {
        final remainingAddresses = await getUserAddresses();
        if (remainingAddresses.isNotEmpty) {
          await _supabase
              .from('addresses')
              .update({'is_default': true})
              .eq('id', remainingAddresses.first['id'])
              .eq('user_id', currentUserId!);
        }
      }
    } catch (e) {
      throw Exception('Failed to delete address: $e');
    }
  }

  // Set address as default
  Future<void> setDefaultAddress(String addressId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Verify address belongs to user
      final existingAddress = await getAddressById(addressId);
      if (existingAddress == null) {
        throw Exception('Address not found');
      }

      // Update address to be default (trigger will handle unsetting others)
      await _supabase
          .from('addresses')
          .update({'is_default': true})
          .eq('id', addressId)
          .eq('user_id', currentUserId!);
    } catch (e) {
      throw Exception('Failed to set default address: $e');
    }
  }
}

