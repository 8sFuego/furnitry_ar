import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Service for sending SMS via IPROG SMS
class SmsService {
  // Get API token from environment variables
  String? get _apiToken => dotenv.env['IPROGSMS_API_TOKEN'];
  // IPROG SMS API endpoint - can be overridden in .env
  // Try sms.iprogtech.com if api.iprogsms.com doesn't work
  String get _apiUrl => dotenv.env['IPROGSMS_API_URL'] ?? 
      'https://sms.iprogtech.com/send';

  /// Send SMS via IPROG SMS
  /// 
  /// [phoneNumber] - Recipient phone number (should be in format: 09XXXXXXXXX for Philippines)
  /// [message] - Message content to send
  /// 
  /// Returns true if SMS was sent successfully, false otherwise
  Future<bool> sendSms({
    required String phoneNumber,
    required String message,
  }) async {
    try {
      if (_apiToken == null || _apiToken!.isEmpty) {
        debugPrint('IPROG SMS API token not configured');
        throw Exception('SMS service not configured. Please set IPROGSMS_API_TOKEN in .env file');
      }

      // Format phone number (remove spaces, dashes, etc.)
      final formattedPhone = _formatPhoneNumber(phoneNumber);

      // Prepare request
      // IPROG SMS API format: { "to": "phone_number", "message": "message_text" }
      final response = await http.post(
        Uri.parse(_apiUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiToken',
        },
        body: jsonEncode({
          'to': formattedPhone,
          'message': message,
        }),
      ).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('SMS request timeout');
        },
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        debugPrint('SMS sent successfully: $responseData');
        return true;
      } else if (response.statusCode == 502) {
        debugPrint('SMS service unavailable (502 Bad Gateway): ${response.body}');
        throw Exception('SMS service is currently unavailable. Please try again later or contact support.');
      } else {
        debugPrint('Failed to send SMS: ${response.statusCode} - ${response.body}');
        throw Exception('Failed to send SMS (${response.statusCode}): ${response.body}');
      }
    } catch (e) {
      debugPrint('Error sending SMS: $e');
      rethrow;
    }
  }

  /// Send security code via SMS
  /// 
  /// [phoneNumber] - Recipient phone number
  /// [code] - 6-digit security code
  /// 
  /// Returns true if SMS was sent successfully
  Future<bool> sendSecurityCode({
    required String phoneNumber,
    required String code,
  }) async {
    final message = 'Your FurniTry AR security code is: $code. This code will expire in 10 minutes.';
    return await sendSms(phoneNumber: phoneNumber, message: message);
  }

  /// Format phone number for IPROG SMS
  /// IPROG SMS expects Philippine phone numbers in format: 09XXXXXXXXX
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

  /// Validate phone number format (Philippine format)
  bool isValidPhoneNumber(String phoneNumber) {
    final cleaned = _formatPhoneNumber(phoneNumber);
    // Philippine mobile numbers: 09XXXXXXXXX (11 digits starting with 0)
    return RegExp(r'^09\d{9}$').hasMatch(cleaned);
  }
}

