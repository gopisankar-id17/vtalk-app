// lib/screens/call_screen.dart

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
  final _localRenderer  = RTCVideoRenderer();
  final _remoteRenderer = RTCVideoRenderer();

  // FIXED: nullable instead of late — avoids LateInitializationError
  // if any widget callback fires before _init() completes
  SignalingService? _signalingService;
  WebRTCService?    _webRTCService;

  _CallState _state        = _CallState.connecting;
  bool _isCameraOn         = true;
  bool _isMicOn            = true;
  bool _hasRemoteVideo     = false;
  String? _localPeerId;
  String? _remotePeerId;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _localRenderer.initialize();
    await _remoteRenderer.initialize();

    _signalingService = SignalingService(
      serverUrl: WebRTCConfig.signalingServerUrl,
    );

    _webRTCService = WebRTCService(
      signalingService: _signalingService!,
      onRemoteStream: _onRemoteStream,
      onConnectionStateChange: _onConnectionState,
      onError: _onError,
    );

    _signalingService!.onRoomJoined     = _onRoomJoined;
    _signalingService!.onPeerJoined     = _onPeerJoined;
    _signalingService!.onRoomFull       = () => _onError('Room is full.');
    _signalingService!.onPeerLeft       = _onPeerLeft;
    _signalingService!.onSignalingError = _onError;

    try {
      await _signalingService!.connect();
      _signalingService!.joinRoom(widget.roomId);
    } catch (e) {
      _onError('Cannot connect to signaling server: $e');
    }
  }

  // ── Signaling events ──────────────────────────────────────────────────────

  void _onRoomJoined(RoomJoinedEvent event) {
    _localPeerId = event.youAre;
    if (!mounted) return;
    setState(() => _state = _CallState.waiting);

    if (event.peerCount > 0) {
      setState(() => _state = _CallState.connecting);
      _startCall(isInitiator: true);
    }
  }

  void _onPeerJoined(String peerId) {
    _remotePeerId = peerId;
    if (!mounted) return;
    setState(() => _state = _CallState.connecting);
    _startCall(isInitiator: false);
  }

  void _onPeerLeft() {
    if (!mounted) return;
    setState(() => _state = _CallState.ended);
    _showSnack('Peer has left the call.');
    Future.delayed(const Duration(seconds: 2), _hangUp);
  }

  Future<void> _startCall({required bool isInitiator}) async {
    try {
      final stream = await _webRTCService!.initialize(
        isInitiator: isInitiator,
        localPeerId: _localPeerId!,
        remotePeerId: _remotePeerId,
      );
      if (!mounted) return;
      setState(() => _localRenderer.srcObject = stream);
    } catch (e) {
      _onError('Failed to start call: $e');
    }
  }

  // ── WebRTC callbacks ──────────────────────────────────────────────────────

  void _onRemoteStream(MediaStream stream) {
    debugPrint('[UI] Remote stream — '
        'video: ${stream.getVideoTracks().length} '
        'audio: ${stream.getAudioTracks().length}');
    if (!mounted) return;
    setState(() {
      _remoteRenderer.srcObject = null;
      _remoteRenderer.srcObject = stream;
      _hasRemoteVideo = stream.getVideoTracks().isNotEmpty;
      _state = _CallState.inCall;
    });
  }

  void _onConnectionState(RTCPeerConnectionState state) {
    if (!mounted) return;
    setState(() {
      switch (state) {
        case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
          _state = _CallState.inCall;
        case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
          _state = _CallState.reconnecting;
        case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
          _state = _CallState.ended;
        default:
          break;
      }
    });
  }

  void _onError(String msg) {
    if (!mounted) return;
    _showSnack(msg);
  }

  // ── Controls ──────────────────────────────────────────────────────────────

  Future<void> _toggleCamera() async {
    await _webRTCService?.toggleCamera();
    setState(() => _isCameraOn = !_isCameraOn);
  }

  Future<void> _toggleMic() async {
    await _webRTCService?.toggleMicrophone();
    setState(() => _isMicOn = !_isMicOn);
  }

  Future<void> _hangUp() async {
    _signalingService?.leaveRoom();
    await _webRTCService?.dispose();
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
            Positioned.fill(child: _buildRemoteVideo()),
            Positioned(
              top: 16, right: 16, width: 110, height: 150,
              child: _buildLocalVideo(),
            ),
            if (_state != _CallState.inCall) _buildStatus(),
            Positioned(
              bottom: 32, left: 0, right: 0,
              child: _buildControls(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRemoteVideo() {
    return Container(
      color: Colors.black,
      child: _hasRemoteVideo
          ? RTCVideoView(
              _remoteRenderer,
              objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
            )
          : const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.person, size: 80, color: Colors.white24),
                  SizedBox(height: 12),
                  Text('Waiting for video…',
                      style: TextStyle(color: Colors.white38)),
                ],
              ),
            ),
    );
  }

  Widget _buildLocalVideo() {
    return ClipRRect(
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
                child: Icon(Icons.videocam_off,
                    color: Colors.white54, size: 32)),
      ),
    );
  }

  Widget _buildStatus() {
    final labels = {
      _CallState.waiting:      'Waiting for peer…',
      _CallState.connecting:   'Connecting…',
      _CallState.reconnecting: 'Reconnecting…',
      _CallState.ended:        'Call ended',
    };
    final label = labels[_state] ?? '';
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        decoration: BoxDecoration(
            color: Colors.black54,
            borderRadius: BorderRadius.circular(24)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_state != _CallState.ended)
              const SizedBox(
                width: 18, height: 18,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white),
              ),
            if (_state != _CallState.ended) const SizedBox(width: 10),
            Text(label,
                style: const TextStyle(
                    color: Colors.white, fontSize: 16)),
          ],
        ),
      ),
    );
  }

  Widget _buildControls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _Btn(
          icon: _isMicOn ? Icons.mic : Icons.mic_off,
          label: _isMicOn ? 'Mute' : 'Unmute',
          onTap: _toggleMic,
          active: _isMicOn,
        ),
        _Btn(
          icon: Icons.call_end,
          label: 'End',
          onTap: _hangUp,
          isRed: true,
          size: 64,
        ),
        _Btn(
          icon: _isCameraOn ? Icons.videocam : Icons.videocam_off,
          label: _isCameraOn ? 'Video' : 'No video',
          onTap: _toggleCamera,
          active: _isCameraOn,
        ),
        _Btn(
          icon: Icons.flip_camera_ios,
          label: 'Flip',
          // Safe call — if not yet initialised, does nothing
          onTap: () => _webRTCService?.switchCamera(),
          active: true,
        ),
      ],
    );
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: Colors.red.shade800,
      duration: const Duration(seconds: 4),
    ));
  }

  @override
  void dispose() {
    _signalingService?.dispose();
    _webRTCService?.dispose();
    _localRenderer.dispose();
    _remoteRenderer.dispose();
    super.dispose();
  }
}

// ─── Enums & Widgets ──────────────────────────────────────────────────────────

enum _CallState { connecting, waiting, inCall, reconnecting, ended }

class _Btn extends StatelessWidget {
  const _Btn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = true,
    this.isRed  = false,
    this.size   = 52,
  });

  final IconData   icon;
  final String     label;
  final VoidCallback onTap;
  final bool       active;
  final bool       isRed;
  final double     size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size, height: size,
            decoration: BoxDecoration(
              color: isRed
                  ? Colors.red
                  : active ? Colors.white24 : Colors.red.withOpacity(0.8),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: size * 0.45),
          ),
          const SizedBox(height: 6),
          Text(label,
              style: const TextStyle(
                  color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }
}