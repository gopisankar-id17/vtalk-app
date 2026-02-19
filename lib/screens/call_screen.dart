// lib/screens/call_screen.dart
//
// PREMIUM CALL SCREEN: Full-screen remote video, draggable PiP local view,
// auto-hiding floating controls, status overlays, and all sub-sheet navigation.

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../models/webrtc_config.dart';
import '../services/signaling_service.dart';
import '../services/webrtc_service.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_container.dart';
import '../widgets/circle_button.dart';
import 'more_options_sheet.dart';
import 'participants_screen.dart';
import 'chat_overlay.dart';
import 'settings_screen.dart';

enum _CallState { connecting, waiting, inCall, reconnecting, ended }

// Network quality enum
enum _NetQuality { good, fair, poor, unknown }

class CallScreen extends StatefulWidget {
  const CallScreen({
    super.key,
    required this.roomId,
    this.initialMicOn = true,
    this.initialCameraOn = true,
  });
  final String roomId;
  final bool initialMicOn;
  final bool initialCameraOn;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen>
    with TickerProviderStateMixin {
  // ── Renderers ────────────────────────────────────────────────────────────
  final _localRenderer = RTCVideoRenderer();
  final _remoteRenderer = RTCVideoRenderer();

  // ── Services ─────────────────────────────────────────────────────────────
  late final SignalingService _signalingService;
  late final WebRTCService _webRTCService;

  // ── Call State ───────────────────────────────────────────────────────────
  _CallState _state = _CallState.connecting;
  bool _isCameraOn = true;
  bool _isMicOn = true;
  String? _localPeerId;
  String? _remotePeerId;


  // ── UI State ─────────────────────────────────────────────────────────────
  bool _controlsVisible = true;
  Timer? _hideTimer;

  // ── Draggable PiP ────────────────────────────────────────────────────────
  Offset _pipOffset = const Offset(0, 0); // will be set in initState
  bool _pipPositionInit = false;

  // ── Network Quality ───────────────────────────────────────────────────────
  _NetQuality _netQuality = _NetQuality.unknown;
  late Timer _netSimTimer;

  // ── Call Duration ────────────────────────────────────────────────────────
  int _callSeconds = 0;
  Timer? _durationTimer;

  // ── Animations ───────────────────────────────────────────────────────────
  late final AnimationController _controlsFadeCtrl;
  late final Animation<double> _controlsFade;
  late final AnimationController _speakingGlowCtrl;
  late final Animation<double> _speakingGlow;

  @override
  void initState() {
    super.initState();
    _isMicOn = widget.initialMicOn;
    _isCameraOn = widget.initialCameraOn;

    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);

    _controlsFadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
      value: 1.0,
    );
    _controlsFade =
        CurvedAnimation(parent: _controlsFadeCtrl, curve: Curves.easeOut);

    _speakingGlowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _speakingGlow = Tween(begin: 0.2, end: 0.9)
        .animate(CurvedAnimation(parent: _speakingGlowCtrl, curve: Curves.easeInOut));

