import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:math';

class RecoveryCodeService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user ID
  String? get currentUserId => _supabase.auth.currentUser?.id;

  // Generate a random recovery code (8 characters, alphanumeric)
  String _generateRecoveryCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random();
    return String.fromCharCodes(
      Iterable.generate(8, (_) => chars.codeUnitAt(random.nextInt(chars.length))),
    );
  }

  // Generate 5 recovery codes for the current user
  Future<List<String>> generateRecoveryCodes() async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Delete existing unused recovery codes for this user
      await _supabase
          .from('recovery_codes')
          .delete()
          .eq('user_id', currentUserId!)
          .eq('used', false);

      // Generate 5 new codes
      final codes = <String>[];
      final codesToInsert = <Map<String, dynamic>>[];

      for (int i = 0; i < 5; i++) {
        final code = _generateRecoveryCode();
        codes.add(code);
        codesToInsert.add({
          'user_id': currentUserId!,
          'code': code,
          'used': false,
          'created_at': DateTime.now().toIso8601String(),
        });
      }

      // Insert all codes into database
      await _supabase.from('recovery_codes').insert(codesToInsert);

      return codes;
    } catch (e) {
      rethrow;
    }
  }

  // Verify and use a recovery code
  Future<bool> verifyAndUseRecoveryCode(String code) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Find the code
      final response = await _supabase
          .from('recovery_codes')
          .select()
          .eq('user_id', currentUserId!)
          .eq('code', code.toUpperCase())
          .eq('used', false)
          .maybeSingle();

      if (response == null) {
        return false; // Code not found or already used
      }

      // Mark code as used
      await _supabase
          .from('recovery_codes')
          .update({'used': true, 'used_at': DateTime.now().toIso8601String()})
          .eq('id', response['id']);

      return true;
    } catch (e) {
      rethrow;
    }
  }

  // Verify recovery code for password reset (can be used by anyone with the code)
  Future<String?> verifyRecoveryCodeForPasswordReset(String code) async {
    try {
      // Find the code and get user email
      final response = await _supabase
          .from('recovery_codes')
          .select('user_id, used')
          .eq('code', code.toUpperCase())
          .eq('used', false)
          .maybeSingle();

      if (response == null) {
        return null; // Code not found or already used
      }

      // Get user email
      final userResponse = await _supabase
          .from('users')
          .select('email')
          .eq('id', response['user_id'])
          .maybeSingle();

      if (userResponse == null) {
        return null;
      }

      // Mark code as used
      await _supabase
          .from('recovery_codes')
          .update({'used': true, 'used_at': DateTime.now().toIso8601String()})
          .eq('code', code.toUpperCase());

      return userResponse['email'] as String?;
    } catch (e) {
      rethrow;
    }
  }

  // Get all recovery codes for current user
  Future<List<Map<String, dynamic>>> getUserRecoveryCodes() async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final response = await _supabase
          .from('recovery_codes')
          .select()
          .eq('user_id', currentUserId!)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      rethrow;
    }
  }
}

