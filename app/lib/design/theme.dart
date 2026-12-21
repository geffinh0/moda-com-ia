import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: Couture.green, brightness: Brightness.dark, surface: AppColors.surface).copyWith(
    primary: AppColors.accent,
    onPrimary: AppColors.onAccent,
    secondary: AppColors.terraText,
    surface: AppColors.surface,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.inkMuted,
    outline: AppColors.outline,
    outlineVariant: AppColors.line,
    error: AppColors.error,
    secondaryContainer: AppColors.raised,
    onSecondaryContainer: AppColors.ink,
    surfaceContainerHighest: AppColors.raised,
    surfaceContainerHigh: AppColors.surface,
    surfaceContainer: AppColors.surface,
    surfaceContainerLow: AppColors.ground,
  );
  const shape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radii.md));
  final text = TextTheme(
    displayLarge: display(44),
    displayMedium: display(36),
    displaySmall: display(30),
    headlineMedium: display(26),
    headlineSmall: display(22),
    titleLarge: ui(19, weight: FontWeight.w600, color: AppColors.ink),
    titleMedium: ui(16, weight: FontWeight.w600, color: AppColors.ink),
    titleSmall: ui(14, weight: FontWeight.w600, color: AppColors.ink),
    bodyLarge: ui(16, color: AppColors.ink, height: 1.45),
    bodyMedium: ui(15, color: AppColors.ink, height: 1.45),
    bodySmall: ui(13, color: AppColors.inkMuted, height: 1.4),
    labelLarge: ui(15, weight: FontWeight.w600),
    labelMedium: ui(13, weight: FontWeight.w600, color: AppColors.inkMuted, letter: 0.2),
    labelSmall: ui(12, weight: FontWeight.w600, color: AppColors.inkMuted, letter: 0.6),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.ground,
    fontFamily: Fonts.ui,
    textTheme: text,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    splashFactory: InkSparkle.constantTurbulenceSeedSplashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.ground,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.ink,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: display(26),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.ink,
        foregroundColor: AppColors.onAccent,
        disabledBackgroundColor: AppColors.line,
        disabledForegroundColor: AppColors.inkMuted,
        minimumSize: const Size(minTouch, 52),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: shape,
        textStyle: ui(15, weight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.accent,
        minimumSize: const Size(minTouch, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        side: const BorderSide(color: AppColors.outline),
        shape: shape,
        textStyle: ui(15, weight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.accent,
        minimumSize: const Size(minTouch, minTouch),
        textStyle: ui(15, weight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      labelStyle: ui(15, color: AppColors.inkMuted),
      floatingLabelStyle: ui(14, color: AppColors.accent, weight: FontWeight.w600),
      helperStyle: ui(13, color: AppColors.inkMuted),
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
        borderSide: BorderSide(color: AppColors.accent, width: 2),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radii.md),
        borderSide: BorderSide(color: AppColors.error),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.raised,
      checkmarkColor: AppColors.accent,
      side: const BorderSide(color: AppColors.outline),
      shape: const StadiumBorder(),
      labelStyle: ui(14, weight: FontWeight.w500, color: AppColors.ink),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.raised,
      surfaceTintColor: Colors.transparent,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => ui(
          11.5,
          letter: -0.1,
          weight: FontWeight.w500, // same weight: bold "Guarda-roupa" wraps at 390px
          color: s.contains(WidgetState.selected) ? AppColors.ink : AppColors.inkMuted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(size: 22, color: s.contains(WidgetState.selected) ? AppColors.accent : AppColors.inkMuted),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: const BoxDecoration(color: AppColors.raised, borderRadius: BorderRadius.all(Radii.md)),
      textStyle: ui(13, color: AppColors.ink),
    ),
    listTileTheme: const ListTileThemeData(iconColor: AppColors.accent, textColor: AppColors.ink),
    dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1, space: 1),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radii.lg)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radii.lg)),
      titleTextStyle: display(24),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.raised,
      contentTextStyle: ui(14, color: AppColors.ink),
      actionTextColor: AppColors.accent,
      behavior: SnackBarBehavior.floating,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radii.md)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.accent),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: AppColors.raised,
        selectedForegroundColor: AppColors.ink,
        side: const BorderSide(color: AppColors.outline),
        minimumSize: const Size(minTouch, minTouch),
      ),
    ),
  );
}
