// lib/screens/lobby_screen.dart
//
// PREMIUM LOBBY: Full-screen camera preview with glassmorphism overlay,
// mic/camera toggles, and animated join button.

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../theme/app_theme.dart';
import '../widgets/glass_container.dart';
import '../widgets/circle_button.dart';
import 'call_screen.dart';

class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key, this.prefillRoomId});

  /// When provided, the Room ID field is pre-filled (used by "Create Meeting").
  final String? prefillRoomId;

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen>
    with SingleTickerProviderStateMixin {
  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _localRenderer = RTCVideoRenderer();

  bool _isCameraOn = true;
  bool _isMicOn = true;
  bool _previewReady = false;
  MediaStream? _previewStream;

  late final AnimationController _pulseCtrl;
  late final Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
    // Pre-fill room ID if coming from "Create Meeting"
    if (widget.prefillRoomId != null) {
      _controller.text = widget.prefillRoomId!;
    }
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _pulseAnim = Tween(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );
    _startPreview();
  }

  Future<void> _startPreview() async {
    try {
      await _localRenderer.initialize();
      _previewStream = await navigator.mediaDevices.getUserMedia({
        'video': {'facingMode': 'user'},
        'audio': true,
      });
      _localRenderer.srcObject = _previewStream;
      if (mounted) setState(() => _previewReady = true);
    } catch (_) {
      if (mounted) setState(() => _previewReady = false);
    }
  }

  void _toggleCamera() {
    _previewStream?.getVideoTracks().forEach((t) {
      t.enabled = !_isCameraOn;
    });
    setState(() => _isCameraOn = !_isCameraOn);
  }

  void _toggleMic() {
    _previewStream?.getAudioTracks().forEach((t) {
      t.enabled = !_isMicOn;
    });
    setState(() => _isMicOn = !_isMicOn);
  }

  void _joinRoom() {
    if (!_formKey.currentState!.validate()) return;
    // Stop preview stream before handing off to call screen
    _previewStream?.getTracks().forEach((t) => t.stop());
    _localRenderer.srcObject = null;
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, a1, a2) => CallScreen(
          roomId: _controller.text.trim(),
          initialMicOn: _isMicOn,
          initialCameraOn: _isCameraOn,
        ),
        transitionsBuilder: (_, a1, __, child) => FadeTransition(
          opacity: a1,
          child: child,
        ),
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Scaffold(
      backgroundColor: AppTheme.bg0,
      body: Stack(
        children: [
          // ── Background gradient ──────────────────────────────────────────
          Container(
            decoration: const BoxDecoration(gradient: AppTheme.bgGradient),
          ),

          // ── Camera preview ───────────────────────────────────────────────
          if (_previewReady && _isCameraOn)
            Positioned.fill(
              child: RTCVideoView(
                _localRenderer,
                mirror: true,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              ),
            ),

          // Camera-off placeholder
          if (!_isCameraOn || !_previewReady)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: AppTheme.bg3,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.glassBorder),
                    ),
                    child: const Icon(
                      Icons.person,
                      size: 52,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('Camera is off', style: AppTheme.body),
                ],
              ),
            ),

          // ── Dark scrim at bottom ─────────────────────────────────────────
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: size.height * 0.55,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xE6000000)],
                ),
              ),
            ),
          ),

          // ── Top row: App name + settings ─────────────────────────────────
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  GlassContainer(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppTheme.blue,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'VTalk',
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  GlassContainer(
                    padding: EdgeInsets.zero,
                    borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                    child: IconButton(
                      icon: const Icon(
                        Icons.settings_outlined,
                        color: AppTheme.textPrimary,
                        size: 20,
                      ),
                      onPressed: () {},
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Bottom panel ─────────────────────────────────────────────────
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    const Text('Ready to\njoin?', style: AppTheme.headline),
                    const SizedBox(height: 4),
                    const Text(
                      'Enter or share a Room ID to connect.',
                      style: AppTheme.body,
                    ),
                    const SizedBox(height: 20),

                    // ── Mic / Camera toggles ─────────────────────────────
                    Row(
                      children: [
                        CircleButton(
                          icon: _isMicOn ? Icons.mic : Icons.mic_off,
                          onTap: _toggleMic,
                          active: _isMicOn,
                          label: _isMicOn ? 'Mic' : 'Muted',
                        ),
                        const SizedBox(width: 12),
                        CircleButton(
                          icon: _isCameraOn
                              ? Icons.videocam
                              : Icons.videocam_off,
                          onTap: _toggleCamera,
                          active: _isCameraOn,
                          label: _isCameraOn ? 'Video' : 'Off',
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // ── Room ID input ────────────────────────────────────
                    Form(
                      key: _formKey,
                      child: TextFormField(
                        controller: _controller,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 15,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Enter Room ID…',
                          hintStyle:
                              const TextStyle(color: AppTheme.textHint),
                          filled: true,
                          fillColor: AppTheme.bg3,
                          prefixIcon: const Icon(
                            Icons.tag,
                            color: AppTheme.textSecondary,
                            size: 20,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusSmall),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusSmall),
                            borderSide: const BorderSide(
                              color: AppTheme.blue,
                              width: 1.5,
                            ),
                          ),
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty)
                                ? 'Room ID is required'
                                : null,
                        textInputAction: TextInputAction.go,
                        onFieldSubmitted: (_) => _joinRoom(),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ── Join button ──────────────────────────────────────
                    SizedBox(
                      width: double.infinity,
                      child: ScaleTransition(
                        scale: _pulseAnim,
                        child: ElevatedButton.icon(
                          onPressed: _joinRoom,
                          icon: const Icon(Icons.videocam_rounded, size: 20),
                          label: const Text(
                            'Join Call',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.blue,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusPill),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),

                    // new room shortcut
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: () {
                          _controller.text =
                              DateTime.now().millisecondsSinceEpoch
                                  .toString()
                                  .substring(7);
                          _joinRoom();
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.textSecondary,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text('+ New Instant Room'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _previewStream?.getTracks().forEach((t) => t.stop());
    _previewStream?.dispose();
    _localRenderer.dispose();
    _controller.dispose();
    super.dispose();
  }
}