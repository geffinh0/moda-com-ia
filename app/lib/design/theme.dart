import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.forest, surface: AppColors.paper).copyWith(
    primary: AppColors.forest,
    onPrimary: AppColors.paper,
    secondary: AppColors.clayDeep,
    surface: AppColors.paper,
    onSurface: AppColors.charcoal,
    onSurfaceVariant: AppColors.muted,
    outline: AppColors.outline,
    outlineVariant: AppColors.border,
    error: AppColors.error,
    secondaryContainer: AppColors.sageTint,
    onSecondaryContainer: AppColors.deepForest,
  );
  const shape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radii.md));
  final text = TextTheme(
    displayLarge: display(44),
    displayMedium: display(36),
    displaySmall: display(30),
    headlineMedium: display(26),
    headlineSmall: display(22),
    titleLarge: ui(19, weight: FontWeight.w600, color: AppColors.charcoal),
    titleMedium: ui(16, weight: FontWeight.w600, color: AppColors.charcoal),
    titleSmall: ui(14, weight: FontWeight.w600, color: AppColors.charcoal),
    bodyLarge: ui(16, color: AppColors.charcoal, height: 1.45),
    bodyMedium: ui(15, color: AppColors.charcoal, height: 1.45),
    bodySmall: ui(13, color: AppColors.muted, height: 1.4),
    labelLarge: ui(15, weight: FontWeight.w600),
    labelMedium: ui(13, weight: FontWeight.w600, color: AppColors.muted, letter: 0.2),
    labelSmall: ui(12, weight: FontWeight.w600, color: AppColors.muted, letter: 0.6),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.ivory,
    fontFamily: Fonts.ui,
    textTheme: text,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    splashFactory: InkSparkle.constantTurbulenceSeedSplashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.ivory,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.charcoal,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: display(26),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.forest,
        foregroundColor: AppColors.paper,
        minimumSize: const Size(minTouch, 52),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: shape,
        textStyle: ui(15, weight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.forest,
        minimumSize: const Size(minTouch, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        side: const BorderSide(color: AppColors.outline),
        shape: shape,
        textStyle: ui(15, weight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.forest,
        minimumSize: const Size(minTouch, minTouch),
        textStyle: ui(15, weight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.paper,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      labelStyle: ui(15, color: AppColors.muted),
      floatingLabelStyle: ui(14, color: AppColors.forest, weight: FontWeight.w600),
      helperStyle: ui(13, color: AppColors.muted),
      errorStyle: ui(13, color: AppColors.error),
      border: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radii.md),
        borderSide: BorderSide(color: AppColors.outline),
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radii.md),
        borderSide: BorderSide(color: AppColors.outline),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radii.md),
        borderSide: BorderSide(color: AppColors.forest, width: 2),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radii.md),
        borderSide: BorderSide(color: AppColors.error),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.paper,
      selectedColor: AppColors.sageTint,
      checkmarkColor: AppColors.deepForest,
      side: const BorderSide(color: AppColors.outline),
      shape: const StadiumBorder(),
      labelStyle: ui(14, weight: FontWeight.w500, color: AppColors.charcoal),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.paper,
      indicatorColor: AppColors.sageTint,
      surfaceTintColor: Colors.transparent,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => ui(
          11.5,
          letter: -0.1,
          weight: FontWeight.w500, // same weight: bold "Guarda-roupa" wraps at 390px
          color: s.contains(WidgetState.selected) ? AppColors.deepForest : AppColors.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(size: 22, color: s.contains(WidgetState.selected) ? AppColors.deepForest : AppColors.muted),
      ),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 1, space: 1),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.paper,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radii.lg)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.paper,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radii.lg)),
      titleTextStyle: display(24),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.deepForest,
      contentTextStyle: ui(14, color: AppColors.paper),
      behavior: SnackBarBehavior.floating,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radii.md)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.forest),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: AppColors.sageTint,
        selectedForegroundColor: AppColors.deepForest,
        side: const BorderSide(color: AppColors.outline),
        minimumSize: const Size(minTouch, minTouch),
      ),
    ),
  );
}
