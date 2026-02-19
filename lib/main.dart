// lib/main.dart

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'screens/lobby_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _requestPermissions();
  runApp(const VideoCallApp());
}

/// Request camera + microphone permissions at app startup.
/// WebRTC getUserMedia() will silently fail if these are not granted.
Future<void> _requestPermissions() async {
  final statuses = await [
    Permission.camera,
    Permission.microphone,
  ].request();

  final cameraGranted = statuses[Permission.camera]?.isGranted ?? false;
  final micGranted = statuses[Permission.microphone]?.isGranted ?? false;

  if (!cameraGranted || !micGranted) {
    // Permissions permanently denied — user must go to Settings.
    // The call screen will show an error message in this case.
    debugPrint('[Permissions] Camera: $cameraGranted, Mic: $micGranted');
  }
}

class VideoCallApp extends StatelessWidget {
  const VideoCallApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'P2P Video Call',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        colorScheme: ColorScheme.dark(
          primary: Colors.blueAccent,
          surface: const Color(0xFF1A1A2E),
        ),
      ),
      home: const LobbyScreen(),
    );
  }
}