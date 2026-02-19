
// lib/screens/call_screen.dart
//
// WHY THIS SCREEN EXISTS:
// Owns the lifecycle of the call: connects to signaling, initialises
// WebRTC when both peers are present, displays local + remote video,
// and tears everything down cleanly on hang-up.

import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../models/webrtc_config.dart';
import '../services/signaling_service.dart';
import '../services/webrtc_service.dart';

class CallScreen extends StatefulWidget {
  const CallScreen({super.key, required this.roomId});
  final String roomId;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  // ── Renderers ─────────────────────────────────────────────────────────────
  // RTCVideoRenderer must be initialised before use and disposed when done.
  final _localRenderer = RTCVideoRenderer();
  final _remoteRenderer = RTCVideoRenderer();

  // ── Services ─────────────────────────────────────────────────────────────
  late final SignalingService _signalingService;
  late final WebRTCService _webRTCService;

  // ── State ─────────────────────────────────────────────────────────────────
  _CallState _state = _CallState.connecting;
  bool _isCameraOn = true;
  bool _isMicOn = true;
  String? _errorMessage;
  String? _localPeerId;
  String? _remotePeerId;

  // ─────────────────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _init();
  }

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

      // Wire room-level signaling callbacks BEFORE connecting.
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
      // A peer is already in the room — we are the second joiner, so WE
      // initiate the call.
      setState(() => _state = _CallState.connecting);
      _startCall(isInitiator: true);
    }
    // else: wait for `peer_joined` which triggers _onPeerJoined
  }

  void _onPeerJoined(String peerId) {
    _remotePeerId = peerId;
    setState(() => _state = _CallState.connecting);
    // First joiner becomes the callee — waits to receive an offer.
    _startCall(isInitiator: false);
  }

  void _onRoomFull() {
    _handleError('Room is full. Please use a different room ID.');
  }

  void _onPeerLeft() {
    setState(() => _state = _CallState.ended);
    _showSnackBar('The other peer has left the call.');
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
    });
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
        case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
          _state = _CallState.reconnecting;
        case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
          _state = _CallState.ended;
      }
    });
  }

  void _handleError(String message) {
    if (!mounted) return;
    setState(() => _errorMessage = message);
    _showSnackBar(message);
  }

  // ── Controls ──────────────────────────────────────────────────────────────

  Future<void> _toggleCamera() async {
    await _webRTCService.toggleCamera();
    setState(() => _isCameraOn = !_isCameraOn);
  }

  Future<void> _toggleMic() async {
    await _webRTCService.toggleMicrophone();
    setState(() => _isMicOn = !_isMicOn);
  }

  Future<void> _switchCamera() => _webRTCService.switchCamera();

  Future<void> _hangUp() async {
    _signalingService.leaveRoom();
    await _webRTCService.dispose();
    if (mounted) Navigator.of(context).pop();
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            _buildRemoteVideo(),
            _buildLocalVideo(),
            _buildStatusOverlay(),
            _buildControls(),
          ],
        ),
      ),
    );
  }

  Widget _buildRemoteVideo() {
    return Positioned.fill(
      child: RTCVideoView(
        _remoteRenderer,
        objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
        mirror: false,
        placeholderBuilder: (context) => const Center(
          child: Icon(Icons.person, size: 80, color: Colors.white38),
        ),
      ),
    );
  }

  Widget _buildLocalVideo() {
    return Positioned(
      right: 16,
      top: 16,
      width: 100,
      height: 140,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          color: Colors.grey.shade900,
          child: _isCameraOn
              ? RTCVideoView(
                  _localRenderer,
                  mirror: true,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                )
              : const Center(
                  child: Icon(Icons.videocam_off, color: Colors.white54),
                ),
        ),
      ),
    );
  }

  Widget _buildStatusOverlay() {
    String? label;
    if (_state == _CallState.waiting) label = 'Waiting for peer…';
    if (_state == _CallState.connecting) label = 'Connecting…';
    if (_state == _CallState.reconnecting) label = 'Reconnecting…';
    if (_state == _CallState.ended) label = 'Call ended';

    if (label == null) return const SizedBox.shrink();

    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_state != _CallState.ended)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
            if (_state != _CallState.ended) const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControls() {
    return Positioned(
      bottom: 32,
      left: 0,
      right: 0,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _ControlButton(
            icon: _isMicOn ? Icons.mic : Icons.mic_off,
            label: _isMicOn ? 'Mute' : 'Unmute',
            onTap: _toggleMic,
            color: _isMicOn ? Colors.white : Colors.red,
          ),
          _ControlButton(
            icon: Icons.call_end,
            label: 'End',
            onTap: _hangUp,
            color: Colors.red,
            size: 64,
          ),
          _ControlButton(
            icon: _isCameraOn ? Icons.videocam : Icons.videocam_off,
            label: _isCameraOn ? 'Hide' : 'Show',
            onTap: _toggleCamera,
            color: _isCameraOn ? Colors.white : Colors.red,
          ),
          _ControlButton(
            icon: Icons.flip_camera_ios,
            label: 'Flip',
            onTap: _switchCamera,
            color: Colors.white,
          ),
        ],
      ),
    );
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade800,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  // ── Dispose ───────────────────────────────────────────────────────────────

  @override
  void dispose() {
    _signalingService.dispose();
    _webRTCService.dispose();
    _localRenderer.dispose();
    _remoteRenderer.dispose();
    super.dispose();
  }
}

// ─── Enums ────────────────────────────────────────────────────────────────────

enum _CallState { connecting, waiting, inCall, reconnecting, ended }

// ─── Control Button ──────────────────────────────────────────────────────────

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.color,
    this.size = 48,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: color == Colors.red ? Colors.red : Colors.white24,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: size * 0.5),
          ),
          const SizedBox(height: 6),
          Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ],
      ),
    );
  }
}