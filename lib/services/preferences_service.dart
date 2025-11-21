import 'package:supabase_flutter/supabase_flutter.dart';

class PreferencesService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user ID
  String? get currentUserId => _supabase.auth.currentUser?.id;

  // Get user preferences (creates default if doesn't exist)
  Future<Map<String, dynamic>> getUserPreferences() async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Try to get existing preferences
      final preferences = await _supabase
          .from('user_preferences')
          .select()
          .eq('customer_id', currentUserId!)
          .maybeSingle();

      if (preferences != null) {
        return preferences;
      }

      // Create default preferences if they don't exist
      final defaultPreferences = await _supabase
          .from('user_preferences')
          .insert({
            'customer_id': currentUserId!,
            'obstacle_detection_enabled': true,
            'ar_quality': 'high',
            'notifications_enabled': true,
            'email_notifications': true,
          })
          .select()
          .single();

      return defaultPreferences;
    } catch (e) {
      rethrow;
    }
  }

  // Update obstacle detection setting
  Future<void> updateObstacleDetection(bool enabled) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Ensure preferences exist first
      await getUserPreferences();

      await _supabase
          .from('user_preferences')
          .update({
            'obstacle_detection_enabled': enabled,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('customer_id', currentUserId!);
    } catch (e) {
      rethrow;
    }
  }

  // Update AR quality setting
  Future<void> updateARQuality(String quality) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    if (!['low', 'medium', 'high'].contains(quality)) {
      throw Exception('Invalid AR quality. Must be low, medium, or high');
    }

    try {
      // Ensure preferences exist first
      await getUserPreferences();

      await _supabase
          .from('user_preferences')
          .update({
            'ar_quality': quality,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('customer_id', currentUserId!);
    } catch (e) {
      rethrow;
    }
  }

  // Update notifications setting
  Future<void> updateNotifications(bool enabled) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Ensure preferences exist first
      await getUserPreferences();

      await _supabase
          .from('user_preferences')
          .update({
            'notifications_enabled': enabled,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('customer_id', currentUserId!);
    } catch (e) {
      rethrow;
    }
  }

  // Update email notifications setting
  Future<void> updateEmailNotifications(bool enabled) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Ensure preferences exist first
      await getUserPreferences();

      await _supabase
          .from('user_preferences')
          .update({
            'email_notifications': enabled,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('customer_id', currentUserId!);
    } catch (e) {
      rethrow;
    }
  }

  // Update all preferences at once
  Future<void> updatePreferences({
    bool? obstacleDetectionEnabled,
    String? arQuality,
    bool? notificationsEnabled,
    bool? emailNotifications,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Ensure preferences exist first
      await getUserPreferences();

      final updateData = <String, dynamic>{};
      if (obstacleDetectionEnabled != null) {
        updateData['obstacle_detection_enabled'] = obstacleDetectionEnabled;
      }
      if (arQuality != null) {
        if (!['low', 'medium', 'high'].contains(arQuality)) {
          throw Exception('Invalid AR quality. Must be low, medium, or high');
        }
        updateData['ar_quality'] = arQuality;
      }
      if (notificationsEnabled != null) {
        updateData['notifications_enabled'] = notificationsEnabled;
      }
      if (emailNotifications != null) {
        updateData['email_notifications'] = emailNotifications;
      }

      if (updateData.isNotEmpty) {
        updateData['updated_at'] = DateTime.now().toIso8601String();
        await _supabase
            .from('user_preferences')
            .update(updateData)
            .eq('customer_id', currentUserId!);
      }
    } catch (e) {
      rethrow;
    }
  }
}

