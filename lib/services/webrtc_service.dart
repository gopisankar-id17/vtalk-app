// lib/services/webrtc_service.dart
//
// WHY THIS FILE EXISTS:
// All WebRTC peer-connection logic lives here — isolated from UI.
// This makes it testable, reusable across screens, and easy to replace
// the signaling transport without touching UI code.

import 'dart:async';
import 'dart:developer' as dev;

import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../models/webrtc_config.dart';
import 'signaling_service.dart';

// ─── Callback Typedefs ───────────────────────────────────────────────────────

typedef OnRemoteStream = void Function(MediaStream stream);
typedef OnConnectionStateChange = void Function(RTCPeerConnectionState state);
typedef OnError = void Function(String message);

// ─── WebRTCService ───────────────────────────────────────────────────────────

class WebRTCService {
  WebRTCService({
    required this.signalingService,
    required this.onRemoteStream,
    required this.onConnectionStateChange,
    required this.onError,
  });

  final SignalingService signalingService;
  final OnRemoteStream onRemoteStream;
  final OnConnectionStateChange onConnectionStateChange;
  final OnError onError;

  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;

  // WHY A QUEUE?
  // ICE candidates may arrive from the remote peer before we have called
  // setRemoteDescription().  If we try to addIceCandidate() without a remote
  // description the native layer throws.  Queue candidates and drain after
  // setRemoteDescription succeeds.
  final List<RTCIceCandidate> _pendingCandidates = [];
  bool _remoteDescriptionSet = false;

  // Track which peer initiated the call to avoid duplicate offer creation.
  bool _isInitiator = false;
  String? _localPeerId;
  String? _remotePeerId;

  // ── Public: initialise local media & peer connection ─────────────────────

  /// Call this once after joining a room.
  /// [isInitiator] = true if this peer should send the offer.
  Future<MediaStream> initialize({
    required bool isInitiator,
    required String localPeerId,
    String? remotePeerId,
  }) async {
    _isInitiator = isInitiator;
    _localPeerId = localPeerId;
    _remotePeerId = remotePeerId;

    _localStream = await _getUserMedia();

    await _createPeerConnection();
    _setupSignalingListeners();

    if (isInitiator) {
      // Small delay lets the callee finish setting up its PeerConnection
      // before the offer arrives — avoids a race where the callee hasn't
      // called addTrack() yet.
      await Future.delayed(const Duration(milliseconds: 500));
      await _createAndSendOffer();
    }

    return _localStream!;
  }

  // ── Local media ──────────────────────────────────────────────────────────

  Future<MediaStream> _getUserMedia() async {
    try {
      final stream = await navigator.mediaDevices.getUserMedia({
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
        'video': {
          'facingMode': 'user',
          'width': {'ideal': 1280},
          'height': {'ideal': 720},
          'frameRate': {'ideal': 30},
        },
      });
      dev.log('[WebRTC] Got local media stream: ${stream.id}');
      return stream;
    } catch (e) {
      final msg = _parseMediaError(e);
      onError(msg);
      rethrow;
    }
  }

  String _parseMediaError(Object e) {
    final str = e.toString().toLowerCase();
    if (str.contains('notallowed') || str.contains('permission')) {
      return 'Camera/microphone permission denied. Please allow access in Settings.';
    }
    if (str.contains('notfound') || str.contains('devicenotfound')) {
      return 'No camera or microphone found on this device.';
    }
    if (str.contains('notreadable') || str.contains('trackstart')) {
      return 'Camera or microphone is in use by another app.';
    }
    return 'Failed to access media: $e';
  }

  // ── PeerConnection ────────────────────────────────────────────────────────

