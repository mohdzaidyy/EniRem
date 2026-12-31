import 'package:flutter/material.dart';

/// Design tokens and ThemeData for EniRem (spec: 05-ui-design.md).
abstract final class EniRemColors {
  static const Color bg = Color(0xFFF7F2EC);
  static const Color surface = Color(0xFFFFFDFA);
  static const Color ink = Color(0xFF232323);
  static const Color inkMuted = Color(0xFF55504B);
  static const Color primary = Color(0xFFA8420F);
  static const Color primaryPressed = Color(0xFF8C360B);
  static const Color primarySoft = Color(0xFFF8EBE1);

  /// Decoration and highlights only — never use for text.
  static const Color apricot = Color(0xFFF6B275);
  static const Color apricotSoft = Color(0xFFFCE6D0);

  static const Color line = Color(0xFFD8CFC5);
  static const Color control = Color(0xFF857B70);

  static const Color success = Color(0xFF2E6B3A);
  static const Color successBg = Color(0xFFEAF3EC);

  static const Color warning = Color(0xFF8A5300);
  static const Color warningBg = Color(0xFFF8EFE0);

  static const Color danger = Color(0xFFB3261E);
  static const Color dangerBg = Color(0xFFFAEAE8);

  static const Color neutralBg = Color(0xFFEEE8E0);
  static const Color onDark = Color(0xFFFFFDFA);
  static const Color onDarkMuted = Color(0xFFD8CFC5);

  static const Color shadow = Color(0x14232323);
}

/// 8-point spacing and layout constants.
abstract final class EniRemSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  static const double screenPadding = 16;
  static const double maxContentWidth = 640;
  static const double minTouchTarget = 48;
  static const double buttonHeight = 52;
}

/// Corner radius tokens.
abstract final class EniRemRadii {
  static const double card = 20;
  static const double input = 14;
  static const double pill = 999;

  static final BorderRadius cardBorder = BorderRadius.circular(card);
  static final BorderRadius inputBorder = BorderRadius.circular(input);
  static final BorderRadius pillBorder = BorderRadius.circular(pill);
}

/// Motion timing helpers that respect the system reduced-motion setting.
abstract final class EniRemMotion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 250);
  static const Curve curve = Curves.easeOutCubic;

  static Duration resolve(BuildContext context, Duration base) {
    final bool reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return reduce ? Duration.zero : base;
  }
}

/// Typography tokens using bundled Inter. No size below 14.
abstract final class EniRemTypography {
  static const String fontFamily = 'Inter';

  static const TextStyle screenTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 26,
    fontWeight: FontWeight.w700,
    height: 1.25,
    color: EniRemColors.ink,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: EniRemColors.ink,
  );

  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 17,
    fontWeight: FontWeight.w400,
    height: 1.4,
    color: EniRemColors.ink,
  );

  static const TextStyle bodyStrong = TextStyle(
    fontFamily: fontFamily,
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.4,
    color: EniRemColors.ink,
  );

  static const TextStyle secondary = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.4,
    color: EniRemColors.inkMuted,
  );

  static const TextStyle secondaryStrong = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.4,
    color: EniRemColors.ink,
  );

  static const TextStyle label = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: EniRemColors.ink,
  );

  static const TextStyle chip = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.25,
    color: EniRemColors.ink,
  );

  static const TextStyle money = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    fontWeight: FontWeight.w600,
    height: 1.2,
    color: EniRemColors.ink,
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );

  static const TextStyle measurement = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    fontWeight: FontWeight.w600,
    height: 1.2,
    color: EniRemColors.ink,
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );
}

/// Single soft elevation shadow used by cards.
const List<BoxShadow> kEniRemCardShadow = <BoxShadow>[
  BoxShadow(
    color: EniRemColors.shadow,
    blurRadius: 16,
    offset: Offset(0, 6),
  ),
];

/// Light-only Material 3 theme for EniRem version 1.
ThemeData buildEniRemTheme() {
  const ColorScheme colorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: EniRemColors.primary,
    onPrimary: Colors.white,
    primaryContainer: EniRemColors.primarySoft,
    onPrimaryContainer: EniRemColors.primary,
    secondary: EniRemColors.ink,
    onSecondary: EniRemColors.onDark,
    secondaryContainer: EniRemColors.neutralBg,
    onSecondaryContainer: EniRemColors.ink,
    tertiary: EniRemColors.warning,
    onTertiary: Colors.white,
    error: EniRemColors.danger,
    onError: Colors.white,
    errorContainer: EniRemColors.dangerBg,
    onErrorContainer: EniRemColors.danger,
    surface: EniRemColors.surface,
    onSurface: EniRemColors.ink,
    onSurfaceVariant: EniRemColors.inkMuted,
    outline: EniRemColors.control,
    outlineVariant: EniRemColors.line,
    shadow: EniRemColors.shadow,
    scrim: Color(0x66232323),
    inverseSurface: EniRemColors.ink,
    onInverseSurface: EniRemColors.onDark,
    inversePrimary: EniRemColors.apricot,
  );

  const TextTheme textTheme = TextTheme(
    headlineMedium: EniRemTypography.screenTitle,
    titleLarge: EniRemTypography.sectionTitle,
    titleMedium: EniRemTypography.bodyStrong,
    bodyLarge: EniRemTypography.body,
    bodyMedium: EniRemTypography.secondary,
    bodySmall: EniRemTypography.chip,
    labelLarge: EniRemTypography.bodyStrong,
    labelMedium: EniRemTypography.label,
    labelSmall: EniRemTypography.chip,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: colorScheme,
    fontFamily: EniRemTypography.fontFamily,
    scaffoldBackgroundColor: EniRemColors.bg,
    textTheme: textTheme,
    dividerColor: EniRemColors.line,
    dividerTheme: const DividerThemeData(
      color: EniRemColors.line,
      thickness: 1,
      space: 1,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: EniRemColors.bg,
      foregroundColor: EniRemColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: EniRemTypography.screenTitle,
    ),
    cardTheme: CardThemeData(
      color: EniRemColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: EniRemRadii.cardBorder,
        side: const BorderSide(color: EniRemColors.line),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: EniRemColors.surface,
      contentTextStyle: EniRemTypography.body,
      shape: RoundedRectangleBorder(
        borderRadius: EniRemRadii.cardBorder,
        side: const BorderSide(color: EniRemColors.line),
      ),
    ),
    materialTapTargetSize: MaterialTapTargetSize.padded,
  );
}
