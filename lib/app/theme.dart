import 'package:flutter/material.dart';

const musicFont = 'FluteLabMusic';

final lightTheme = buildTheme(
  const ColorScheme.light(
    primary: Color(0xFF16A34A),
    onPrimary: Colors.black,
    primaryContainer: Color(0xFFDCFCE7),
    onPrimaryContainer: Color(0xFF14532D),
    secondary: Color(0xFF15803D),
    secondaryContainer: Color(0xFFDCFCE7),
    onSecondaryContainer: Color(0xFF14532D),
    tertiary: Color(0xFFA16207),
    error: Color(0xFFB91C1C),
    surface: Colors.white,
    onSurface: Color(0xFF111827),
    onSurfaceVariant: Color(0xFF4B5563),
    outline: Color(0xFF6B7280),
    outlineVariant: Color(0xFFE5E7EB),
  ),
  Colors.white,
);

final darkTheme = buildTheme(
  const ColorScheme.dark(
    primary: Color(0xFF8B5CF6),
    onPrimary: Colors.black,
    primaryContainer: Color(0xFF2E1F5E),
    onPrimaryContainer: Color(0xFFEDE9FE),
    secondary: Color(0xFF4ADE80),
    secondaryContainer: Color(0xFF2E1F5E),
    onSecondaryContainer: Color(0xFFEDE9FE),
    tertiary: Color(0xFFFBBF24),
    error: Color(0xFFF87171),
    surface: Color(0xFF232838),
    onSurface: Color(0xFFF4F4F5),
    onSurfaceVariant: Color(0xFFAEB4C6),
    outline: Color(0xFF7D8499),
    outlineVariant: Color(0xFF353B4E),
  ),
  Color(0xFF1A1E2B),
);

extension StatusColors on ColorScheme {
  Color get good => secondary;
  Color get caution => tertiary;
  Color get bad => error;

  /// One color for each beat of a measure, up to six. Light and dark
  /// colors alternate, so every click is a big change, even out of the corner
  /// of the eye.
  /// White or black, whichever is easier to read on [background].
  static Color textOn(Color background) {
    final l = background.computeLuminance();
    return 1.05 / (l + 0.05) >= (l + 0.05) / 0.05 ? Colors.white : Colors.black;
  }

  List<Color> get beats => const [
    Color(0xFFDC2626), Color(0xFFFACC15), Color(0xFF2563EB), //
    Color(0xFF4ADE80), Color(0xFF7C3AED), Color(0xFFFB923C),
  ];
}

ThemeData buildTheme(ColorScheme colors, Color background) {
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  const buttonText = TextStyle(
    fontFamily: 'Inter',
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );
  final base = ThemeData(
    colorScheme: colors,
    fontFamily: 'Inter',
    fontFamilyFallback: const [musicFont],
  );
  return base.copyWith(
    scaffoldBackgroundColor: background,
    splashFactory: NoSplash.splashFactory,
    hoverColor: colors.primary.withValues(alpha: 0.07),
    focusColor: colors.primary.withValues(alpha: 0.12),
    highlightColor: colors.primary.withValues(alpha: 0.1),
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: colors.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: base.textTheme.titleLarge!.copyWith(
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: colors.surface,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        elevation: 0,
        minimumSize: const Size(64, 52),
        shape: shape,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        elevation: 0,
        minimumSize: const Size(64, 52),
        foregroundColor: colors.primary,
        side: BorderSide(color: colors.outline),
        shape: shape,
        textStyle: buttonText,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        elevation: 0,
        shape: shape,
        side: BorderSide(color: colors.outline),
        foregroundColor: colors.onSurface,
        selectedBackgroundColor: colors.primaryContainer,
        selectedForegroundColor: colors.onPrimaryContainer,
      ),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: colors.primary,
      inactiveTrackColor: colors.outline,
      thumbColor: colors.primary,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant),
    chipTheme: ChipThemeData(
      elevation: 0,
      pressElevation: 0,
      showCheckmark: false,
      backgroundColor: colors.surface,
      selectedColor: colors.primary,
      side: BorderSide(color: colors.outline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      elevation: 0,
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: colors.primaryContainer,
    ),
    navigationRailTheme: NavigationRailThemeData(
      elevation: 0,
      backgroundColor: colors.surface,
      indicatorColor: colors.primaryContainer,
    ),
  );
}