  Future<void> _createPeerConnection() async {
    _peerConnection = await createPeerConnection(WebRTCConfig.iceServers);

    // WHY addTrack instead of addStream?
    // addTrack() is the modern unified-plan API.  addStream() uses the older
    // plan-b semantics which may not be supported everywhere.
    for (final track in _localStream!.getTracks()) {
      await _peerConnection!.addTrack(track, _localStream!);
    }

    // Remote track handler — fires when the remote peer's tracks arrive.
    _peerConnection!.onTrack = (RTCTrackEvent event) {
      dev.log('[WebRTC] onTrack: ${event.track.kind}');
      if (event.streams.isNotEmpty) {
        onRemoteStream(event.streams.first);
      }
    };

    // ICE candidate handler — fires for each local network path discovered.
    // WHY: We must relay these to the remote peer so it can reach us through
    // NAT.  Missing even one candidate can prevent connection on certain
    // networks.
    _peerConnection!.onIceCandidate = (RTCIceCandidate candidate) {
      if (candidate.candidate != null && candidate.candidate!.isNotEmpty) {
        dev.log('[WebRTC] New ICE candidate: ${candidate.candidate}');
        signalingService.sendIceCandidate(
          candidate: candidate,
          targetId: _remotePeerId,
        );
      }
    };

    // Connection-state changes drive UI feedback (connecting, connected, etc.)
    _peerConnection!.onConnectionState = (RTCPeerConnectionState state) {
      dev.log('[WebRTC] Connection state → $state');
      onConnectionStateChange(state);
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        onError('ICE connection failed. Check your network or TURN server.');
      }
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
        // Temporary disconnection — do NOT close immediately; it may recover.
        dev.log('[WebRTC] Disconnected — waiting for reconnect…');
      }
    };

    // ICE gathering state — useful for debugging; 'complete' means all
    // candidates have been gathered.
    _peerConnection!.onIceGatheringState = (RTCIceGatheringState state) {
      dev.log('[WebRTC] ICE gathering → $state');
    };

    _peerConnection!.onSignalingState = (RTCSignalingState state) {
      dev.log('[WebRTC] Signaling state → $state');
    };

    dev.log('[WebRTC] PeerConnection created');
  }

  // ── Offer / Answer ────────────────────────────────────────────────────────

  Future<void> _createAndSendOffer() async {
    try {
      // WHY offerToReceiveAudio/Video?
      // Explicitly tells the remote side we want to receive tracks.
      // Without these flags some implementations won't include the correct
      // a=recvonly / a=sendrecv lines in the SDP.
      final offer = await _peerConnection!.createOffer({
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': true,
      });

      // CRITICAL: setLocalDescription MUST be called before sending the SDP.
      // It triggers ICE gathering and attaches the SDP to the connection.
      await _peerConnection!.setLocalDescription(offer);
      dev.log('[WebRTC] Offer created & local description set');

      signalingService.sendOffer(sdp: offer, targetId: _remotePeerId);
    } catch (e) {
      onError('Failed to create offer: $e');
    }
  }

  Future<void> _handleOffer(RTCSessionDescription offer) async {
    try {
      if (_peerConnection == null) await _createPeerConnection();

      // CRITICAL: setRemoteDescription before createAnswer.
      await _peerConnection!.setRemoteDescription(offer);
      _remoteDescriptionSet = true;
      dev.log('[WebRTC] Remote description (offer) set');

      await _drainPendingCandidates();

      final answer = await _peerConnection!.createAnswer();
      await _peerConnection!.setLocalDescription(answer);
      dev.log('[WebRTC] Answer created & local description set');

      signalingService.sendAnswer(sdp: answer, targetId: _remotePeerId);
    } catch (e) {
      onError('Failed to handle offer: $e');
    }
  }

  Future<void> _handleAnswer(RTCSessionDescription answer) async {
    try {
      await _peerConnection!.setRemoteDescription(answer);
      _remoteDescriptionSet = true;
      dev.log('[WebRTC] Remote description (answer) set');
      await _drainPendingCandidates();
    } catch (e) {
      onError('Failed to handle answer: $e');
    }
  }

  // ── ICE Candidate Queueing ────────────────────────────────────────────────

  Future<void> _handleRemoteIceCandidate(RTCIceCandidate candidate) async {
    if (!_remoteDescriptionSet) {
      dev.log('[WebRTC] Queuing ICE candidate (remote desc not set yet)');
      _pendingCandidates.add(candidate);
      return;
    }
    await _addIceCandidate(candidate);
  }

  Future<void> _drainPendingCandidates() async {
    dev.log('[WebRTC] Draining ${_pendingCandidates.length} queued candidates');
    for (final c in _pendingCandidates) {
      await _addIceCandidate(c);
    }
    _pendingCandidates.clear();
  }

  Future<void> _addIceCandidate(RTCIceCandidate candidate) async {
    try {
      await _peerConnection!.addCandidate(candidate);
    } catch (e) {
      // Non-fatal: log but continue — other candidates may work.
      dev.log('[WebRTC] addCandidate error (non-fatal): $e');
    }
  }

  // ── Signaling Listeners ───────────────────────────────────────────────────

  void _setupSignalingListeners() {
    signalingService.onOffer = (sdp) {
      dev.log('[WebRTC] Received offer');
      _remotePeerId ??= sdp.fromId;
      _handleOffer(sdp.sessionDescription);
    };

    signalingService.onAnswer = (sdp) {
      dev.log('[WebRTC] Received answer');
      _handleAnswer(sdp.sessionDescription);
    };

    signalingService.onIceCandidate = (candidate) {
      _handleRemoteIceCandidate(candidate);
    };

    signalingService.onPeerLeft = () {
      onConnectionStateChange(RTCPeerConnectionState.RTCPeerConnectionStateDisconnected);
      dispose();
    };
  }

  // ── Camera Toggle ─────────────────────────────────────────────────────────

  Future<void> toggleCamera() async {
    final videoTracks = _localStream?.getVideoTracks();
    if (videoTracks == null || videoTracks.isEmpty) return;
    final enabled = videoTracks.first.enabled;
    videoTracks.first.enabled = !enabled;
  }

  Future<void> toggleMicrophone() async {
    final audioTracks = _localStream?.getAudioTracks();
    if (audioTracks == null || audioTracks.isEmpty) return;
    final enabled = audioTracks.first.enabled;
    audioTracks.first.enabled = !enabled;
  }

  Future<void> switchCamera() async {
    final videoTracks = _localStream?.getVideoTracks();
    if (videoTracks == null || videoTracks.isEmpty) return;
    await Helper.switchCamera(videoTracks.first);
  }

  // ── Cleanup ───────────────────────────────────────────────────────────────

  Future<void> dispose() async {
    dev.log('[WebRTC] Disposing…');
    _pendingCandidates.clear();
    _remoteDescriptionSet = false;

    _localStream?.getTracks().forEach((t) => t.stop());
    await _localStream?.dispose();
    _localStream = null;

    await _peerConnection?.close();
    _peerConnection = null;
  }
}