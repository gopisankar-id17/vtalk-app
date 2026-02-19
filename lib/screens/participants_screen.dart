// lib/screens/participants_screen.dart
//
// Bottom sheet or full screen showing call participants
// with speaking glow animation and host controls.

import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_container.dart';

class Participant {
  final String id;
  final String name;
  bool isMuted;
  bool isCameraOff;
  bool isSpeaking;
  bool isHost;

  Participant({
    required this.id,
    required this.name,
    this.isMuted = false,
    this.isCameraOff = false,
    this.isSpeaking = false,
    this.isHost = false,
  });
}

class ParticipantsSheet extends StatefulWidget {
  const ParticipantsSheet({
    super.key,
    required this.participants,
    required this.localId,
  });

  final List<Participant> participants;
  final String localId;

  @override
  State<ParticipantsSheet> createState() => _ParticipantsSheetState();
}

class _ParticipantsSheetState extends State<ParticipantsSheet> {
  // Simulate speaking animation cycling
  late Timer _speakTimer;

  @override
  void initState() {
    super.initState();
    _speakTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _speakTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      blur: 20,
      color: const Color(0xDD1A1A1A),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(AppTheme.radius)),
      border: false,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: AppTheme.textHint,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Participants (${widget.participants.length})',
                style: AppTheme.title,
              ),
              IconButton(
                icon: const Icon(Icons.close, color: AppTheme.textSecondary),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.5,
            ),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: widget.participants.length,
              itemBuilder: (_, i) => _ParticipantTile(
                p: widget.participants[i],
                isLocal: widget.participants[i].id == widget.localId,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ParticipantTile extends StatefulWidget {
  const _ParticipantTile({required this.p, required this.isLocal});
  final Participant p;
  final bool isLocal;

  @override
  State<_ParticipantTile> createState() => _ParticipantTileState();
}

class _ParticipantTileState extends State<_ParticipantTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glowCtrl;
  late final Animation<double> _glowAnim;

  @override
  void initState() {
    super.initState();
    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _glowAnim = Tween(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _glowCtrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _glowCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          // Avatar with speaking glow
          AnimatedBuilder(
            animation: _glowAnim,
            builder: (_, __) => Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppTheme.bg3,
                shape: BoxShape.circle,
                boxShadow: p.isSpeaking
                    ? [
                        BoxShadow(
                          color: AppTheme.green.withOpacity(_glowAnim.value * 0.7),
                          blurRadius: 12,
                          spreadRadius: 2,
                        ),
                      ]
                    : [],
              ),
              child: Center(
                child: Text(
                  p.name.substring(0, 1).toUpperCase(),
                  style: TextStyle(
                    color: p.isSpeaking ? AppTheme.green : AppTheme.textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Name + speaking label
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      p.name + (widget.isLocal ? ' (You)' : ''),
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontWeight: FontWeight.w500,
                        fontSize: 14,
                      ),
                    ),
                    if (p.isHost) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.blue.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'Host',
                          style: TextStyle(
                            color: AppTheme.blue,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (p.isSpeaking)
                  const Text(
                    'Speaking…',
                    style: TextStyle(color: AppTheme.green, fontSize: 11),
                  ),
              ],
            ),
          ),
          // Media indicators
          Row(
            children: [
              Icon(
                p.isMuted ? Icons.mic_off : Icons.mic,
                color: p.isMuted ? AppTheme.red : AppTheme.textSecondary,
                size: 18,
              ),
              const SizedBox(width: 8),
              Icon(
                p.isCameraOff ? Icons.videocam_off : Icons.videocam,
                color: p.isCameraOff ? AppTheme.red : AppTheme.textSecondary,
                size: 18,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
