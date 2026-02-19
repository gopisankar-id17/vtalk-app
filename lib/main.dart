// lib/main.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/splash_screen.dart';
import 'screens/lobby_screen.dart';
import 'screens/home_screen.dart';
import 'screens/call_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF0A0010),
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  runApp(const VideoCallApp());
}

// ─────────────────────────────────────────────
//  Design Tokens
// ─────────────────────────────────────────────
abstract class AppColors {
  // Core palette — deep ultraviolet base
  static const background    = Color(0xFF0A0010);  // near-black violet
  static const surface       = Color(0xFF130020);  // deep purple surface
  static const surfaceHigh   = Color(0xFF1E0035);  // elevated surface
  static const surfaceCard   = Color(0xFF240040);  // card background

  // Vivid gradient anchors
  static const violetHot     = Color(0xFFBB00FF);  // electric violet
  static const magentaBlaze  = Color(0xFFFF0090);  // hot magenta
  static const cyanArc       = Color(0xFF00EFFF);  // arc cyan
  static const amberGlow     = Color(0xFFFFB830);  // warm amber highlight

  // Semantic
  static const onPrimary     = Color(0xFFFFFFFF);
  static const onSurface     = Color(0xFFEDE0FF);
  static const onSurfaceDim  = Color(0xFF9E82C0);
  static const error         = Color(0xFFFF4F6B);
  static const success       = Color(0xFF00E5A0);

  // Gradient presets
  static const Gradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [violetHot, magentaBlaze],
  );

  static const Gradient cyanVioletGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [cyanArc, violetHot],
  );

  static const Gradient backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF0D0018), Color(0xFF08000E)],
  );

  static const Gradient auraSplash = RadialGradient(
    center: Alignment(-0.2, -0.5),
    radius: 1.4,
    colors: [Color(0x55BB00FF), Color(0x22FF0090), Color(0x00000000)],
  );
}

abstract class AppTypography {
  // Syne — geometric, futuristic display face
  static const displayXL = TextStyle(
    fontFamily: 'Syne',
    fontWeight: FontWeight.w800,
    fontSize: 40,
    letterSpacing: -1.5,
    color: AppColors.onPrimary,
    height: 1.05,
  );

  static const displayL = TextStyle(
    fontFamily: 'Syne',
    fontWeight: FontWeight.w800,
    fontSize: 32,
    letterSpacing: -1.0,
    color: AppColors.onPrimary,
    height: 1.1,
  );

  static const displayM = TextStyle(
    fontFamily: 'Syne',
    fontWeight: FontWeight.w700,
    fontSize: 24,
    letterSpacing: -0.5,
    color: AppColors.onPrimary,
    height: 1.2,
  );

  // DM Sans — clean, legible body
  static const bodyL = TextStyle(
    fontFamily: 'DM Sans',
    fontWeight: FontWeight.w400,
    fontSize: 16,
    color: AppColors.onSurface,
    height: 1.5,
  );

  static const bodyM = TextStyle(
    fontFamily: 'DM Sans',
    fontWeight: FontWeight.w400,
    fontSize: 14,
    color: AppColors.onSurface,
    height: 1.5,
  );

  static const bodyS = TextStyle(
    fontFamily: 'DM Sans',
    fontWeight: FontWeight.w400,
    fontSize: 12,
    color: AppColors.onSurfaceDim,
    height: 1.4,
  );

  static const labelL = TextStyle(
    fontFamily: 'Syne',
    fontWeight: FontWeight.w700,
    fontSize: 14,
    letterSpacing: 0.5,
    color: AppColors.onPrimary,
  );

  static const labelM = TextStyle(
    fontFamily: 'Syne',
    fontWeight: FontWeight.w600,
    fontSize: 12,
    letterSpacing: 1.0,
    color: AppColors.onSurfaceDim,
  );
}

abstract class AppRadius {
  static const sm  = BorderRadius.all(Radius.circular(12));
  static const md  = BorderRadius.all(Radius.circular(18));
  static const lg  = BorderRadius.all(Radius.circular(24));
  static const xl  = BorderRadius.all(Radius.circular(32));
  static const pill = BorderRadius.all(Radius.circular(100));
}

abstract class AppShadows {
  static List<BoxShadow> glow(Color color, {double blurRadius = 24, double spreadRadius = 0}) => [
    BoxShadow(
      color: color.withAlpha(90),
      blurRadius: blurRadius,
      spreadRadius: spreadRadius,
    ),
    BoxShadow(
      color: color.withAlpha(40),
      blurRadius: blurRadius * 2.5,
      spreadRadius: spreadRadius,
    ),
  ];

  static List<BoxShadow> primaryGlow = glow(AppColors.violetHot);
  static List<BoxShadow> magentaGlow = glow(AppColors.magentaBlaze);
  static List<BoxShadow> cyanGlow    = glow(AppColors.cyanArc, blurRadius: 16);