    // Simulate network quality changes (in real app, pull from RTCPeerConnection stats)
    _netSimTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (!mounted) return;
      final qualities = [_NetQuality.good, _NetQuality.fair, _NetQuality.good, _NetQuality.good];
      setState(() => _netQuality = (qualities..shuffle()).first);
    });

    _init();
    _startHideTimer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_pipPositionInit) {
      final size = MediaQuery.of(context).size;
      _pipOffset = Offset(size.width - 110, 60);
      _pipPositionInit = true;
    }
  }

  // ── Initialisation ───────────────────────────────────────────────────────

  Future<void> _init() async {
    try {
      await _localRenderer.initialize();
      await _remoteRenderer.initialize();

      _signalingService = SignalingService(
        serverUrl: WebRTCConfig.signalingServerUrl,
      );
      _webRTCService = WebRTCService(
        signalingService: _signalingService,
        onRemoteStream: _handleRemoteStream,
        onConnectionStateChange: _handleConnectionState,
        onError: _handleError,
      );

      _signalingService.onRoomJoined = _onRoomJoined;
      _signalingService.onPeerJoined = _onPeerJoined;
      _signalingService.onRoomFull = _onRoomFull;
      _signalingService.onPeerLeft = _onPeerLeft;
      _signalingService.onSignalingError = _handleError;

      await _signalingService.connect();
      _signalingService.joinRoom(widget.roomId);
    } catch (e) {
      _handleError('Initialisation failed: $e');
    }
  }

  // ── Room Events ───────────────────────────────────────────────────────────

  void _onRoomJoined(RoomJoinedEvent event) {
    _localPeerId = event.youAre;
    setState(() => _state = _CallState.waiting);
    if (event.peerCount > 0) {
      setState(() => _state = _CallState.connecting);
      _startCall(isInitiator: true);
    }
  }

  void _onPeerJoined(String peerId) {
    _remotePeerId = peerId;
    setState(() => _state = _CallState.connecting);
    _startCall(isInitiator: false);
  }

  void _onRoomFull() =>
      _handleError('Room is full. Please use a different room ID.');

  void _onPeerLeft() {
    setState(() => _state = _CallState.ended);
    _showToast('The other participant has left.');
    Future.delayed(const Duration(seconds: 2), _hangUp);
  }

  Future<void> _startCall({required bool isInitiator}) async {
    try {
      final localStream = await _webRTCService.initialize(
        isInitiator: isInitiator,
        localPeerId: _localPeerId!,
        remotePeerId: _remotePeerId,
      );
      _localRenderer.srcObject = localStream;
      // Apply initial mute/camera state
      if (!_isMicOn) await _webRTCService.toggleMicrophone();
      if (!_isCameraOn) await _webRTCService.toggleCamera();
      if (mounted) setState(() {});
    } catch (e) {
      _handleError('Failed to start call: $e');
    }
  }

  // ── WebRTC Callbacks ──────────────────────────────────────────────────────

  void _handleRemoteStream(MediaStream stream) {
    if (!mounted) return;
    setState(() {
      _remoteRenderer.srcObject = stream;
      _state = _CallState.inCall;
      _netQuality = _NetQuality.good;
    });
    _startDurationTimer();
  }

  void _handleConnectionState(RTCPeerConnectionState state) {
    if (!mounted) return;
    setState(() {
      switch (state) {
        case RTCPeerConnectionState.RTCPeerConnectionStateConnecting:
        case RTCPeerConnectionState.RTCPeerConnectionStateNew:
          _state = _CallState.connecting;
        case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
          _state = _CallState.inCall;
          _netQuality = _NetQuality.good;
        case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
          _state = _CallState.reconnecting;
          _netQuality = _NetQuality.poor;
        case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
          _state = _CallState.ended;
      }
    });
  }

  void _handleError(String message) {
    if (!mounted) return;
    _showToast(message);
  }


  // ── Controls ──────────────────────────────────────────────────────────────

  Future<void> _toggleMic() async {
    await _webRTCService.toggleMicrophone();
    setState(() => _isMicOn = !_isMicOn);
    _showTransientBadge(_isMicOn ? 'Microphone on' : 'Microphone muted');
  }

  Future<void> _toggleCamera() async {
    await _webRTCService.toggleCamera();
    setState(() => _isCameraOn = !_isCameraOn);
    _showTransientBadge(_isCameraOn ? 'Camera on' : 'Camera off');
  }

  Future<void> _switchCamera() => _webRTCService.switchCamera();

  Future<void> _hangUp() async {
    _durationTimer?.cancel();
    _signalingService.leaveRoom();
    await _webRTCService.dispose();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  // ── Timer helpers ─────────────────────────────────────────────────────────

  void _startHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _state == _CallState.inCall) {
        _controlsFadeCtrl.reverse();
        setState(() => _controlsVisible = false);
      }
    });
  }

  void _onScreenTap() {
    if (_state != _CallState.inCall) return;
    if (_controlsVisible) {
      _controlsFadeCtrl.reverse();
      setState(() => _controlsVisible = false);
    } else {
      _controlsFadeCtrl.forward();
      setState(() => _controlsVisible = true);
      _startHideTimer();
    }
  }

  void _startDurationTimer() {
    _durationTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _callSeconds++);
    });
  }

  String get _formattedDuration {
    final m = (_callSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_callSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  // ── Toast / Snackbar ──────────────────────────────────────────────────────

  void _showToast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message, style: const TextStyle(color: Colors.white)),
      backgroundColor: AppTheme.bg3,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall)),
      duration: const Duration(seconds: 3),
    ));
  }

  OverlayEntry? _badgeOverlay;

  void _showTransientBadge(String text) {
    _badgeOverlay?.remove();
    _badgeOverlay = OverlayEntry(
      builder: (_) => Positioned(
        top: MediaQuery.of(context).size.height * 0.12,
        left: 0,
        right: 0,
        child: Center(
          child: GlassContainer(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            child: Text(text,
                style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13)),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(_badgeOverlay!);
    Future.delayed(const Duration(seconds: 2), () {
      _badgeOverlay?.remove();
      _badgeOverlay = null;
    });
  }

  // ── Bottom Sheets ─────────────────────────────────────────────────────────

  void _showMoreOptions() {
    _hideTimer?.cancel();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => MoreOptionsSheet(
        onParticipants: _showParticipants,
        onChat: _showChat,
        onSettings: _showSettings,
      ),
    ).then((_) => _startHideTimer());
  }

  void _showParticipants() {
    final participants = [
      Participant(
          id: _localPeerId ?? 'me',
          name: 'You',
          isHost: true,
          isMuted: !_isMicOn,
          isCameraOff: !_isCameraOn),
      if (_remotePeerId != null)
        Participant(
            id: _remotePeerId!,
            name: 'Participant',
            isSpeaking: true),
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => ParticipantsSheet(
        participants: participants,
        localId: _localPeerId ?? 'me',
      ),
    );
  }

  void _showChat() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => ChatOverlay(
        localId: _localPeerId ?? 'me',
        localName: 'You',
      ),
    );
  }

  void _showSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Scaffold(
      backgroundColor: AppTheme.bg0,
      body: GestureDetector(
        onTap: _onScreenTap,
        child: Stack(
          children: [
            // ── Remote Video ───────────────────────────────────────────────
            _buildRemoteVideo(),
            // ── status overlay ─────────────────────────────────────────────
            _buildStatusOverlay(),
            // ── Draggable local PiP ────────────────────────────────────────
            _buildDraggablePiP(size),
            // ── Top bar ────────────────────────────────────────────────────
            FadeTransition(opacity: _controlsFade, child: _buildTopBar(size)),
            // ── Bottom controls ────────────────────────────────────────────
            FadeTransition(opacity: _controlsFade, child: _buildControlBar()),
          ],
        ),
      ),
    );
  }

  // ── Remote video ──────────────────────────────────────────────────────────

  Widget _buildRemoteVideo() {
    final isConnecting = _state != _CallState.inCall;
    return Positioned.fill(
      child: AnimatedBuilder(
        animation: _speakingGlow,
        builder: (_, child) {
          return Container(
            decoration: _state == _CallState.inCall
                ? BoxDecoration(
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.green.withOpacity(_speakingGlow.value * 0.07),
                        blurRadius: 30,
                        spreadRadius: 10,
                      ),
                    ],
                  )
                : null,
            child: child,
          );
        },
        child: Stack(
          children: [
            Positioned.fill(
              child: RTCVideoView(
                _remoteRenderer,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                mirror: false,
                placeholderBuilder: (_) => Container(
                  color: AppTheme.bg0,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            color: AppTheme.bg2,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppTheme.glassBorder),
                          ),
                          child: const Icon(
                            Icons.person,
                            size: 52,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text('Participant', style: AppTheme.title),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Poor network adaptive overlay
            if (_netQuality == _NetQuality.poor && _state == _CallState.inCall)
              Positioned.fill(
                child: Container(
                  color: Colors.black38,
                  child: const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.signal_wifi_bad, color: AppTheme.amber, size: 40),
                        SizedBox(height: 8),
                        Text('Unstable connection',
                            style: TextStyle(color: AppTheme.amber, fontSize: 14)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ── Status overlay ────────────────────────────────────────────────────────

  Widget _buildStatusOverlay() {
    String? label;
    IconData? icon;

    if (_state == _CallState.waiting) {
      label = 'Waiting for participant…';
      icon = Icons.hourglass_top;
    } else if (_state == _CallState.connecting) {
      label = 'Connecting…';
    } else if (_state == _CallState.reconnecting) {
      label = 'Reconnecting…';
      icon = Icons.wifi_off_rounded;
    } else if (_state == _CallState.ended) {
      label = 'Call ended';
      icon = Icons.call_end;
    }

    if (label == null) return const SizedBox.shrink();

    return Center(
      child: GlassContainer(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_state == _CallState.connecting || _state == _CallState.reconnecting)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: AppTheme.blue),
              )
            else if (icon != null)
              Icon(icon, size: 18, color: AppTheme.textPrimary),
            const SizedBox(width: 10),
            Text(label,
                style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14)),
          ],
        ),
      ),
    );
  }

  // ── Draggable PiP ─────────────────────────────────────────────────────────

  Widget _buildDraggablePiP(Size size) {
    const w = 100.0;
    const h = 140.0;

    return Positioned(
      left: _pipOffset.dx,
      top: _pipOffset.dy,
      child: GestureDetector(
        onPanUpdate: (details) {
          setState(() {
            _pipOffset = Offset(
              (_pipOffset.dx + details.delta.dx).clamp(0, size.width - w),
              (_pipOffset.dy + details.delta.dy).clamp(0, size.height - h),
            );
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          width: w,
          height: h,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            boxShadow: AppTheme.softShadow,
            border: Border.all(color: AppTheme.glassBorder, width: 1),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            child: _isCameraOn
                ? RTCVideoView(
                    _localRenderer,
                    mirror: true,
                    objectFit:
                        RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  )
                : Container(
                    color: AppTheme.bg2,
                    child: const Center(
                      child: Icon(
                        Icons.videocam_off,
                        color: AppTheme.textSecondary,
                        size: 28,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  // ── Top Bar ───────────────────────────────────────────────────────────────

  Widget _buildTopBar(Size size) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(
          children: [
            // Room info pill
            GlassContainer(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              borderRadius: BorderRadius.circular(AppTheme.radiusPill),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.tag, size: 14, color: AppTheme.textSecondary),
                  const SizedBox(width: 4),
                  Text(
                    widget.roomId,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (_state == _CallState.inCall) ...[
                    const SizedBox(width: 10),
                    Container(
                      width: 1,
                      height: 12,
                      color: AppTheme.glassBorder,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _formattedDuration,
                      style: const TextStyle(
                        color: AppTheme.green,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Spacer(),
            // Network quality indicator
            GlassContainer(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              borderRadius: BorderRadius.circular(AppTheme.radiusPill),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _netQualityIcon,
                  const SizedBox(width: 4),
                  Text(
                    _netQualityLabel,
                    style: TextStyle(
                      color: _netQualityColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Switch camera button
            GlassContainer(
              padding: EdgeInsets.zero,
              borderRadius: BorderRadius.circular(AppTheme.radiusPill),
              child: IconButton(
                icon: const Icon(
                  Icons.flip_camera_ios_outlined,
                  color: AppTheme.textPrimary,
                  size: 20,
                ),
                onPressed: _switchCamera,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Control Bar ───────────────────────────────────────────────────────────

  Widget _buildControlBar() {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        decoration: const BoxDecoration(gradient: AppTheme.controlBarGradient),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 20, 0, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Chat / Participants quick access
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _QuickChip(
                      icon: Icons.chat_bubble_outline,
                      label: 'Chat',
                      onTap: _showChat,
                    ),
                    const SizedBox(width: 12),
                    _QuickChip(
                      icon: Icons.people_outline,
                      label: 'Participants',
                      onTap: _showParticipants,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Main buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    CircleButton(
                      icon: _isMicOn ? Icons.mic : Icons.mic_off,
                      onTap: _toggleMic,
                      active: _isMicOn,
                      label: _isMicOn ? 'Mute' : 'Unmuted',
                    ),
                    CircleButton(
                      icon: _isCameraOn ? Icons.videocam : Icons.videocam_off,
                      onTap: _toggleCamera,
                      active: _isCameraOn,
                      label: _isCameraOn ? 'Stop' : 'Start',
                    ),
                    // End call — larger, red pill
                    GestureDetector(
                      onTap: _hangUp,
                      child: Container(
                        width: 68,
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppTheme.red,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusPill),
                          boxShadow: AppTheme.glowRed,
                        ),
                        child: const Icon(
                          Icons.call_end_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                    CircleButton(
                      icon: Icons.screen_share_outlined,
                      onTap: () =>
                          _showToast('Screen share not available yet'),
                      active: true,
                      label: 'Share',
                    ),
                    CircleButton(
                      icon: Icons.more_horiz,
                      onTap: _showMoreOptions,
                      active: true,
                      label: 'More',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Net quality helpers ───────────────────────────────────────────────────

  Widget get _netQualityIcon {
    switch (_netQuality) {
      case _NetQuality.good:
        return const Icon(Icons.signal_wifi_4_bar, size: 14, color: AppTheme.green);
      case _NetQuality.fair:
        return const Icon(Icons.network_wifi_3_bar, size: 14, color: AppTheme.amber);
      case _NetQuality.poor:
        return const Icon(Icons.signal_wifi_bad, size: 14, color: AppTheme.red);
      case _NetQuality.unknown:
        return const Icon(Icons.wifi, size: 14, color: AppTheme.textHint);
    }
  }

  String get _netQualityLabel {
    switch (_netQuality) {
      case _NetQuality.good: return 'Good';
      case _NetQuality.fair: return 'Fair';
      case _NetQuality.poor: return 'Poor';
      case _NetQuality.unknown: return '…';
    }
  }

  Color get _netQualityColor {
    switch (_netQuality) {
      case _NetQuality.good: return AppTheme.green;
      case _NetQuality.fair: return AppTheme.amber;
      case _NetQuality.poor: return AppTheme.red;
      case _NetQuality.unknown: return AppTheme.textHint;
    }
  }

  // ── Dispose ───────────────────────────────────────────────────────────────

  @override
  void dispose() {
    _controlsFadeCtrl.dispose();
    _speakingGlowCtrl.dispose();
    _hideTimer?.cancel();
    _durationTimer?.cancel();
    _netSimTimer.cancel();
    _badgeOverlay?.remove();
    _signalingService.dispose();
    _webRTCService.dispose();
    _localRenderer.dispose();
    _remoteRenderer.dispose();
    super.dispose();
  }
}

// ── Quick Chip ────────────────────────────────────────────────────────────────

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: GlassContainer(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: AppTheme.textPrimary),
            const SizedBox(width: 6),
            Text(label,
                style: const TextStyle(
                    color: AppTheme.textPrimary, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}