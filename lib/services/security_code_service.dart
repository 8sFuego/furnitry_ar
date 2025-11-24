import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Service to manage security codes for password reset
class SecurityCodeService {
  final _supabase = Supabase.instance.client;

  /// Generate and store a security code for password reset
  /// 
  /// [phoneNumber] - User's phone number
  /// [code] - 6-digit security code
  /// 
  /// Returns true if code was stored successfully
  Future<bool> storeSecurityCode({
    required String phoneNumber,
    required String code,
  }) async {
    try {
      // Store code in database with expiration (10 minutes)
      final expiresAt = DateTime.now().add(const Duration(minutes: 10)).toIso8601String();
      
      // Format phone number for consistent storage
      final formattedPhone = _formatPhoneNumber(phoneNumber);
      
      // Delete any existing codes for this phone number first
      await _supabase
          .from('password_reset_codes')
          .delete()
          .eq('phone_number', formattedPhone);

      // Insert new code
      await _supabase
          .from('password_reset_codes')
          .insert({
            'phone_number': formattedPhone,
            'code': code,
            'expires_at': expiresAt,
            'created_at': DateTime.now().toIso8601String(),
          });

      debugPrint('Security code stored for $formattedPhone');
      return true;
    } catch (e) {
      debugPrint('Error storing security code: $e');
      rethrow;
    }
  }

  /// Verify a security code
  /// 
  /// [phoneNumber] - User's phone number
  /// [code] - Code to verify
  /// 
  /// Returns email if code is valid and not expired, null otherwise
  Future<String?> verifySecurityCode({
    required String phoneNumber,
    required String code,
  }) async {
    try {
      final formattedPhone = _formatPhoneNumber(phoneNumber);
      
      final response = await _supabase
          .from('password_reset_codes')
          .select()
          .eq('phone_number', formattedPhone)
          .eq('code', code)
          .gte('expires_at', DateTime.now().toIso8601String())
          .maybeSingle();

      if (response != null) {
        // Code is valid, delete it so it can't be reused
        await _supabase
            .from('password_reset_codes')
            .delete()
            .eq('phone_number', formattedPhone)
            .eq('code', code);
        
        // Get user's email from phone number
        final userEmail = await getUserEmailByPhoneNumber(formattedPhone);
        
        debugPrint('Security code verified successfully');
        return userEmail;
      }

      debugPrint('Invalid or expired security code');
      return null;
    } catch (e) {
      debugPrint('Error verifying security code: $e');
      return null;
    }
  }

  /// Get user's email by phone number
  /// 
  /// [phoneNumber] - User's phone number
  /// 
  /// Returns email if found, null otherwise
  Future<String?> getUserEmailByPhoneNumber(String phoneNumber) async {
    try {
      final formattedPhone = _formatPhoneNumber(phoneNumber);
      debugPrint('Looking up user with formatted phone: $formattedPhone');
      
      // First, try using the database function (bypasses RLS)
      try {
        final response = await _supabase.rpc(
          'get_user_email_by_phone',
          params: {'phone_input': formattedPhone},
        );
        
        if (response != null && response.toString().isNotEmpty && response.toString() != 'null') {
          debugPrint('Found user email via function: $response');
          return response.toString();
        }
      } catch (e) {
        debugPrint('Database function not available or failed: $e');
        // Check if it's a function not found error
        if (e.toString().contains('function') && e.toString().contains('does not exist')) {
          debugPrint('Function does not exist. Please run supabase_password_reset_function.sql');
        }
        // Fall back to direct query
      }
      
      // Fallback: Try multiple phone number formats to handle different storage formats
      final phoneVariations = [
        formattedPhone, // 09XXXXXXXXX
        formattedPhone.replaceFirst('0', '+63'), // +639XXXXXXXXX
        formattedPhone.replaceFirst('0', '63'), // 639XXXXXXXXX
        phoneNumber.trim(), // Original input
        phoneNumber.replaceAll(RegExp(r'[^\d]'), ''), // Digits only
      ];
      
      // Remove duplicates
      final uniqueVariations = phoneVariations.toSet().toList();
      
      debugPrint('Trying phone number variations: $uniqueVariations');
      
      // Try each variation in users table
      for (final phone in uniqueVariations) {
        try {
          debugPrint('Trying phone format: $phone');
          
          final response = await _supabase
              .from('users')
              .select('email, phone_number')
              .eq('phone_number', phone)
              .maybeSingle();

          if (response != null) {
            debugPrint('Found user with phone: ${response['phone_number']}, email: ${response['email']}');
            return response['email'] as String?;
          }
        } catch (e) {
          debugPrint('Error trying phone format $phone: $e');
          // Continue to next variation
        }
      }
      
      // Try flexible matching - get all users and match client-side
      // This helps when phone numbers have different formatting
      try {
        debugPrint('Trying flexible client-side matching...');
        final cleanedInput = formattedPhone.replaceAll(RegExp(r'[^\d]'), '');
        final last10Digits = cleanedInput.length >= 10 ? cleanedInput.substring(cleanedInput.length - 10) : cleanedInput;
        
        // Try to get a reasonable number of users to check
        // Note: This might be limited by RLS, but we'll try
        final allUsers = await _supabase
            .from('users')
            .select('email, phone_number')
            .not('phone_number', 'is', null)
            .limit(1000);
        
        for (final user in allUsers) {
          final storedPhone = user['phone_number'] as String?;
          if (storedPhone != null) {
            final storedCleaned = storedPhone.replaceAll(RegExp(r'[^\d]'), '');
            
            // Check various matching conditions
            if (storedCleaned == cleanedInput ||
                storedCleaned == last10Digits ||
                storedCleaned.endsWith(last10Digits) ||
                (storedCleaned.startsWith('63') && cleanedInput.startsWith('0') && 
                 storedCleaned.substring(2) == cleanedInput.substring(1))) {
              debugPrint('Found user with flexible match: stored=$storedPhone, input=$formattedPhone, email=${user['email']}');
              return user['email'] as String?;
            }
          }
        }
      } catch (e) {
        debugPrint('Error in flexible client-side matching: $e');
        // This might fail due to RLS, that's okay
      }
      
      debugPrint('No user found with any phone number variation');
      return null;
    } catch (e) {
      debugPrint('Error getting user email by phone number: $e');
      debugPrint('Stack trace: ${StackTrace.current}');
      return null;
    }
  }

  /// Format phone number for consistent storage/lookup
  String _formatPhoneNumber(String phoneNumber) {
    // Remove all non-digit characters
    String cleaned = phoneNumber.replaceAll(RegExp(r'[^\d]'), '');

    // If starts with +63, replace with 0
    if (cleaned.startsWith('63')) {
      cleaned = '0${cleaned.substring(2)}';
    }

    // If starts with 63 and has 10 digits after, add 0
    if (cleaned.startsWith('63') && cleaned.length == 12) {
      cleaned = '0${cleaned.substring(2)}';
    }

    // Ensure it starts with 0 and has 11 digits total
    if (!cleaned.startsWith('0') && cleaned.length == 10) {
      cleaned = '0$cleaned';
    }

    return cleaned;
  }

  /// Generate a 6-digit random security code
  String generateSecurityCode() {
    final random = DateTime.now().millisecondsSinceEpoch;
    final code = (random % 900000 + 100000).toString();
    return code;
  }
}

