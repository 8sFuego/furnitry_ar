import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_embed_unity/flutter_embed_unity.dart';

class Furniture3DViewerScreen extends StatefulWidget {
  final String furnitureId;
  final String furnitureName;
  final String? modelUrl;

  const Furniture3DViewerScreen({
    super.key,
    required this.furnitureId,
    required this.furnitureName,
    this.modelUrl,
  });

  @override
  State<Furniture3DViewerScreen> createState() => _Furniture3DViewerScreenState();
}

class _Furniture3DViewerScreenState extends State<Furniture3DViewerScreen> {
  String unityMessage = "Initializing...";
  bool _showErrorView = false;
  bool _isInitializing = true;
  bool _hasSentModelData = false;

  @override
  void initState() {
    super.initState();
    // Hide status bar and navigation bar for immersive experience
    // Using immersiveSticky to keep it hidden even after user interactions
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    
    // Check for Unity error after a delay to allow EmbedUnity to initialize
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _isInitializing) {
        // If still initializing after 3 seconds, likely an error
        setState(() {
          _isInitializing = false;
          // Check if we got an error message
          if (unityMessage.contains("Unity library not found") || 
              unityMessage.contains("not correctly linked") ||
              unityMessage.contains("required setup steps")) {
            _showErrorView = true;
          }
        });
      }
    });
  }

  void _sendModelDataToUnity() {
    if (_hasSentModelData || widget.modelUrl == null || widget.modelUrl!.isEmpty) {
      return;
    }

    try {
      // Create JSON payload with furniture data
      final modelData = {
        'furnitureId': widget.furnitureId,
        'modelUrl': widget.modelUrl,
        'furnitureName': widget.furnitureName,
      };

      final jsonString = jsonEncode(modelData);
      
      // Send to Unity via FlutterBridge GameObject
      sendToUnity(
        "FlutterBridge",        // Unity GameObject name
        "LoadFurnitureModel",   // Unity method name
        jsonString,             // JSON string with furniture data
      );

      setState(() {
        _hasSentModelData = true;
      });
      
      debugPrint("Flutter → Unity: Sent model data - ID: ${widget.furnitureId}, URL: ${widget.modelUrl}");
    } catch (e) {
      debugPrint("Error sending model data to Unity: $e");
    }
  }

  @override
  void dispose() {
    // Restore system UI when leaving this screen
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
      ),
    );
    super.dispose();
  }

  Widget _buildUnityViewer() {
    if (_showErrorView) {
      return _buildErrorView();
    }

    return Stack(
      children: [
        EmbedUnity(
          onMessageFromUnity: (msg) {
            setState(() {
              unityMessage = msg;
              _isInitializing = false;
              // Check if the message indicates an error
              if (msg.contains("Unity library not found") || 
                  msg.contains("not correctly linked") ||
                  msg.contains("required setup steps") ||
                  msg.contains("settings.gradle") ||
                  msg.contains("build.gradle")) {
                _showErrorView = true;
              }
            });
            debugPrint("Unity → Flutter: $msg");
            
            // When Unity is ready, send the model data
            if (msg.toLowerCase().contains("ready") || msg.toLowerCase().contains("unity_ready")) {
              // Wait a bit for Unity to fully initialize
              Future.delayed(const Duration(milliseconds: 500), () {
                if (mounted) {
                  _sendModelDataToUnity();
                }
              });
            }
          },
        ),
        if (_isInitializing)
          Container(
            color: Colors.white,
            child: const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text(
                    "Loading 3D Viewer...",
                    style: TextStyle(fontSize: 16),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildErrorView() {
    return Container(
      color: Colors.grey.shade100,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: 64,
                color: Colors.orange.shade700,
              ),
              const SizedBox(height: 16),
              Text(
                "Unity 3D Viewer Not Available",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade800,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Setup Required:",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.orange.shade900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "The Unity library is not properly configured. This feature is currently in development/testing.",
                      style: TextStyle(
                        color: Colors.orange.shade900,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      "To enable the 3D viewer:",
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.orange.shade900,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "• Follow the flutter_embed_unity setup guide\n"
                      "• Configure settings.gradle\n"
                      "• Configure properties.gradle\n"
                      "• Configure app module's build.gradle",
                      style: TextStyle(
                        color: Colors.orange.shade900,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.furnitureName),
        backgroundColor: Colors.brown.shade700,
        foregroundColor: Colors.white,
      ),
      body: _buildUnityViewer(),
    );
  }
}

