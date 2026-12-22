import 'package:flutter/material.dart';

const musicFont = 'FluteLabMusic';

final lightTheme = _build(
  const ColorScheme.light(
    primary: Color(0xFF1B66AB),
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFDCEDFA),
    onPrimaryContainer: Color(0xFF0E3F6C),
    secondary: Color(0xFF17704A),
    secondaryContainer: Color(0xFFDCEDFA),
    onSecondaryContainer: Color(0xFF0E3F6C),
    tertiary: Color(0xFF8A5200),
    error: Color(0xFFB52A35),
    surface: Colors.white,
    onSurface: Color(0xFF0F1B2D),
    onSurfaceVariant: Color(0xFF465870),
    outline: Color(0xFF6C8299),
    outlineVariant: Color(0xFFCFE0EC),
  ),
  const Color(0xFFF1F7FC),
);

final darkTheme = _build(
  const ColorScheme.dark(
    primary: Color(0xFF8CBBFF),
    onPrimary: Color(0xFF0A1B33),
    primaryContainer: Color(0xFF22355A),
    onPrimaryContainer: Color(0xFFD9E8FF),
    secondary: Color(0xFF6FD6A0),
    secondaryContainer: Color(0xFF22355A),
    onSecondaryContainer: Color(0xFFD9E8FF),
    tertiary: Color(0xFFF2C063),
    error: Color(0xFFFF8F94),
    surface: Color(0xFF181B2C),
    onSurface: Color(0xFFF2F5FF),
    onSurfaceVariant: Color(0xFFABB4CF),
    outline: Color(0xFF6B7594),
    outlineVariant: Color(0xFF2C3250),
  ),
  const Color(0xFF0E0E1A),
);

extension StatusColors on ColorScheme {
  Color get good => secondary;
  Color get caution => tertiary;
  Color get bad => error;

  /// One color for each beat of a measure, up to six.
  List<Color> get beats => brightness == Brightness.dark
      ? const [
          Color(0xFFFF8F94), Color(0xFF8CBBFF), Color(0xFFF2C063), //
          Color(0xFF6FD6A0), Color(0xFFD3A4FF), Color(0xFF6FD8E8),
        ]
      : const [
          Color(0xFFB52A35), Color(0xFF1B66AB), Color(0xFF8A5200), //
          Color(0xFF17704A), Color(0xFF7A3DB8), Color(0xFF006B7D),
        ];
}

ThemeData _build(ColorScheme colors, Color background) {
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
