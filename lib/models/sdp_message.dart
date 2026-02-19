// lib/models/sdp_message.dart

import 'package:flutter_webrtc/flutter_webrtc.dart';

class SdpMessage {
  const SdpMessage({
    required this.sessionDescription,
    required this.fromId,
  });

  final RTCSessionDescription sessionDescription;
  final String fromId;
}