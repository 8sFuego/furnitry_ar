import 'package:flutter/material.dart';
import '../services/preferences_service.dart';

class ARSettingsScreen extends StatefulWidget {
  const ARSettingsScreen({super.key});

  @override
  State<ARSettingsScreen> createState() => _ARSettingsScreenState();
}

class _ARSettingsScreenState extends State<ARSettingsScreen> {
  final _preferencesService = PreferencesService();
  bool _isLoading = true;
  bool _isSaving = false;

  bool _obstacleDetectionEnabled = true;
  String _arQuality = 'high';
  bool _notificationsEnabled = true;
  bool _emailNotifications = true;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final preferences = await _preferencesService.getUserPreferences();
      setState(() {
        _obstacleDetectionEnabled = preferences['obstacle_detection_enabled'] as bool? ?? true;
        _arQuality = preferences['ar_quality'] as String? ?? 'high';
        _notificationsEnabled = preferences['notifications_enabled'] as bool? ?? true;
        _emailNotifications = preferences['email_notifications'] as bool? ?? true;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading preferences: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _savePreferences() async {
    setState(() {
      _isSaving = true;
    });

    try {
      await _preferencesService.updatePreferences(
        obstacleDetectionEnabled: _obstacleDetectionEnabled,
        arQuality: _arQuality,
        notificationsEnabled: _notificationsEnabled,
        emailNotifications: _emailNotifications,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Settings saved successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving preferences: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() {
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('AR Settings')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('AR Settings'),
        actions: [
          if (_isSaving)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.save),
              onPressed: _savePreferences,
              tooltip: 'Save Settings',
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Info Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.blue.shade700),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Customize your AR viewing experience and notification preferences.',
                      style: TextStyle(
                        color: Colors.blue.shade900,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // AR Settings Section
            _buildSectionHeader('Augmented Reality', Icons.view_in_ar),
            const SizedBox(height: 12),

            // Obstacle Detection Toggle
            Card(
              child: SwitchListTile(
                title: const Text('Obstacle Detection'),
                subtitle: const Text(
                  'Enable detection of obstacles in your environment when viewing furniture in AR',
                ),
                value: _obstacleDetectionEnabled,
                onChanged: (value) {
                  setState(() {
                    _obstacleDetectionEnabled = value;
                  });
                },
                secondary: Icon(
                  _obstacleDetectionEnabled ? Icons.visibility : Icons.visibility_off,
                  color: _obstacleDetectionEnabled ? Colors.green : Colors.grey,
                ),
              ),
            ),

            const SizedBox(height: 12),

            // AR Quality Selection
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.high_quality, color: Colors.brown.shade700),
                        const SizedBox(width: 12),
                        const Text(
                          'AR Quality',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    RadioListTile<String>(
                      title: const Text('Low'),
                      subtitle: const Text('Faster performance, lower quality'),
                      value: 'low',
                      groupValue: _arQuality,
                      onChanged: (value) {
                        setState(() {
                          _arQuality = value!;
                        });
                      },
                      contentPadding: EdgeInsets.zero,
                    ),
                    RadioListTile<String>(
                      title: const Text('Medium'),
                      subtitle: const Text('Balanced performance and quality'),
                      value: 'medium',
                      groupValue: _arQuality,
                      onChanged: (value) {
                        setState(() {
                          _arQuality = value!;
                        });
                      },
                      contentPadding: EdgeInsets.zero,
                    ),
                    RadioListTile<String>(
                      title: const Text('High'),
                      subtitle: const Text('Best quality, may be slower'),
                      value: 'high',
                      groupValue: _arQuality,
                      onChanged: (value) {
                        setState(() {
                          _arQuality = value!;
                        });
                      },
                      contentPadding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Notifications Section
            _buildSectionHeader('Notifications', Icons.notifications),
            const SizedBox(height: 12),

            // App Notifications Toggle
            Card(
              child: SwitchListTile(
                title: const Text('Push Notifications'),
                subtitle: const Text(
                  'Receive notifications about orders, messages, and updates',
                ),
                value: _notificationsEnabled,
                onChanged: (value) {
                  setState(() {
                    _notificationsEnabled = value;
                  });
                },
                secondary: Icon(
                  _notificationsEnabled ? Icons.notifications_active : Icons.notifications_off,
                  color: _notificationsEnabled ? Colors.green : Colors.grey,
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Email Notifications Toggle
            Card(
              child: SwitchListTile(
                title: const Text('Email Notifications'),
                subtitle: const Text(
                  'Receive email updates about your orders and account',
                ),
                value: _emailNotifications,
                onChanged: (value) {
                  setState(() {
                    _emailNotifications = value;
                  });
                },
                secondary: Icon(
                  _emailNotifications ? Icons.email : Icons.email_outlined,
                  color: _emailNotifications ? Colors.green : Colors.grey,
                ),
              ),
            ),

            const SizedBox(height: 32),

            // Save Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isSaving ? null : _savePreferences,
                icon: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Icon(Icons.save),
                label: Text(_isSaving ? 'Saving...' : 'Save Settings'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.brown.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: Colors.brown.shade700),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.brown.shade700,
          ),
        ),
      ],
    );
  }
}

