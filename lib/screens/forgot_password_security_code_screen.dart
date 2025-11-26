import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import '../services/auth_service.dart';
import '../services/sms_service.dart';
import '../services/security_code_service.dart';
import '../services/recovery_code_service.dart';

class ForgotPasswordSecurityCodeScreen extends StatefulWidget {
  const ForgotPasswordSecurityCodeScreen({super.key});

  @override
  State<ForgotPasswordSecurityCodeScreen> createState() => _ForgotPasswordSecurityCodeScreenState();
}

class _ForgotPasswordSecurityCodeScreenState extends State<ForgotPasswordSecurityCodeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneNumberController = TextEditingController();
  final _securityCodeController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _authService = AuthService();
  final _smsService = SmsService();
  final _securityCodeService = SecurityCodeService();
  final _recoveryCodeService = RecoveryCodeService();
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _codeVerified = false;
  bool _codeSent = false;
  String? _userEmail;

  @override
  void dispose() {
    _phoneNumberController.dispose();
    _securityCodeController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleGenerateCode() async {
    final phoneNumber = _phoneNumberController.text.trim();
    
    if (phoneNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your phone number'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Validate phone number format
    if (!_smsService.isValidPhoneNumber(phoneNumber)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invalid phone number format. Please use Philippine format (09XXXXXXXXX).'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Check if user exists with this phone number
      String? email;
      try {
        email = await _securityCodeService.getUserEmailByPhoneNumber(phoneNumber);
      } catch (e) {
        debugPrint('Error looking up user by phone number: $e');
        // If database lookup fails, show a dialog to manually enter email
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
          
          // Show dialog to enter email manually as fallback
          final emailController = TextEditingController();
          final enteredEmail = await showDialog<String>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Enter Email Address'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Unable to look up user by phone number. Please enter the email address associated with this phone number.',
                    style: TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Email Address',
                      hintText: 'user@example.com',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (emailController.text.trim().isNotEmpty) {
                      Navigator.of(context).pop(emailController.text.trim());
                    }
                  },
                  child: const Text('Continue'),
                ),
              ],
            ),
          );
          
          if (enteredEmail != null && enteredEmail.isNotEmpty) {
            email = enteredEmail;
            // Continue with the flow using the manually entered email
            setState(() {
              _isLoading = true;
            });
          } else {
            return; // User cancelled
          }
        } else {
          return;
        }
      }
      
      if (email == null || email.isEmpty) {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('No account found with phone number ${_maskPhoneNumber(phoneNumber)}. Please check your number or use email reset instead.'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
        }
        return;
      }
      
      debugPrint('Using email: $email for phone: $phoneNumber');

      // Generate a 6-digit security code
      final code = _securityCodeService.generateSecurityCode();

      // Store code in database with phone number
      await _securityCodeService.storeSecurityCode(
        phoneNumber: phoneNumber,
        code: code,
      );

      // Try to send SMS via IPROG SMS
      bool smsSent = false;
      try {
        await _smsService.sendSecurityCode(
          phoneNumber: phoneNumber,
          code: code,
        );
        smsSent = true;
      } catch (e) {
        debugPrint('SMS sending failed, but code is stored: $e');
        // Continue - code is still stored and can be verified
      }
      
      // Store email for later use in password reset
      _userEmail = email;
      
      if (mounted) {
        setState(() {
          _isLoading = false;
          _codeSent = true;
        });

        if (smsSent) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Security code sent to ${_maskPhoneNumber(phoneNumber)}'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 3),
            ),
          );
        } else {
          // Show code in development mode or provide helpful message
          if (kDebugMode) {
            // In debug mode, show the code for testing
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SMS could not be sent (network issue).',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text('Your code is: $code (for testing)'),
                    const SizedBox(height: 4),
                    const Text('You can still enter the code to continue.'),
                  ],
                ),
                backgroundColor: Colors.orange,
                duration: const Duration(seconds: 10),
              ),
            );
          } else {
            // In production, show a user-friendly message
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Unable to send SMS. Please check your internet connection.',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    const Text('The code has been generated. Please try again or contact support.'),
                  ],
                ),
                backgroundColor: Colors.orange,
                duration: const Duration(seconds: 5),
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        
        String errorMessage = e.toString().replaceAll('Exception: ', '');
        if (errorMessage.contains('Failed host lookup') || 
            errorMessage.contains('SocketException') ||
            errorMessage.contains('network')) {
          errorMessage = 'Network error: Please check your internet connection and try again.';
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $errorMessage'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  String _maskPhoneNumber(String phoneNumber) {
    if (phoneNumber.length <= 4) return phoneNumber;
    final last4 = phoneNumber.substring(phoneNumber.length - 4);
    return '****$last4';
  }

  Future<void> _handleVerifyCode() async {
    if (_securityCodeController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter the security code'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final code = _securityCodeController.text.trim().toUpperCase();

    // Check if it's a recovery code (8 characters) or security code (6 digits)
    final isRecoveryCode = code.length == 8 && !code.contains(RegExp(r'[^A-Z0-9]'));
    final isSecurityCode = code.length == 6 && code.contains(RegExp(r'^[0-9]+$'));

    if (!isRecoveryCode && !isSecurityCode) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid 6-digit security code or 8-character recovery code'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      String? email;

      if (isRecoveryCode) {
        // Verify recovery code
        email = await _recoveryCodeService.verifyRecoveryCodeForPasswordReset(code);
      } else {
        // Verify security code
        final phoneNumber = _phoneNumberController.text.trim();
        email = await _securityCodeService.verifySecurityCode(
          phoneNumber: phoneNumber,
          code: code,
        );
      }

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        if (email != null && email.isNotEmpty) {
          _userEmail = email;
          setState(() {
            _codeVerified = true;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(isRecoveryCode 
                ? 'Recovery code verified successfully!'
                : 'Security code verified successfully!'),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Invalid or expired code. Please try again.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error verifying code: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _handleResetPassword() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_newPasswordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Passwords do not match'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!_codeVerified) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please verify the security code first'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      if (_userEmail == null || _userEmail!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to retrieve email. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      // Since we've verified the security code, we need to reset the password
      // We'll use Supabase's password reset flow
      // Note: For a more direct approach, you could create a server-side function
      // that allows password reset with verified security code
      
      await _authService.resetPassword(_userEmail!);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Password reset link sent to your email. Please check your email to complete the reset.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 5),
          ),
        );
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString().replaceAll('Exception: ', '')}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.brown.shade700,
              Colors.brown.shade500,
              Colors.brown.shade300,
            ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 20),

                  // Back Button
                  Align(
                    alignment: Alignment.topLeft,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Logo
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.security,
                        size: 60,
                        color: Colors.white,
                      ),
                    ),
                  ),

                  const SizedBox(height: 40),

                  // Title
                  const Text(
                    'Reset via Security Code',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _codeVerified
                        ? 'Enter your new password'
                        : _codeSent
                            ? 'Enter the security code sent to your phone or a recovery code'
                            : 'Enter your phone number to receive a security code via SMS, or use a recovery code',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.white.withOpacity(0.9),
                    ),
                  ),

                  const SizedBox(height: 40),

                  // Phone Number Field
                  TextFormField(
                    controller: _phoneNumberController,
                    keyboardType: TextInputType.phone,
                    enabled: !_codeVerified && !_codeSent,
                    style: const TextStyle(color: Colors.white),
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(11),
                    ],
                    decoration: InputDecoration(
                      labelText: 'Phone Number',
                      hintText: '09XXXXXXXXX',
                      labelStyle: TextStyle(color: Colors.white.withOpacity(0.8)),
                      hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                      prefixIcon: const Icon(Icons.phone, color: Colors.white70),
                      filled: true,
                      fillColor: Colors.white.withOpacity(0.2),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: Colors.white.withOpacity(0.3),
                          width: 1,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: Colors.white,
                          width: 2,
                        ),
                      ),
                      errorStyle: const TextStyle(color: Colors.white),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your phone number';
                      }
                      if (!_smsService.isValidPhoneNumber(value)) {
                        return 'Please enter a valid Philippine phone number (09XXXXXXXXX)';
                      }
                      return null;
                    },
                  ),

                  if (!_codeVerified) ...[
                    const SizedBox(height: 20),

                    // Generate Code Button
                    ElevatedButton(
                      onPressed: _isLoading ? null : _handleGenerateCode,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.brown.shade700,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.brown,
                                ),
                              ),
                            )
                          : const Text(
                              'Generate Security Code',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),

                    if (_codeSent) ...[
                      const SizedBox(height: 20),

                      // Security Code or Recovery Code Field
                      TextFormField(
                        controller: _securityCodeController,
                        keyboardType: TextInputType.text,
                        textCapitalization: TextCapitalization.characters,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: 'Security Code or Recovery Code',
                          hintText: '6-digit code or 8-character recovery code',
                          labelStyle: TextStyle(color: Colors.white.withOpacity(0.8)),
                          hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                          prefixIcon: const Icon(Icons.lock_outline, color: Colors.white70),
                          filled: true,
                          fillColor: Colors.white.withOpacity(0.2),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: Colors.white.withOpacity(0.3),
                              width: 1,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Colors.white,
                              width: 2,
                            ),
                          ),
                          errorStyle: const TextStyle(color: Colors.white),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter the code';
                          }
                          final code = value.trim().toUpperCase();
                          final isRecoveryCode = code.length == 8 && !code.contains(RegExp(r'[^A-Z0-9]'));
                          final isSecurityCode = code.length == 6 && code.contains(RegExp(r'^[0-9]+$'));
                          if (!isRecoveryCode && !isSecurityCode) {
                            return 'Enter 6-digit code or 8-character recovery code';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 20),

                      // Verify Code Button
                      ElevatedButton(
                        onPressed: _handleVerifyCode,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.brown.shade700,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Verify Code',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],

                  if (_codeVerified) ...[
                    const SizedBox(height: 20),

                    // New Password Field
                    TextFormField(
                      controller: _newPasswordController,
                      obscureText: _obscurePassword,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'New Password',
                        labelStyle: TextStyle(color: Colors.white.withOpacity(0.8)),
                        prefixIcon: const Icon(Icons.lock, color: Colors.white70),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility
                                : Icons.visibility_off,
                            color: Colors.white70,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                        filled: true,
                        fillColor: Colors.white.withOpacity(0.2),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: Colors.white.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Colors.white,
                            width: 2,
                          ),
                        ),
                        errorStyle: const TextStyle(color: Colors.white),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter a new password';
                        }
                        if (value.length < 6) {
                          return 'Password must be at least 6 characters';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 20),

                    // Confirm Password Field
                    TextFormField(
                      controller: _confirmPasswordController,
                      obscureText: _obscureConfirmPassword,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Confirm New Password',
                        labelStyle: TextStyle(color: Colors.white.withOpacity(0.8)),
                        prefixIcon: const Icon(Icons.lock_outline, color: Colors.white70),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureConfirmPassword
                                ? Icons.visibility
                                : Icons.visibility_off,
                            color: Colors.white70,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscureConfirmPassword = !_obscureConfirmPassword;
                            });
                          },
                        ),
                        filled: true,
                        fillColor: Colors.white.withOpacity(0.2),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: Colors.white.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Colors.white,
                            width: 2,
                          ),
                        ),
                        errorStyle: const TextStyle(color: Colors.white),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please confirm your password';
                        }
                        if (value != _newPasswordController.text) {
                          return 'Passwords do not match';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 30),

                    // Reset Password Button
                    ElevatedButton(
                      onPressed: _isLoading ? null : _handleResetPassword,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.brown.shade700,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 4,
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.brown,
                                ),
                              ),
                            )
                          : const Text(
                              'Reset Password',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

