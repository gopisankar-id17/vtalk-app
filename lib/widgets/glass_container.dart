// lib/widgets/glass_container.dart

import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// A frosted-glass effect container.
/// Wrap any child widget to give it a premium glassmorphism appearance.
class GlassContainer extends StatelessWidget {
  const GlassContainer({
    super.key,
    required this.child,
    this.borderRadius,
    this.padding,
    this.margin,
    this.blur = 12.0,
    this.color = AppTheme.glassWhite,
    this.border = true,
    this.shadows,
  });

  final Widget child;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double blur;
  final Color color;
  final bool border;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final br = borderRadius ?? BorderRadius.circular(AppTheme.radius);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: br,
        boxShadow: shadows ?? AppTheme.softShadow,
      ),
      child: ClipRRect(
        borderRadius: br,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: color,
              borderRadius: br,
              border: border
                  ? Border.all(color: AppTheme.glassBorder, width: 0.5)
                  : null,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
