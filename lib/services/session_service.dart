import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Service to handle authentication session management and state changes
class SessionService {
  SupabaseClient get _supabase => Supabase.instance.client;
  StreamSubscription<AuthState>? _authSubscription;
  final _sessionController = StreamController<SessionState>.broadcast();
  
  Stream<SessionState> get sessionStream => _sessionController.stream;

  /// Initialize session service and listen to auth state changes
  void initialize() {
    try {
      // Check initial session state
      _checkInitialSession();
      
      _authSubscription = _supabase.auth.onAuthStateChange.listen((AuthState state) {
        final event = state.event;
        final session = state.session;
        
        debugPrint('Auth state changed: event=$event, hasSession=${session != null}');
        
        // Determine session state
        SessionState sessionState;
        if (session != null) {
          if (event == AuthChangeEvent.passwordRecovery) {
            debugPrint('Password recovery event detected!');
            sessionState = SessionStatePasswordRecovery(session);
          } else if (event == AuthChangeEvent.signedIn) {
            sessionState = SessionStateAuthenticated(session);
          } else if (event == AuthChangeEvent.tokenRefreshed) {
            // Check if this might be a recovery session
            // Recovery sessions often trigger token refresh
            sessionState = SessionStateAuthenticated(session);
          } else {
            sessionState = SessionStateAuthenticated(session);
          }
        } else {
          sessionState = SessionStateUnauthenticated();
        }
        
        _sessionController.add(sessionState);
      });
    } catch (e) {
      // Supabase might not be initialized yet, log and retry later
      debugPrint('Error initializing SessionService (Supabase may not be ready): $e');
      // The service will be initialized when Supabase is ready
    }
  }

  /// Check initial session state when app starts
  void _checkInitialSession() {
    try {
      final session = currentSession;
      if (session != null) {
        // If we have a session on init, it might be from a deep link
        // We'll emit it as authenticated for now, but the deep link handler will
        // determine if it's a recovery session
        debugPrint('Initial session found on startup');
        _sessionController.add(SessionStateAuthenticated(session));
      }
    } catch (e) {
      // Supabase might not be initialized yet, ignore for now
      debugPrint('Could not check initial session (Supabase may not be ready): $e');
    }
  }

  /// Get current session
  Session? get currentSession => _supabase.auth.currentSession;

  /// Get current user
  User? get currentUser => _supabase.auth.currentUser;

  /// Check if user is authenticated
  bool get isAuthenticated => currentUser != null;

  /// Check if current session is a password recovery session
  bool get isPasswordRecoverySession {
    final session = currentSession;
    if (session == null) return false;
    
    // Check if this is a recovery session by looking at the user's metadata
    // or by checking if the session was created from a password recovery flow
    // This is a heuristic - Supabase doesn't explicitly mark recovery sessions
    // but we can infer it from the auth state change event
    return false; // Will be determined by auth state change events
  }

  /// Update password (used after password reset)
  Future<void> updatePassword(String newPassword) async {
    try {
      if (currentUser == null) {
        throw Exception('User not authenticated');
      }
      
      await _supabase.auth.updateUser(
        UserAttributes(password: newPassword),
      );
      debugPrint('Password updated successfully');
    } catch (e) {
      debugPrint('Error updating password: $e');
      rethrow;
    }
  }

  /// Set session from tokens (used for deep linking)
  Future<void> setSessionFromTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    try {
      // Construct URL with tokens in hash fragment (Supabase format)
      final url = 'furnitryar://reset-password#access_token=$accessToken&refresh_token=$refreshToken&type=recovery';
      await _supabase.auth.recoverSession(url);
      debugPrint('Session set from tokens');
    } catch (e) {
      debugPrint('Error setting session from tokens: $e');
      rethrow;
    }
  }

  /// Exchange code for session (PKCE flow)
  Future<void> exchangeCodeForSession(String code) async {
    try {
      await _supabase.auth.exchangeCodeForSession(code);
      debugPrint('Code exchanged for session successfully');
    } catch (e) {
      debugPrint('Error exchanging code for session: $e');
      rethrow;
    }
  }

  /// Recover session from URL
  Future<void> recoverSessionFromUrl(String url) async {
    try {
      await _supabase.auth.recoverSession(url);
      debugPrint('Session recovered from URL');
    } catch (e) {
      debugPrint('Error recovering session from URL: $e');
      rethrow;
    }
  }

  void dispose() {
    _authSubscription?.cancel();
    _sessionController.close();
  }
}

/// Represents different session states
sealed class SessionState {
  const SessionState();
}

class SessionStateAuthenticated extends SessionState {
  final Session session;
  const SessionStateAuthenticated(this.session);
}

class SessionStatePasswordRecovery extends SessionState {
  final Session session;
  const SessionStatePasswordRecovery(this.session);
}

class SessionStateUnauthenticated extends SessionState {
  const SessionStateUnauthenticated();
}

