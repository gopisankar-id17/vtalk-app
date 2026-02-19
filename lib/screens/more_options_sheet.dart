// lib/screens/more_options_sheet.dart
//
// Bottom sheet shown when user taps "More" in the call controls bar.

import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_container.dart';

class MoreOptionsSheet extends StatelessWidget {
  const MoreOptionsSheet({
    super.key,
    this.onParticipants,
    this.onChat,
    this.onRaiseHand,
    this.onSettings,
    this.onCaptions,
    this.onRecord,
  });

  final VoidCallback? onParticipants;
  final VoidCallback? onChat;
  final VoidCallback? onRaiseHand;
  final VoidCallback? onSettings;
  final VoidCallback? onCaptions;
  final VoidCallback? onRecord;

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      blur: 20,
      color: const Color(0xDD1A1A1A),
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppTheme.radius),
      ),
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
          // Title
          const Align(
            alignment: Alignment.centerLeft,
            child: Text('More options', style: AppTheme.title),
          ),
          const SizedBox(height: 20),
          // Grid
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 4,
            mainAxisSpacing: 16,
            crossAxisSpacing: 8,
            children: [
              _OptionTile(
                icon: Icons.people_outline,
                label: 'Participants',
                onTap: () {
                  Navigator.pop(context);
                  onParticipants?.call();
                },
              ),
              _OptionTile(
                icon: Icons.chat_bubble_outline,
                label: 'Chat',
                onTap: () {
                  Navigator.pop(context);
                  onChat?.call();
                },
              ),
              _OptionTile(
                icon: Icons.back_hand_outlined,
                label: 'Raise hand',
                onTap: () {
                  Navigator.pop(context);
                  onRaiseHand?.call();
                },
              ),
              _OptionTile(
                icon: Icons.closed_caption_outlined,
                label: 'Captions',
                onTap: () {
                  Navigator.pop(context);
                  onCaptions?.call();
                },
              ),
              _OptionTile(
                icon: Icons.screen_share_outlined,
                label: 'Share screen',
                onTap: () => Navigator.pop(context),
              ),
              _OptionTile(
                icon: Icons.fiber_manual_record,
                label: 'Record',
                iconColor: AppTheme.red,
                onTap: () {
                  Navigator.pop(context);
                  onRecord?.call();
                },
              ),
              _OptionTile(
                icon: Icons.settings_outlined,
                label: 'Settings',
                onTap: () {
                  Navigator.pop(context);
                  onSettings?.call();
                },
              ),
              _OptionTile(
                icon: Icons.report_outlined,
                label: 'Report',
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor = AppTheme.textPrimary,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppTheme.bg3,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.glassBorder, width: 0.5),
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: AppTheme.caption,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
