// lib/widgets/circle_button.dart

import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// A circular button widget for the call control bar.
class CircleButton extends StatelessWidget {
  const CircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.label,
    this.active = true,
    this.activeColor = AppTheme.bg3,
    this.inactiveColor = const Color(0xFF3A2020),
    this.iconColor = AppTheme.textPrimary,
    this.inactiveIconColor = AppTheme.red,
    this.size = 56.0,
    this.iconSize = 22.0,
    this.glowColor,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? label;
  final bool active;
  final Color activeColor;
  final Color inactiveColor;
  final Color iconColor;
  final Color inactiveIconColor;
  final double size;
  final double iconSize;
  final Color? glowColor;

  @override
  Widget build(BuildContext context) {
    final bg = active ? activeColor : inactiveColor;
    final fg = active ? iconColor : inactiveIconColor;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              boxShadow: glowColor != null
                  ? [
                      BoxShadow(
                        color: glowColor!.withOpacity(0.5),
                        blurRadius: 12,
                        spreadRadius: 1,
                      ),
                    ]
                  : AppTheme.softShadow,
            ),
            child: Icon(icon, color: fg, size: iconSize),
          ),
          if (label != null) ...[
            const SizedBox(height: 6),
            Text(label!, style: AppTheme.caption),
          ],
        ],
      ),
    );
  }
}
