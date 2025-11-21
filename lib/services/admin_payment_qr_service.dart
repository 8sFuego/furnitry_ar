import 'package:supabase_flutter/supabase_flutter.dart';

class AdminPaymentQRService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get all payment QR codes
  Future<List<Map<String, dynamic>>> getAllPaymentQRCodes() async {
    try {
      final qrCodes = await _supabase
          .from('payment_qr_codes')
          .select()
          .order('payment_method')
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(qrCodes);
    } catch (e) {
      throw Exception('Failed to fetch payment QR codes: $e');
    }
  }

  // Get payment QR code by ID
  Future<Map<String, dynamic>?> getPaymentQRCodeById(String qrCodeId) async {
    try {
      final qrCode = await _supabase
          .from('payment_qr_codes')
          .select()
          .eq('id', qrCodeId)
          .maybeSingle();

      return qrCode;
    } catch (e) {
      throw Exception('Failed to fetch payment QR code: $e');
    }
  }

  // Get active QR code for a payment method
  Future<Map<String, dynamic>?> getActiveQRCode(String paymentMethod) async {
    try {
      final qrCode = await _supabase
          .from('payment_qr_codes')
          .select()
          .eq('payment_method', paymentMethod.toLowerCase())
          .eq('is_active', true)
          .maybeSingle();

      return qrCode;
    } catch (e) {
      return null;
    }
  }

  // Add new payment QR code
  Future<Map<String, dynamic>> addPaymentQRCode({
    required String paymentMethod,
    required String qrCodeImageUrl,
    String? accountName,
    String? accountNumber,
    bool isActive = true,
  }) async {
    try {
      // If setting as active, deactivate other QR codes for the same payment method
      if (isActive) {
        await _supabase
            .from('payment_qr_codes')
            .update({'is_active': false})
            .eq('payment_method', paymentMethod.toLowerCase())
            .eq('is_active', true);
      }

      final qrCode = await _supabase
          .from('payment_qr_codes')
          .insert({
            'payment_method': paymentMethod.toLowerCase(),
            'qr_code_image_url': qrCodeImageUrl,
            'account_name': accountName,
            'account_number': accountNumber,
            'is_active': isActive,
          })
          .select()
          .single();

      return qrCode;
    } catch (e) {
      throw Exception('Failed to add payment QR code: $e');
    }
  }

  // Update payment QR code
  Future<Map<String, dynamic>> updatePaymentQRCode({
    required String qrCodeId,
    String? paymentMethod,
    String? qrCodeImageUrl,
    String? accountName,
    String? accountNumber,
    bool? isActive,
  }) async {
    try {
      final updates = <String, dynamic>{};

      if (paymentMethod != null) {
        updates['payment_method'] = paymentMethod.toLowerCase();
      }
      if (qrCodeImageUrl != null) {
        updates['qr_code_image_url'] = qrCodeImageUrl;
      }
      if (accountName != null) {
        updates['account_name'] = accountName;
      }
      if (accountNumber != null) {
        updates['account_number'] = accountNumber;
      }
      if (isActive != null) {
        updates['is_active'] = isActive;
        
        // If setting as active, deactivate other QR codes for the same payment method
        if (isActive) {
          final currentQR = await getPaymentQRCodeById(qrCodeId);
          if (currentQR != null) {
            final method = paymentMethod?.toLowerCase() ?? currentQR['payment_method'] as String;
            await _supabase
                .from('payment_qr_codes')
                .update({'is_active': false})
                .eq('payment_method', method)
                .eq('is_active', true)
                .neq('id', qrCodeId);
          }
        }
      }

      if (updates.isEmpty) {
        throw Exception('No fields to update');
      }

      updates['updated_at'] = DateTime.now().toIso8601String();

      final qrCode = await _supabase
          .from('payment_qr_codes')
          .update(updates)
          .eq('id', qrCodeId)
          .select()
          .single();

      return qrCode;
    } catch (e) {
      throw Exception('Failed to update payment QR code: $e');
    }
  }

  // Delete payment QR code
  Future<void> deletePaymentQRCode(String qrCodeId) async {
    try {
      await _supabase
          .from('payment_qr_codes')
          .delete()
          .eq('id', qrCodeId);
    } catch (e) {
      throw Exception('Failed to delete payment QR code: $e');
    }
  }
}

