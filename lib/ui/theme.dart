import 'package:flutter/material.dart';

// Dark academia / steampunk: brown-black paper, dirty bronze fittings and
// golden-brown brass, with serif type.
const goldenBrown = Color(0xFF996515);
const brass = Color(0xFFC8973F);
const dirtyBronze = Color(0xFF7A5E3A);
const brownBlack = Color(0xFF14100C);
const parchment = Color(0xFFD9C7A2);

/// The app's only theme: dark, flat, square-ish, no elevations or shadows.
ThemeData darkAcademiaTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: goldenBrown,
    brightness: Brightness.dark,
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
  ).copyWith(
    primary: brass,
    onPrimary: brownBlack,
    primaryContainer: const Color(0xFF4A3412),
    onPrimaryContainer: const Color(0xFFF0D9A8),
    secondary: dirtyBronze,
    onSecondary: brownBlack,
    secondaryContainer: const Color(0xFF3A2C1C),
    onSecondaryContainer: parchment,
    surface: brownBlack,
    onSurface: parchment,
    onSurfaceVariant: const Color(0xFFA8916A),
    surfaceContainerLowest: const Color(0xFF0E0B08),
    surfaceContainerLow: const Color(0xFF1A1410),
    surfaceContainer: const Color(0xFF1F1812),
    surfaceContainerHigh: const Color(0xFF271E16),
    surfaceContainerHighest: const Color(0xFF30251A),
    outline: dirtyBronze,
    outlineVariant: const Color(0xFF3F3122),
    error: const Color(0xFFD9775A),
  );
  const corners = BorderRadius.all(Radius.circular(3));
  const square = RoundedRectangleBorder(borderRadius: corners);
  final base = ThemeData(brightness: Brightness.dark, fontFamily: 'serif');
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'serif',
    textTheme: base.textTheme.apply(bodyColor: parchment, displayColor: parchment),
    scaffoldBackgroundColor: brownBlack,
    canvasColor: scheme.surfaceContainer,
    shadowColor: Colors.transparent,
    appBarTheme: const AppBarTheme(elevation: 0, scrolledUnderElevation: 0),
    navigationBarTheme: NavigationBarThemeData(
      elevation: 0,
      backgroundColor: const Color(0xFF100C09),
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.primaryContainer,
      indicatorShape: square,
      height: 64,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? brass : scheme.onSurfaceVariant),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'serif',
          fontSize: 12,
          letterSpacing: 0.5,
          color: s.contains(WidgetState.selected) ? brass : scheme.onSurfaceVariant,
        ),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainer,
      shape: RoundedRectangleBorder(side: BorderSide(color: scheme.outlineVariant), borderRadius: corners),
    ),
    chipTheme: ChipThemeData(
      elevation: 0,
      pressElevation: 0,
      shape: square,
      side: BorderSide(color: scheme.outlineVariant),
      backgroundColor: Colors.transparent,
      selectedColor: scheme.primaryContainer,
      checkmarkColor: brass,
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: square)),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: square, side: const BorderSide(color: dirtyBronze)),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: square)),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        shape: square,
        side: const BorderSide(color: dirtyBronze),
        selectedBackgroundColor: scheme.primaryContainer,
        selectedForegroundColor: brass,
      ),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: brass,
      inactiveTrackColor: const Color(0xFF4F3D28),
      thumbColor: brass,
      overlayColor: brass.withValues(alpha: 0.12),
      trackHeight: 3,
      showValueIndicator: ShowValueIndicator.never,
    ),
    dialogTheme: DialogThemeData(
      elevation: 0,
      backgroundColor: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(side: const BorderSide(color: dirtyBronze), borderRadius: corners),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      elevation: 0,
      modalElevation: 0,
      backgroundColor: scheme.surfaceContainer,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(3))),
    ),
    snackBarTheme: SnackBarThemeData(
      elevation: 0,
      behavior: SnackBarBehavior.floating,
      shape: square,
      backgroundColor: scheme.surfaceContainerHighest,
      contentTextStyle: const TextStyle(fontFamily: 'serif', color: parchment),
    ),
    dividerTheme: const DividerThemeData(space: 1, thickness: 1, color: Color(0xFF3F3122)),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(borderRadius: corners)),
    listTileTheme: ListTileThemeData(selectedTileColor: scheme.primaryContainer.withValues(alpha: 0.5)),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(brass.withValues(alpha: 0.6)),
      thickness: const WidgetStatePropertyAll(6),
      radius: const Radius.circular(1),
    ),
  );
}
