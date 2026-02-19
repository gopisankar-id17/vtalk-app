// lib/services/signaling_service.dart
//
// WHY THIS FILE EXISTS:
// Isolates all Socket.IO transport logic so that switching to WebSockets,
// gRPC, or any other signaling protocol only requires changing this file.

import 'dart:async';
import 'dart:developer' as dev;

import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../models/sdp_message.dart';

// ─── Callback Typedefs ───────────────────────────────────────────────────────

typedef OnSdpMessage = void Function(SdpMessage msg);
typedef OnIceCandidateReceived = void Function(RTCIceCandidate candidate);
typedef OnRoomEvent = void Function();
typedef OnRoomJoined = void Function(RoomJoinedEvent event);
typedef OnPeerJoined = void Function(String peerId);
typedef OnRoomFull = void Function();

// ─── SignalingService ────────────────────────────────────────────────────────

class SignalingService {
  SignalingService({required this.serverUrl});

  final String serverUrl;

  io.Socket? _socket;
  String? _roomId;
  String? _localSocketId;

  // Callbacks wired by WebRTCService
  OnSdpMessage? onOffer;
  OnSdpMessage? onAnswer;
  OnIceCandidateReceived? onIceCandidate;
  OnRoomJoined? onRoomJoined;
  OnPeerJoined? onPeerJoined;
  OnRoomFull? onRoomFull;
  OnRoomEvent? onPeerLeft;
  void Function(String)? onSignalingError;

  String? get localSocketId => _localSocketId;

  // ── Connect ───────────────────────────────────────────────────────────────

  Future<void> connect() async {
    _socket = io.io(
      serverUrl,
      io.OptionBuilder()
          .setTransports(['websocket']) // Prefer WS; avoids HTTP long-poll overhead
          .enableAutoConnect()
          .enableReconnection()
          .setReconnectionAttempts(5)
          .setReconnectionDelay(2000)
          .build(),
    );

    final completer = Completer<void>();

    _socket!.onConnect((_) {
      _localSocketId = _socket!.id;
      dev.log('[Signaling] Connected: $_localSocketId');
      if (!completer.isCompleted) completer.complete();
    });

    _socket!.onConnectError((err) {
      dev.log('[Signaling] Connection error: $err');
      onSignalingError?.call('Cannot reach signaling server: $err');
      if (!completer.isCompleted) completer.completeError(err);
    });

    _socket!.onDisconnect((_) {
      dev.log('[Signaling] Disconnected from signaling server');
      onSignalingError?.call('Lost connection to signaling server.');
    });

    _socket!.on('room_joined', _onRoomJoined);
    _socket!.on('peer_joined', _onPeerJoined);
    _socket!.on('room_full', (_) => onRoomFull?.call());
    _socket!.on('offer', _onOffer);
    _socket!.on('answer', _onAnswer);
    _socket!.on('ice_candidate', _onIceCandidate);
    _socket!.on('peer_left', (_) => onPeerLeft?.call());
    _socket!.on('error', (data) => onSignalingError?.call(data['message']));

    _socket!.connect();
    return completer.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () => throw TimeoutException('Signaling server connection timed out'),
    );
  }

  // ── Room ──────────────────────────────────────────────────────────────────

  void joinRoom(String roomId) {
    _roomId = roomId;
    _socket!.emit('join', {'roomId': roomId});
    dev.log('[Signaling] Joining room: $roomId');
  }

  void leaveRoom() {
    _socket?.emit('leave', {});
    _roomId = null;
  }

  // ── Send Messages ─────────────────────────────────────────────────────────

  void sendOffer({required RTCSessionDescription sdp, String? targetId}) {
    _socket!.emit('offer', {
      'roomId': _roomId,
      'sdp': {'type': sdp.type, 'sdp': sdp.sdp},
      if (targetId != null) 'targetId': targetId,
    });
  }

  void sendAnswer({required RTCSessionDescription sdp, String? targetId}) {
    _socket!.emit('answer', {
      'roomId': _roomId,
      'sdp': {'type': sdp.type, 'sdp': sdp.sdp},
      if (targetId != null) 'targetId': targetId,
    });
  }

  void sendIceCandidate({
    required RTCIceCandidate candidate,
    String? targetId,
  }) {
    _socket!.emit('ice_candidate', {
      'roomId': _roomId,
      'candidate': {
        'candidate': candidate.candidate,
        'sdpMid': candidate.sdpMid,
        'sdpMLineIndex': candidate.sdpMLineIndex,
      },
      if (targetId != null) 'targetId': targetId,
    });
  }

  // ── Receive Messages ──────────────────────────────────────────────────────

  void _onRoomJoined(dynamic data) {
    final event = RoomJoinedEvent(
      roomId: data['roomId'] as String,
      peerCount: data['peerCount'] as int,
      youAre: data['youAre'] as String,
    );
    dev.log('[Signaling] Room joined: ${event.roomId}, peers: ${event.peerCount}');
    onRoomJoined?.call(event);
  }

  void _onPeerJoined(dynamic data) {
    final peerId = data['peerId'] as String;
    dev.log('[Signaling] Peer joined: $peerId');
    onPeerJoined?.call(peerId);
  }

  void _onOffer(dynamic data) {
    final msg = SdpMessage(
      sessionDescription: RTCSessionDescription(
        data['sdp']['sdp'] as String,
        data['sdp']['type'] as String,
      ),
      fromId: data['fromId'] as String,
    );
    onOffer?.call(msg);
  }

  void _onAnswer(dynamic data) {
    final msg = SdpMessage(
      sessionDescription: RTCSessionDescription(
        data['sdp']['sdp'] as String,
        data['sdp']['type'] as String,
      ),
      fromId: data['fromId'] as String,
    );
    onAnswer?.call(msg);
  }

  void _onIceCandidate(dynamic data) {
    final c = data['candidate'];
    final candidate = RTCIceCandidate(
      c['candidate'] as String?,
      c['sdpMid'] as String?,
      c['sdpMLineIndex'] as int?,
    );
    onIceCandidate?.call(candidate);
  }

  // ── Cleanup ───────────────────────────────────────────────────────────────

  void dispose() {
    leaveRoom();
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }
}

// ─── Helper Models ────────────────────────────────────────────────────────────

class RoomJoinedEvent {
  const RoomJoinedEvent({
    required this.roomId,
    required this.peerCount,
    required this.youAre,
  });
  final String roomId;
  final int peerCount;
  final String youAre;
}

class TimeoutException implements Exception {
  const TimeoutException(this.message);
  final String message;
  @override
  String toString() => message;
}