  static List<BoxShadow> card = [
    BoxShadow(
      color: Colors.black.withAlpha(100),
      blurRadius: 20,
      offset: const Offset(0, 8),
    ),
    BoxShadow(
      color: AppColors.violetHot.withAlpha(20),
      blurRadius: 40,
      spreadRadius: -4,
    ),
  ];
}

// ─────────────────────────────────────────────
//  Reusable Components
// ─────────────────────────────────────────────

/// A button with a full gradient fill and a neon glow.
class GradientButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final Gradient gradient;
  final List<BoxShadow>? boxShadow;
  final BorderRadius borderRadius;
  final EdgeInsets padding;

  const GradientButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.gradient = AppColors.primaryGradient,
    this.boxShadow,
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
    this.padding = const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: borderRadius,
          boxShadow: boxShadow ?? AppShadows.primaryGlow,
        ),
        padding: padding,
        child: child,
      ),
    );
  }
}

/// Glass-morphic card with a subtle violet border shimmer.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final BorderRadius borderRadius;
  final Color? glowColor;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.borderRadius = AppRadius.lg,
    this.glowColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        color: AppColors.surfaceCard.withAlpha(200),
        border: Border.all(
          color: (glowColor ?? AppColors.violetHot).withAlpha(55),
          width: 1.2,
        ),
        boxShadow: AppShadows.card,
      ),
      padding: padding,
      child: child,
    );
  }
}

/// Neon call-action icon button (FAB-style).
class NeonIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final Gradient gradient;
  final double size;
  final List<BoxShadow>? glow;
  final Color? iconColor;

  const NeonIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.gradient = AppColors.primaryGradient,
    this.size = 56,
    this.glow,
    this.iconColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: gradient,
          boxShadow: glow ?? AppShadows.primaryGlow,
        ),
        child: Icon(icon, color: iconColor, size: size * 0.42),
      ),
    );
  }
}

/// Animated gradient ring (used for avatar aura / call indicator).
class AuraRing extends StatefulWidget {
  final Widget child;
  final double size;
  final Color color;

  const AuraRing({
    super.key,
    required this.child,
    required this.size,
    this.color = AppColors.violetHot,
  });

  @override
  State<AuraRing> createState() => _AuraRingState();
}

class _AuraRingState extends State<AuraRing> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
      ..repeat(reverse: true);
    _pulse = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (_, child) {
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: widget.color.withAlpha((90 * _pulse.value).toInt()),
                blurRadius: 20 + (10 * _pulse.value),
                spreadRadius: 2 * _pulse.value,
              ),
            ],
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

// ─────────────────────────────────────────────
//  App Entry
// ─────────────────────────────────────────────

