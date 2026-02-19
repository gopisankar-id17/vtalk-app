// lib/screens/settings_screen.dart
//
// In-call settings with Audio, Video, and General tabs.

import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_container.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  // State
  bool _noiseSuppression = true;
  bool _echoCancellation = true;
  double _micVolume = 0.8;
  bool _hd = true;
  bool _mirrorVideo = true;
  String _resolution = '720p';
  bool _darkMode = true;
  bool _autoMute = false;
  bool _notifications = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg1,
      appBar: AppBar(
        backgroundColor: AppTheme.bg1,
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppTheme.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Settings', style: AppTheme.title),
        elevation: 0,
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppTheme.blue,
          unselectedLabelColor: AppTheme.textSecondary,
          indicatorColor: AppTheme.blue,
          indicatorSize: TabBarIndicatorSize.label,
          tabs: const [
            Tab(text: 'Audio'),
            Tab(text: 'Video'),
            Tab(text: 'General'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _AudioTab(
            noiseSuppression: _noiseSuppression,
            echoCancellation: _echoCancellation,
            micVolume: _micVolume,
            onNoiseSuppression: (v) => setState(() => _noiseSuppression = v),
            onEchoCancellation: (v) => setState(() => _echoCancellation = v),
            onMicVolume: (v) => setState(() => _micVolume = v),
          ),
          _VideoTab(
            hd: _hd,
            mirrorVideo: _mirrorVideo,
            resolution: _resolution,
            onHd: (v) => setState(() => _hd = v),
            onMirrorVideo: (v) => setState(() => _mirrorVideo = v),
            onResolution: (v) => setState(() => _resolution = v!),
          ),
          _GeneralTab(
            darkMode: _darkMode,
            autoMute: _autoMute,
            notifications: _notifications,
            onDarkMode: (v) => setState(() => _darkMode = v),
            onAutoMute: (v) => setState(() => _autoMute = v),
            onNotifications: (v) => setState(() => _notifications = v),
          ),
        ],
      ),
    );
  }
}

// ── Shared settings list item ─────────────────────────────────────────────────

class _SettingTile extends StatelessWidget {
  const _SettingTile({required this.label, this.subtitle, required this.trailing});
  final String label;
  final String? subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.bg2,
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      ),
      child: ListTile(
        title: Text(label,
            style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14)),
        subtitle: subtitle != null
            ? Text(subtitle!,
                style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12))
            : null,
        trailing: trailing,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          color: AppTheme.textHint,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

// ── Audio Tab ─────────────────────────────────────────────────────────────────

class _AudioTab extends StatelessWidget {
  const _AudioTab({
    required this.noiseSuppression,
    required this.echoCancellation,
    required this.micVolume,
    required this.onNoiseSuppression,
    required this.onEchoCancellation,
    required this.onMicVolume,
  });

  final bool noiseSuppression, echoCancellation;
  final double micVolume;
  final ValueChanged<bool> onNoiseSuppression, onEchoCancellation;
  final ValueChanged<double> onMicVolume;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        const _SectionHeader('Microphone'),
        _SettingTile(
          label: 'Noise suppression',
          subtitle: 'Filter background sounds',
          trailing: Switch(
            value: noiseSuppression,
            onChanged: onNoiseSuppression,
            activeColor: AppTheme.blue,
          ),
        ),
        _SettingTile(
          label: 'Echo cancellation',
          subtitle: 'Prevent feedback loops',
          trailing: Switch(
            value: echoCancellation,
            onChanged: onEchoCancellation,
            activeColor: AppTheme.blue,
          ),
        ),
        const _SectionHeader('Volume'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              const Icon(Icons.mic_none, color: AppTheme.textSecondary, size: 20),
              Expanded(
                child: Slider(
                  value: micVolume,
                  onChanged: onMicVolume,
                  activeColor: AppTheme.blue,
                  inactiveColor: AppTheme.bg3,
                ),
              ),
              const Icon(Icons.mic, color: AppTheme.textSecondary, size: 20),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Video Tab ─────────────────────────────────────────────────────────────────

class _VideoTab extends StatelessWidget {
  const _VideoTab({
    required this.hd,
    required this.mirrorVideo,
    required this.resolution,
    required this.onHd,
    required this.onMirrorVideo,
    required this.onResolution,
  });

  final bool hd, mirrorVideo;
  final String resolution;
  final ValueChanged<bool> onHd, onMirrorVideo;
  final ValueChanged<String?> onResolution;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        const _SectionHeader('Quality'),
        _SettingTile(
          label: 'HD video',
          subtitle: 'Higher quality, uses more data',
          trailing: Switch(
            value: hd,
            onChanged: onHd,
            activeColor: AppTheme.blue,
          ),
        ),
        _SettingTile(
          label: 'Resolution',
          trailing: DropdownButton<String>(
            value: resolution,
            dropdownColor: AppTheme.bg2,
            style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
            underline: const SizedBox(),
            items: ['360p', '480p', '720p', '1080p']
                .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                .toList(),
            onChanged: onResolution,
          ),
        ),
        const _SectionHeader('Camera'),
        _SettingTile(
          label: 'Mirror my video',
          subtitle: 'Flip your self-view',
          trailing: Switch(
            value: mirrorVideo,
            onChanged: onMirrorVideo,
            activeColor: AppTheme.blue,
          ),
        ),
      ],
    );
  }
}

// ── General Tab ───────────────────────────────────────────────────────────────

class _GeneralTab extends StatelessWidget {
  const _GeneralTab({
    required this.darkMode,
    required this.autoMute,
    required this.notifications,
    required this.onDarkMode,
    required this.onAutoMute,
    required this.onNotifications,
  });

  final bool darkMode, autoMute, notifications;
  final ValueChanged<bool> onDarkMode, onAutoMute, onNotifications;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        const _SectionHeader('Appearance'),
        _SettingTile(
          label: 'Dark mode',
          trailing: Switch(
            value: darkMode,
            onChanged: onDarkMode,
            activeColor: AppTheme.blue,
          ),
        ),
        const _SectionHeader('Behaviour'),
        _SettingTile(
          label: 'Auto-mute on join',
          subtitle: 'Join calls muted by default',
          trailing: Switch(
            value: autoMute,
            onChanged: onAutoMute,
            activeColor: AppTheme.blue,
          ),
        ),
        _SettingTile(
          label: 'Notifications',
          subtitle: 'When participants join or leave',
          trailing: Switch(
            value: notifications,
            onChanged: onNotifications,
            activeColor: AppTheme.blue,
          ),
        ),
        const _SectionHeader('App'),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.bg2,
            borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.blue.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.videocam_rounded,
                    color: AppTheme.blue, size: 22),
              ),
              const SizedBox(width: 12),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('VTalk', style: TextStyle(
                      color: AppTheme.textPrimary, fontWeight: FontWeight.w600)),
                  Text('Version 1.0.0', style: AppTheme.caption),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
