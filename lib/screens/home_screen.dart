// lib/screens/home_screen.dart
//
// Home Entry screen — Google Meet–inspired minimal dark UI.
// "Create Meeting" (filled) + "Join Meeting" (outlined) with
// scale micro-interaction on press and smooth page transitions.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import 'lobby_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entryCtrl;
  late final Animation<double>   _entryOpacity;
  late final Animation<Offset>   _entrySlide;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);

    _entryCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _entryOpacity = CurvedAnimation(
      parent: _entryCtrl,
      curve: const Interval(0.0, 0.8, curve: Curves.easeOut),
    );
    _entrySlide = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _entryCtrl,
      curve: const Interval(0.0, 0.8, curve: Curves.easeOut),
    ));

    _entryCtrl.forward();
  }

  @override
  void dispose() {
    _entryCtrl.dispose();
    super.dispose();
  }

  /// Creates a unique Room ID from the current timestamp
  String _generateRoomId() {
    final ts = DateTime.now().millisecondsSinceEpoch.toString();
    return 'vtalk-${ts.substring(ts.length - 7)}';
  }

  void _createMeeting() {
    final roomId = _generateRoomId();
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, a1, __) => LobbyScreen(prefillRoomId: roomId),
        transitionsBuilder: (_, a1, __, child) => SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: a1, curve: Curves.easeOut)),
          child: FadeTransition(opacity: a1, child: child),
        ),
        transitionDuration: const Duration(milliseconds: 350),
      ),
    );
  }

  void _joinMeeting() {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, a1, __) => const LobbyScreen(),
        transitionsBuilder: (_, a1, __, child) => SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: a1, curve: Curves.easeOut)),
          child: FadeTransition(opacity: a1, child: child),
        ),
        transitionDuration: const Duration(milliseconds: 350),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: SafeArea(
        child: FadeTransition(
          opacity: _entryOpacity,
          child: SlideTransition(
            position: _entrySlide,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: [
                  const Spacer(flex: 3),
                  // ── Logo ──────────────────────────────────────────────────
                  _Logo(),
                  const SizedBox(height: 28),
                  // ── Headline ──────────────────────────────────────────────
                  const Text(
                    'VTalk',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Secure, real-time P2P calling',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 15,
                      letterSpacing: 0.1,
                    ),
                  ),
                  const Spacer(flex: 3),
                  // ── Create Meeting ────────────────────────────────────────
                  _PressableButton(
                    onTap: _createMeeting,
                    child: Container(
                      width: double.infinity,
                      height: 58,
                      decoration: BoxDecoration(
                        color: AppTheme.blue,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.blue.withAlpha(90),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(Icons.videocam_rounded,
                              color: Colors.black, size: 22),
                          SizedBox(width: 10),
                          Text(
                            'Create Meeting',
                            style: TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // ── Join Meeting ──────────────────────────────────────────
                  _PressableButton(
                    onTap: _joinMeeting,
                    child: Container(
                      width: double.infinity,
                      height: 58,
                      decoration: BoxDecoration(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: AppTheme.blue.withAlpha(180),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.keyboard_rounded,
                              color: AppTheme.blue, size: 22),
                          const SizedBox(width: 10),
                          Text(
                            'Join Meeting',
                            style: TextStyle(
                              color: AppTheme.blue,
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(flex: 2),
                  // ── Footer ────────────────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'End-to-end encrypted · P2P WebRTC',
                      style: TextStyle(
                        color: AppTheme.textHint,
                        fontSize: 12,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Pressable button wrapper (scale micro-interaction) ────────────────────────

class _PressableButton extends StatefulWidget {
  const _PressableButton({required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_PressableButton> createState() => _PressableButtonState();
}

class _PressableButtonState extends State<_PressableButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
      reverseDuration: const Duration(milliseconds: 200),
      lowerBound: 0.0,
      upperBound: 1.0,
      value: 1.0,
    );
    _scale = Tween<double>(begin: 0.96, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _ctrl.reverse(),
      onTapUp: (_) {
        _ctrl.forward();
        widget.onTap();
      },
      onTapCancel: () => _ctrl.forward(),
      child: ScaleTransition(scale: _scale, child: widget.child),
    );
  }
}

// ── Logo widget ───────────────────────────────────────────────────────────────

class _Logo extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 86,
      height: 86,
      decoration: BoxDecoration(
        color: const Color(0xFF1A2535),
        shape: BoxShape.circle,
        border: Border.all(
          color: AppTheme.blue.withAlpha(60),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.blue.withAlpha(50),
            blurRadius: 28,
            spreadRadius: 6,
          ),
          BoxShadow(
            color: Colors.black.withAlpha(100),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: const Icon(
        Icons.videocam_rounded,
        color: AppTheme.blue,
        size: 38,
      ),
    );
  }
}