class VideoCallApp extends StatelessWidget {
  const VideoCallApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VTalk',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      theme: _buildTheme(),
      home: const SplashScreen(),
    );
  }

  ThemeData _buildTheme() {
    const colorScheme = ColorScheme.dark(
      primary: AppColors.violetHot,
      secondary: AppColors.magentaBlaze,
      tertiary: AppColors.cyanArc,
      surface: AppColors.surface,
      surfaceContainer: AppColors.surfaceHigh,
      error: AppColors.error,
      onPrimary: AppColors.onPrimary,
      onSecondary: AppColors.onPrimary,
      onSurface: AppColors.onSurface,
      onError: AppColors.onPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.background,
      fontFamily: 'DM Sans',

      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: AppColors.onSurface),
        titleTextStyle: AppTypography.displayM,
      ),

      // Elevated buttons use the gradient wrapper (GradientButton) in practice.
      // This fallback makes raw ElevatedButton consistent.
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: AppColors.violetHot,
          foregroundColor: AppColors.onPrimary,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.pill),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          textStyle: AppTypography.labelL,
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.violetHot,
          side: const BorderSide(color: AppColors.violetHot, width: 1.5),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.pill),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          textStyle: AppTypography.labelL,
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.violetHot,
          textStyle: AppTypography.labelL,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: AppColors.violetHot.withAlpha(45), width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: AppColors.violetHot.withAlpha(45), width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.violetHot, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        hintStyle: AppTypography.bodyM.copyWith(color: AppColors.onSurfaceDim),
        labelStyle: AppTypography.bodyM.copyWith(color: AppColors.onSurfaceDim),
        prefixIconColor: AppColors.onSurfaceDim,
        suffixIconColor: AppColors.onSurfaceDim,
      ),

      cardTheme: CardThemeData(
        color: AppColors.surfaceCard,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.lg),
        margin: EdgeInsets.zero,
      ),

      iconTheme: const IconThemeData(color: AppColors.onSurface, size: 24),

      dividerTheme: DividerThemeData(
        color: AppColors.violetHot.withAlpha(30),
        thickness: 1,
        space: 1,
      ),

      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.surface,
        selectedItemColor: AppColors.violetHot,
        unselectedItemColor: AppColors.onSurfaceDim,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),

      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.surfaceHigh,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.xl),
        titleTextStyle: AppTypography.displayM,
        contentTextStyle: AppTypography.bodyM,
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceCard,
        contentTextStyle: AppTypography.bodyM,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
        behavior: SnackBarBehavior.floating,
        actionTextColor: AppColors.violetHot,
      ),

      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surfaceCard,
        selectedColor: AppColors.violetHot.withAlpha(60),
        labelStyle: AppTypography.bodyS.copyWith(color: AppColors.onSurface),
        side: BorderSide(color: AppColors.violetHot.withAlpha(55)),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.pill),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? AppColors.violetHot : AppColors.onSurfaceDim),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? AppColors.violetHot.withAlpha(60)
                : AppColors.surfaceCard),
      ),

      sliderTheme: SliderThemeData(
        activeTrackColor: AppColors.violetHot,
        inactiveTrackColor: AppColors.violetHot.withAlpha(40),
        thumbColor: AppColors.violetHot,
        overlayColor: AppColors.violetHot.withAlpha(30),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
        trackHeight: 3,
      ),

      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.violetHot,
        linearTrackColor: AppColors.surfaceCard,
        circularTrackColor: AppColors.surfaceCard,
      ),

      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.violetHot,
        selectionColor: AppColors.violetHot.withAlpha(60),
        selectionHandleColor: AppColors.violetHot,
      ),

      textTheme: const TextTheme(
        displayLarge:  AppTypography.displayXL,
        displayMedium: AppTypography.displayL,
        displaySmall:  AppTypography.displayM,
        headlineLarge: AppTypography.displayM,
        headlineMedium: TextStyle(
          fontFamily: 'Syne', fontWeight: FontWeight.w700,
          fontSize: 20, color: AppColors.onPrimary, letterSpacing: -0.3,
        ),
        titleLarge:  AppTypography.labelL,
        titleMedium: AppTypography.labelM,
        bodyLarge:   AppTypography.bodyL,
        bodyMedium:  AppTypography.bodyM,
        bodySmall:   AppTypography.bodyS,
        labelLarge:  AppTypography.labelL,
        labelMedium: AppTypography.labelM,
      ),

      extensions: const <ThemeExtension<dynamic>>[
        VTalkThemeExtension(
          primaryGradient:     AppColors.primaryGradient,
          cyanVioletGradient:  AppColors.cyanVioletGradient,
          backgroundGradient:  AppColors.backgroundGradient,
          auraSplash:          AppColors.auraSplash,
          successColor:        AppColors.success,
          amberGlow:           AppColors.amberGlow,
          cyanArc:             AppColors.cyanArc,
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
//  Theme Extension (typed access to extras)
// ─────────────────────────────────────────────

@immutable
class VTalkThemeExtension extends ThemeExtension<VTalkThemeExtension> {
  final Gradient primaryGradient;
  final Gradient cyanVioletGradient;
  final Gradient backgroundGradient;
  final Gradient auraSplash;
  final Color successColor;
  final Color amberGlow;
  final Color cyanArc;

  const VTalkThemeExtension({
    required this.primaryGradient,
    required this.cyanVioletGradient,
    required this.backgroundGradient,
    required this.auraSplash,
    required this.successColor,
    required this.amberGlow,
    required this.cyanArc,
  });

  @override
  VTalkThemeExtension copyWith({
    Gradient? primaryGradient,
    Gradient? cyanVioletGradient,
    Gradient? backgroundGradient,
    Gradient? auraSplash,
    Color? successColor,
    Color? amberGlow,
    Color? cyanArc,
  }) {
    return VTalkThemeExtension(
      primaryGradient:    primaryGradient    ?? this.primaryGradient,
      cyanVioletGradient: cyanVioletGradient ?? this.cyanVioletGradient,
      backgroundGradient: backgroundGradient ?? this.backgroundGradient,
      auraSplash:         auraSplash         ?? this.auraSplash,
      successColor:       successColor       ?? this.successColor,
      amberGlow:          amberGlow          ?? this.amberGlow,
      cyanArc:            cyanArc            ?? this.cyanArc,
    );
  }

  @override
  VTalkThemeExtension lerp(VTalkThemeExtension? other, double t) {
    if (other is! VTalkThemeExtension) return this;
    return VTalkThemeExtension(
      primaryGradient:    t < 0.5 ? primaryGradient    : other.primaryGradient,
      cyanVioletGradient: t < 0.5 ? cyanVioletGradient : other.cyanVioletGradient,
      backgroundGradient: t < 0.5 ? backgroundGradient : other.backgroundGradient,
      auraSplash:         t < 0.5 ? auraSplash         : other.auraSplash,
      successColor:       Color.lerp(successColor, other.successColor, t)!,
      amberGlow:          Color.lerp(amberGlow, other.amberGlow, t)!,
      cyanArc:            Color.lerp(cyanArc, other.cyanArc, t)!,
    );
  }
}

// ─────────────────────────────────────────────
//  Convenience extension on BuildContext
// ─────────────────────────────────────────────

extension AppThemeX on BuildContext {
  VTalkThemeExtension get appTheme =>
      Theme.of(this).extension<VTalkThemeExtension>()!;
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get textStyles => Theme.of(this).textTheme;
}