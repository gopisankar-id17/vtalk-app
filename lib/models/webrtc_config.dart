// lib/models/webrtc_config.dart
//
// WHY STUN AND TURN?
//
// STUN (Session Traversal Utilities for NAT):
//   Tells each peer its public IP + port by reflecting the request back.
//   Works for most residential NATs (full-cone, port-restricted).
//   FREE to operate — Google provides public servers.
//
// TURN (Traversal Using Relays around NAT):
//   When STUN fails (symmetric NAT, strict corporate firewall), the TURN
//   server acts as a media relay.  Both peers connect to TURN and the
//   server proxies the media.  This guarantees connectivity at the cost
//   of bandwidth and latency on the TURN server.
//   MUST be self-hosted or paid (e.g., Twilio, Metered.ca, Coturn).
//
// WHY MULTIPLE STUN SERVERS?
//   If one STUN server is unreachable the ICE agent automatically falls
//   back to the next one.

class WebRTCConfig {
  static const Map<String, dynamic> iceServers = {
    'iceServers': [
      // ── STUN Servers (free, public) ────────────────────────────────────
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
      {'urls': 'stun:stun2.l.google.com:19302'},
      {'urls': 'stun:stun.cloudflare.com:3478'},

      // ── TURN Server (required for symmetric NAT / corporate firewalls) ─
      // Replace the values below with your own TURN server credentials.
      //
      // Hosted options:
      //   • Metered.ca (free tier):  https://www.metered.ca/tools/openrelay/
      //   • Twilio (paid):           https://www.twilio.com/stun-turn
      //   • Self-host with Coturn:   https://github.com/coturn/coturn
      {
        'urls': [
          'turn:openrelay.metered.ca:80',
          'turn:openrelay.metered.ca:443',
          'turn:openrelay.metered.ca:443?transport=tcp', // TCP fallback for port 80/443 firewalls
          'turns:openrelay.metered.ca:443',             // TLS-encrypted TURN
        ],
        'username': 'openrelayproject',
        'credential': 'openrelayproject',
      },
    ],
    // WHY iceTransportPolicy?
    // 'all' = try direct P2P first, fall back to TURN if needed (recommended).
    // 'relay' = always use TURN (useful for debugging TURN credentials).
    'iceTransportPolicy': 'all',

    // WHY bundlePolicy?
    // 'max-bundle' sends all media over a single port — reduces NAT mapping
    // overhead and simplifies firewall rules.
    'bundlePolicy': 'max-bundle',

    // WHY rtcpMuxPolicy?
    // 'require' multiplexes RTCP with RTP on the same port.
    // This halves the number of ports required.
    'rtcpMuxPolicy': 'require',
  };

  // Signaling server URL — update to your deployed server address.
  static const String signalingServerUrl = 'http://YOUR_SERVER_IP:3000';
}