import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:app_links/app_links.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DeepLinkService {
  final _appLinks = AppLinks();
  SupabaseClient get _supabase => Supabase.instance.client;
  final _deepLinkController = StreamController<Uri>.broadcast();
  bool _hasReceivedPasswordResetLink = false;
  
  Stream<Uri> get deepLinkStream => _deepLinkController.stream;
  bool get hasReceivedPasswordResetLink => _hasReceivedPasswordResetLink;

  /// Initialize deep link handling
  void initialize() {
    // Handle initial link (if app was opened from a link)
    _appLinks.getInitialLink().then((uri) {
      if (uri != null) {
        debugPrint('Initial deep link: $uri');
        if (isPasswordResetLink(uri)) {
          _hasReceivedPasswordResetLink = true;
        }
        _deepLinkController.add(uri);
        _handleDeepLink(uri);
      }
    }).catchError((error) {
      debugPrint('Error getting initial link: $error');
    });

    // Handle links when app is already running
    _appLinks.uriLinkStream.listen((uri) {
      debugPrint('Deep link received: $uri');
      if (isPasswordResetLink(uri)) {
        _hasReceivedPasswordResetLink = true;
      }
      _deepLinkController.add(uri);
      _handleDeepLink(uri);
    }, onError: (error) {
      debugPrint('Error in deep link stream: $error');
    });
  }

  /// Handle a deep link URI
  Future<void> _handleDeepLink(Uri uri) async {
    debugPrint('Handling deep link: $uri');
    debugPrint('Scheme: ${uri.scheme}, Host: ${uri.host}, Path: ${uri.path}');
    debugPrint('Fragment: ${uri.fragment}');
    debugPrint('Query: ${uri.query}');
    
    // Check if this is a password reset link
    final isPasswordReset = uri.host == 'reset-password' || 
                           uri.path.contains('reset-password') ||
                           uri.queryParameters.containsKey('code');
    
    if (!isPasswordReset) {
      debugPrint('Not a password reset link, ignoring');
      return;
    }
    
    debugPrint('Password reset link detected, processing...');
    
    // Handle password reset deep link
    // Supabase can send either:
    // 1. PKCE code: furnitryar://reset-password?code=xxx
    // 2. Tokens in hash: furnitryar://reset-password#access_token=xxx&refresh_token=xxx&type=recovery
    // 3. Tokens in query: furnitryar://reset-password?access_token=xxx&refresh_token=xxx&type=recovery
    
    final code = uri.queryParameters['code'];

    // Check for PKCE code first (most common with PKCE flow)
    if (code != null) {
      debugPrint('Found PKCE code in query, attempting to exchange for session');
      try {
        // Exchange the code for a session
        await _supabase.auth.exchangeCodeForSession(code);
        debugPrint('Successfully exchanged code for session');
        
        // Wait for the session to be set and auth state to update
        await Future.delayed(const Duration(milliseconds: 800));
        
        // Verify session was created
        final session = _supabase.auth.currentSession;
        if (session != null) {
          debugPrint('Session created from code exchange - session exists');
        } else {
          debugPrint('Warning: Code exchanged but no session found');
        }
      } catch (e) {
        debugPrint('Error exchanging code for session: $e');
        // Even if exchange fails, Supabase might have handled it via auth state change
      }
    } else {
      // Try to recover session from the URL directly
      try {
        debugPrint('Attempting to recover session from URL: ${uri.toString()}');
        await _supabase.auth.recoverSession(uri.toString());
        debugPrint('Session recovery attempted');
        
        // Wait for session to be set
        await Future.delayed(const Duration(milliseconds: 800));
        
        final session = _supabase.auth.currentSession;
        if (session != null) {
          debugPrint('Session recovered from URL - session exists');
        }
      } catch (e) {
        debugPrint('Error recovering session: $e');
      }
    }
    
    // Also check if Supabase automatically handled it
    await Future.delayed(const Duration(milliseconds: 500));
    final finalSession = _supabase.auth.currentSession;
    if (finalSession != null) {
      debugPrint('Final check: Session exists after deep link processing');
    }
    
    debugPrint('Deep link handled');
  }

  /// Check if a URI is a password reset link
  bool isPasswordResetLink(Uri uri) {
    return uri.host == 'reset-password' || 
           uri.path.contains('reset-password') ||
           uri.queryParameters.containsKey('code') ||
           uri.fragment.contains('type=recovery');
  }

  /// Extract tokens from a deep link URI
  Map<String, String?> extractTokens(Uri uri) {
    String? accessToken;
    String? refreshToken;
    String? type;
    String? code;

    // Check for PKCE code
    code = uri.queryParameters['code'];

    // Check hash fragment for tokens
    if (uri.fragment.isNotEmpty) {
      final fragmentParams = Uri.splitQueryString(uri.fragment);
      accessToken = fragmentParams['access_token'];
      refreshToken = fragmentParams['refresh_token'];
      type = fragmentParams['type'];
    }
    
    // Fallback to query parameters for tokens
    if (accessToken == null) {
      accessToken = uri.queryParameters['access_token'];
      refreshToken = uri.queryParameters['refresh_token'];
      type = uri.queryParameters['type'];
    }

    return {
      'code': code,
      'accessToken': accessToken,
      'refreshToken': refreshToken,
      'type': type,
    };
  }

  void dispose() {
    _deepLinkController.close();
  }
}

