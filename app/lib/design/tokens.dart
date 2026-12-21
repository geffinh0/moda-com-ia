import 'package:material_ui/material_ui.dart';

/// Digital Couture palette (raw values). Screens use the semantic [AppColors]
/// below; reach for [Couture] only for materials and composition (the cutting
/// table, the rail, brass marks). Contrast results: docs/design/DESIGN_SYSTEM.md.
abstract final class Couture {
  static const obsidian = Color(0xFF171916);
  static const deepForest = Color(0xFF183B30);
  static const green = Color(0xFF285644);
  static const bone = Color(0xFFF1EBDD);
  static const chalk = Color(0xFFFBF9F4);
  static const stone = Color(0xFFD8D1C4);
  static const taupe = Color(0xFF8B8175); // decorative only
  static const brass = Color(0xFFA88758); // marks, lines; text only on obsidian (5.28:1)
  static const terracotta = Color(0xFFA65F48); // decorative
  static const darkSurface = Color(0xFF20231F);
  static const walnut = Color(0xFF3A2A1E); // cutting table base under the wood texture
}

/// Semantic colours for a dark app. Every text pair is ≥ 4.5:1, every
/// control border ≥ 3:1 (measured; see DESIGN_SYSTEM.md).
abstract final class AppColors {
  static const ground = Couture.obsidian; // app background
  static const surface = Couture.darkSurface; // panels, sheets, inputs
  static const raised = Couture.deepForest; // selected / emphasised surface
  static const ink = Couture.bone; // body text: 13.4:1 on surface
  static const inkStrong = Couture.chalk; // display figures
  static const inkMuted = Color(0xFFB0A89B); // secondary text: 6.75:1 on surface, 5.23:1 on raised
  static const accent = Color(0xFFBFA06F); // brass for text/icons: 6.41:1 on surface, 4.96:1 on raised
  static const onAccent = Couture.obsidian; // on accent/ink fills: 7.14:1 / 14.9:1
  static const terraText = Color(0xFFD08E72); // accent text: 5.90:1 on surface
  static const terraTint = Color(0xFF2E2420);
  static const line = Color(0xFF34372F); // dividers (decorative)
  static const outline = Color(0xFF857E72); // control borders: 3.95:1 on surface
  static const success = Color(0xFF8FC4A3);
  static const warning = Color(0xFFD9B26A);
  static const warningTint = Color(0xFF332B1C);
  static const error = Color(0xFFE59484);
  static const errorTint = Color(0xFF3A2320);
}

abstract final class Space {
  static const xs = 4.0, sm = 8.0, md = 12.0, lg = 16.0, xl = 24.0, xxl = 32.0, xxxl = 48.0;
  static const screen = EdgeInsets.symmetric(horizontal: 20);
}

abstract final class Radii {
  static const sm = Radius.circular(2); // tailoring: near-square
  static const md = Radius.circular(4);
  static const lg = Radius.circular(10);
  static const pill = Radius.circular(999); // chips only
}

/// quick = feedback, settle = a piece moving into place, stage = one
/// orchestrated moment per screen. All collapse with "reduce motion".
abstract final class Motion {
  static const fast = Duration(milliseconds: 160);
  static const base = Duration(milliseconds: 220);
  static const settle = Duration(milliseconds: 320);
  static const stage = Duration(milliseconds: 560);
  static Duration of(BuildContext c, Duration d) => MediaQuery.of(c).disableAnimations ? Duration.zero : d;
  static bool reduced(BuildContext c) => MediaQuery.of(c).disableAnimations;
}

const minTouch = 48.0; // Android 48 dp ≥ iOS 44 pt ≥ WCAG 2.5.8 (24 px)

abstract final class Fonts {
  static const display = 'BodoniModa';
  static const ui = 'Manrope';
}

/// UI text. Manrope is variable: set both fontWeight and the wght axis.
TextStyle ui(double size, {FontWeight weight = FontWeight.w400, Color? color, double? height, double? letter, bool tabular = false}) =>
    TextStyle(
      fontFamily: Fonts.ui,
      fontSize: size,
      fontWeight: weight,
      fontVariations: [FontVariation('wght', weight.value.toDouble())],
      color: color,
      height: height,
      letterSpacing: letter,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    );

/// Display text only (look names, the date, one headline per screen).
///
/// Bodoni Moda has an optical-size axis, but above opsz ≈ 20 its horizontal
/// bars become hairlines that vanish on screen: hyphen, en/em dash, minus,
/// plus and equals disappear ("Guarda-roupa" reads "Guarda roupa"). So the
/// axis is capped at 18 by default; pass [highContrast] only for fixed text
/// known to contain none of those signs (a day numeral, a month name).
TextStyle display(double size, {Color? color, bool italic = false, double height = 1.05, FontWeight weight = FontWeight.w400, bool highContrast = false}) =>
    TextStyle(
      fontFamily: Fonts.display,
      fontSize: size,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      fontWeight: weight,
      fontVariations: [
        FontVariation('wght', weight.value.toDouble()),
        FontVariation('opsz', highContrast ? size.clamp(6, 96).toDouble() : size.clamp(6, 18).toDouble()),
      ],
      color: color ?? AppColors.ink,
      height: height,
      letterSpacing: size > 40 ? -size * 0.02 : 0,
    );

Color hexColor(String hex) => Color(int.parse('FF${hex.replaceAll('#', '')}', radix: 16));
