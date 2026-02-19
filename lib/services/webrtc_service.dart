// lib/services/webrtc_service.dart

import 'dart:async';
import 'dart:developer' as dev;

import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../models/webrtc_config.dart';
import 'signaling_service.dart';

typedef OnRemoteStream = void Function(MediaStream stream);
typedef OnConnectionStateChange = void Function(RTCPeerConnectionState state);
typedef OnError = void Function(String message);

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

  final List<RTCIceCandidate> _pendingCandidates = [];
  bool _remoteDescriptionSet = false;
  bool _isInitiator = false;
  String? _remotePeerId;

  Future<MediaStream> initialize({
    required bool isInitiator,
    required String localPeerId,
    String? remotePeerId,
  }) async {
    _isInitiator = isInitiator;
    _remotePeerId = remotePeerId;

    dev.log('[WebRTC] Initializing — isInitiator: $isInitiator');
    _localStream = await _getUserMedia();
    await _createPeerConnection();
    _setupSignalingListeners();

    if (isInitiator) {
      await Future.delayed(const Duration(milliseconds: 800));
      await _createAndSendOffer();
    }

    return _localStream!;
  }

  // ── Media ─────────────────────────────────────────────────────────────────

  Future<MediaStream> _getUserMedia() async {
    try {
      final stream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': {
          'facingMode': 'user',
          'width':  {'ideal': 640},
          'height': {'ideal': 480},
          'frameRate': {'ideal': 30},
        },
      });
      dev.log('[WebRTC] Local stream — '
          'audio: ${stream.getAudioTracks().length}, '
          'video: ${stream.getVideoTracks().length}');
      for (final t in stream.getVideoTracks()) {
        dev.log('[WebRTC] Video track: id=${t.id} enabled=${t.enabled} muted=${t.muted}');
      }
      return stream;
    } catch (e) {
      final msg = _friendlyError(e);
      dev.log('[WebRTC] getUserMedia error: $e');
      onError(msg);
      rethrow;
    }
  }

  String _friendlyError(Object e) {
    final s = e.toString().toLowerCase();
    if (s.contains('notallowed') || s.contains('permission')) {
      return 'Permission denied — go to Settings → Apps → vtalk → Permissions.';
    }
    if (s.contains('notfound')) return 'No camera found on this device.';
    if (s.contains('notreadable')) return 'Camera in use by another app.';
    return 'Camera/mic error: $e';
  }

  // ── PeerConnection ────────────────────────────────────────────────────────

  Future<void> _createPeerConnection() async {
    // sdpSemantics unified-plan is REQUIRED — without it onTrack never fires
    final config = {
      ...WebRTCConfig.rtcConfig,
      'sdpSemantics': 'unified-plan',
    };

    _peerConnection = await createPeerConnection(config);

    // Add each track individually — do NOT use addStream()
    for (final track in _localStream!.getTracks()) {
      await _peerConnection!.addTrack(track, _localStream!);
      dev.log('[WebRTC] addTrack: ${track.kind} id=${track.id}');
    }

    // onTrack fires when remote peer's tracks arrive
    _peerConnection!.onTrack = (RTCTrackEvent event) {
      dev.log('[WebRTC] *** onTrack fired ***');
      dev.log('[WebRTC]   track.kind  = ${event.track.kind}');
      dev.log('[WebRTC]   track.id    = ${event.track.id}');
      dev.log('[WebRTC]   track.enabled = ${event.track.enabled}');
      dev.log('[WebRTC]   streams.length = ${event.streams.length}');

      if (event.streams.isNotEmpty) {
        final stream = event.streams.first;
        dev.log('[WebRTC]   stream.id = ${stream.id}');
        dev.log('[WebRTC]   stream video tracks = ${stream.getVideoTracks().length}');
        dev.log('[WebRTC]   stream audio tracks = ${stream.getAudioTracks().length}');
        // Notify UI for every track — UI will attach stream to renderer
        onRemoteStream(stream);
      }
    };

    // onAddStream is the OLD API but some Android devices still use it
    // Keep both to maximise compatibility
    _peerConnection!.onAddStream = (MediaStream stream) {
      dev.log('[WebRTC] *** onAddStream fired (legacy) ***');
      dev.log('[WebRTC]   video tracks = ${stream.getVideoTracks().length}');
      dev.log('[WebRTC]   audio tracks = ${stream.getAudioTracks().length}');
      onRemoteStream(stream);
    };

    _peerConnection!.onIceCandidate = (RTCIceCandidate c) {
      if (c.candidate != null && c.candidate!.isNotEmpty) {
        dev.log('[WebRTC] ICE candidate: ${c.candidate!.substring(0, 50)}');
        signalingService.sendIceCandidate(
            candidate: c, targetId: _remotePeerId);
      }
    };

    _peerConnection!.onIceConnectionState = (RTCIceConnectionState state) {
      dev.log('[WebRTC] ICE state → $state');
      if (state == RTCIceConnectionState.RTCIceConnectionStateConnected ||
          state == RTCIceConnectionState.RTCIceConnectionStateCompleted) {
        onConnectionStateChange(
            RTCPeerConnectionState.RTCPeerConnectionStateConnected);
      }
      if (state == RTCIceConnectionState.RTCIceConnectionStateFailed) {
        onError('ICE connection failed — no network path found.');
      }
    };

    _peerConnection!.onConnectionState = (RTCPeerConnectionState state) {
      dev.log('[WebRTC] Connection state → $state');
      onConnectionStateChange(state);
    };

    _peerConnection!.onIceGatheringState = (RTCIceGatheringState s) =>
        dev.log('[WebRTC] Gathering → $s');
    _peerConnection!.onSignalingState = (RTCSignalingState s) =>
        dev.log('[WebRTC] Signaling → $s');

    dev.log('[WebRTC] PeerConnection created');
  }

  // ── Offer / Answer ────────────────────────────────────────────────────────

  Future<void> _createAndSendOffer() async {
    try {
      dev.log('[WebRTC] Creating offer...');
      final offer = await _peerConnection!.createOffer({
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': true,
      });
      dev.log('[WebRTC] Offer SDP type: ${offer.type}');
      await _peerConnection!.setLocalDescription(offer);
      dev.log('[WebRTC] Local description set (offer)');
      signalingService.sendOffer(sdp: offer, targetId: _remotePeerId);
    } catch (e) {
      dev.log('[WebRTC] createOffer error: $e');
      onError('Failed to create offer: $e');
    }
  }

  Future<void> _handleOffer(RTCSessionDescription offer) async {
    try {
      dev.log('[WebRTC] Handling received offer...');
      await _peerConnection!.setRemoteDescription(offer);
      _remoteDescriptionSet = true;
      dev.log('[WebRTC] Remote description set (offer)');
      await _drainPendingCandidates();

      final answer = await _peerConnection!.createAnswer({
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': true,
      });
      dev.log('[WebRTC] Answer SDP type: ${answer.type}');
      await _peerConnection!.setLocalDescription(answer);
      dev.log('[WebRTC] Local description set (answer)');
      signalingService.sendAnswer(sdp: answer, targetId: _remotePeerId);
    } catch (e) {
      dev.log('[WebRTC] handleOffer error: $e');
      onError('Failed to handle offer: $e');
    }
  }

  Future<void> _handleAnswer(RTCSessionDescription answer) async {
    try {
      dev.log('[WebRTC] Handling received answer...');
      await _peerConnection!.setRemoteDescription(answer);
      _remoteDescriptionSet = true;
      dev.log('[WebRTC] Remote description set (answer)');
      await _drainPendingCandidates();
    } catch (e) {
      dev.log('[WebRTC] handleAnswer error: $e');
      onError('Failed to handle answer: $e');
    }
  }

  // ── ICE Queue ─────────────────────────────────────────────────────────────

  Future<void> _handleRemoteIceCandidate(RTCIceCandidate c) async {
    if (!_remoteDescriptionSet) {
      dev.log('[WebRTC] Queuing ICE candidate (no remote desc yet)');
      _pendingCandidates.add(c);
      return;
    }
    await _addCandidate(c);
  }

  Future<void> _drainPendingCandidates() async {
    dev.log('[WebRTC] Draining ${_pendingCandidates.length} queued candidates');
    for (final c in List.from(_pendingCandidates)) {
      await _addCandidate(c);
    }
    _pendingCandidates.clear();
  }

  Future<void> _addCandidate(RTCIceCandidate c) async {
    try {
      await _peerConnection!.addCandidate(c);
    } catch (e) {
      dev.log('[WebRTC] addCandidate error (non-fatal): $e');
    }
  }

  // ── Signaling Listeners ───────────────────────────────────────────────────

  void _setupSignalingListeners() {
    signalingService.onOffer = (msg) {
      dev.log('[WebRTC] Received OFFER from ${msg.fromId}');
      _remotePeerId ??= msg.fromId;
      _handleOffer(msg.sessionDescription);
    };
    signalingService.onAnswer = (msg) {
      dev.log('[WebRTC] Received ANSWER from ${msg.fromId}');
      _handleAnswer(msg.sessionDescription);
    };
    signalingService.onIceCandidate = _handleRemoteIceCandidate;
    signalingService.onPeerLeft = () {
      dev.log('[WebRTC] Peer left');
      onConnectionStateChange(
          RTCPeerConnectionState.RTCPeerConnectionStateClosed);
      dispose();
    };
  }

  // ── Controls ──────────────────────────────────────────────────────────────

  Future<void> toggleCamera() async {
    final t = _localStream?.getVideoTracks();
    if (t == null || t.isEmpty) return;
    t.first.enabled = !t.first.enabled;
  }

  Future<void> toggleMicrophone() async {
    final t = _localStream?.getAudioTracks();
    if (t == null || t.isEmpty) return;
    t.first.enabled = !t.first.enabled;
  }

  Future<void> switchCamera() async {
    final t = _localStream?.getVideoTracks();
    if (t == null || t.isEmpty) return;
    await Helper.switchCamera(t.first);
  }

  // ── Dispose ───────────────────────────────────────────────────────────────

  Future<void> dispose() async {
    dev.log('[WebRTC] Disposing...');
    _pendingCandidates.clear();
    _remoteDescriptionSet = false;
    _localStream?.getTracks().forEach((t) => t.stop());
    await _localStream?.dispose();
    _localStream = null;
    await _peerConnection?.close();
    _peerConnection = null;
  }
}