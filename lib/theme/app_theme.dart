// lib/theme/app_theme.dart

import 'package:flutter/material.dart';

/// Central theme constants for the VTalk premium design system.
abstract class AppTheme {
  // ── Brand Colours ──────────────────────────────────────────────────────────
  static const bg0 = Color(0xFF0A0A0A);      // darkest background
  static const bg1 = Color(0xFF121212);      // scaffold bg
  static const bg2 = Color(0xFF1E1E1E);      // card/surface
  static const bg3 = Color(0xFF2A2A2A);      // elevated surface
  static const glassWhite = Color(0x1AFFFFFF); // white w/ 10% opacity for glass
  static const glassBorder = Color(0x33FFFFFF); // 20% white border

  static const blue = Color(0xFF4FC3F7);
  static const blueDark = Color(0xFF0288D1);
  static const green = Color(0xFF66BB6A);
  static const red = Color(0xFFEF5350);
  static const amber = Color(0xFFFFCA28);

  static const textPrimary = Color(0xFFEAEAEA);
  static const textSecondary = Color(0xFF9E9E9E);
  static const textHint = Color(0xFF616161);

  // ── Gradients ──────────────────────────────────────────────────────────────
  static const bgGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0D1117), Color(0xFF161B22), Color(0xFF0A0E13)],
  );

  static const controlBarGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Colors.transparent, Color(0xCC000000)],
  );

  // ── Sizing ─────────────────────────────────────────────────────────────────
  static const radius = 20.0;
  static const radiusSmall = 12.0;
  static const radiusPill = 100.0;

  // ── Shadows ────────────────────────────────────────────────────────────────
  static List<BoxShadow> softShadow = [
    BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 20, offset: const Offset(0, 8)),
  ];

  static List<BoxShadow> glowBlue = [
    BoxShadow(color: blue.withOpacity(0.5), blurRadius: 16, spreadRadius: 2),
  ];

  static List<BoxShadow> glowRed = [
    BoxShadow(color: red.withOpacity(0.5), blurRadius: 16, spreadRadius: 2),
  ];

  static List<BoxShadow> glowGreen = [
    BoxShadow(color: green.withOpacity(0.4), blurRadius: 20, spreadRadius: 4),
  ];

  // ── Text Styles ────────────────────────────────────────────────────────────
  static const headline = TextStyle(
    color: textPrimary, fontSize: 24, fontWeight: FontWeight.w600, letterSpacing: -0.5,
  );
  static const title = TextStyle(
    color: textPrimary, fontSize: 18, fontWeight: FontWeight.w500,
  );
  static const body = TextStyle(color: textSecondary, fontSize: 14);
  static const caption = TextStyle(color: textHint, fontSize: 12);
}
