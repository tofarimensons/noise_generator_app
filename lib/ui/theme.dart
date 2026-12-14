import 'package:flutter/material.dart';

const goldenBrown = Color(0xFF996515);

/// Golden brown Material 3 theme with every elevation and shadow removed.
ThemeData flatTheme(Brightness brightness) {
  // Fidelity keeps the primary colour close to the seed instead of muting it.
  final scheme = ColorScheme.fromSeed(
    seedColor: goldenBrown,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    shadowColor: Colors.transparent,
    appBarTheme: const AppBarTheme(elevation: 0, scrolledUnderElevation: 0),
    navigationBarTheme: NavigationBarThemeData(
      elevation: 0,
      backgroundColor: scheme.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.primaryContainer,
      height: 64,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
    ),
    chipTheme: const ChipThemeData(elevation: 0, pressElevation: 0),
    dialogTheme: const DialogThemeData(elevation: 0),
    bottomSheetTheme: const BottomSheetThemeData(elevation: 0, modalElevation: 0),
    snackBarTheme: const SnackBarThemeData(elevation: 0, behavior: SnackBarBehavior.floating),
    dividerTheme: DividerThemeData(space: 1, thickness: 1, color: scheme.outlineVariant),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    listTileTheme: ListTileThemeData(selectedTileColor: scheme.primaryContainer.withValues(alpha: 0.5)),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(scheme.primary.withValues(alpha: 0.6)),
      thickness: const WidgetStatePropertyAll(6),
      radius: const Radius.circular(3),
    ),
  );
}
