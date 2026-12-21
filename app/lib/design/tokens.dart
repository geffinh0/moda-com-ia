import 'package:material_ui/material_ui.dart';

/// Design tokens — see docs/DESIGN_SYSTEM.md for contrast results.
/// Text colors were adjusted from the brief after WCAG checks:
///   muted #777B72 on ivory = 3.87:1 (fails) -> #646960 = 5.04:1
///   clay  #B9795B on ivory = 3.16:1 (fails as text) -> clayDeep #9A5A3E = 4.81:1 (clay stays decorative)
abstract final class AppColors {
  static const forest = Color(0xFF244B3B); // primary actions — 8.76:1 on ivory
  static const deepForest = Color(0xFF18372C);
  static const sage = Color(0xFFA8B7A0); // decorative surfaces only
  static const sageTint = Color(0xFFE3EADF);
  static const ivory = Color(0xFFF6F2E9); // app background
  static const paper = Color(0xFFFFFEFA); // content surfaces
  static const charcoal = Color(0xFF252923); // body text — 13.2:1 on ivory
  static const muted = Color(0xFF646960); // secondary text — 5.04:1 on ivory
  static const clay = Color(0xFFB9795B); // decorative accent
  static const clayDeep = Color(0xFF9A5A3E); // accent text — 4.81:1 on ivory
  static const clayTint = Color(0xFFF3E4DA);
  static const border = Color(0xFFE5E0D6); // dividers (decorative)
  static const outline = Color(0xFF8A8F84); // input/control borders — 3.28:1 (non-text ≥ 3:1)
  static const success = Color(0xFF1E6B47); // 6.40:1 on paper
  static const warning = Color(0xFF8A5A00); // 5.87:1
  static const warningTint = Color(0xFFFBF0D9);
  static const error = Color(0xFFB3261E); // 6.48:1
  static const errorTint = Color(0xFFF9E3E1);
}

abstract final class Space {
  static const xs = 4.0, sm = 8.0, md = 12.0, lg = 16.0, xl = 24.0, xxl = 32.0, xxxl = 48.0;
  static const screen = EdgeInsets.symmetric(horizontal: 20);
}

abstract final class Radii {
  static const sm = Radius.circular(6); // garment images: editorial, nearly square
  static const md = Radius.circular(12); // buttons, inputs, sheets
  static const lg = Radius.circular(20); // hero surfaces
  static const pill = Radius.circular(999); // chips only
}

abstract final class Motion {
  static const fast = Duration(milliseconds: 150);
  static const base = Duration(milliseconds: 220);
  static Duration of(BuildContext c, Duration d) => MediaQuery.of(c).disableAnimations ? Duration.zero : d;
}

const minTouch = 48.0; // Android 48 dp ≥ iOS 44 pt ≥ WCAG 2.5.8 (24 px)

abstract final class Fonts {
  static const display = 'InstrumentSerif';
  static const ui = 'DMSans';
}

/// DM Sans ships as a variable font: set both fontWeight and the wght axis.
TextStyle ui(double size, {FontWeight weight = FontWeight.w400, Color? color, double? height, double? letter}) => TextStyle(
  fontFamily: Fonts.ui,
  fontSize: size,
  fontWeight: weight,
  fontVariations: [FontVariation('wght', weight.value.toDouble())],
  color: color,
  height: height,
  letterSpacing: letter,
);

TextStyle display(double size, {Color? color, bool italic = false, double height = 1.05}) => TextStyle(
  fontFamily: Fonts.display,
  fontSize: size,
  fontStyle: italic ? FontStyle.italic : FontStyle.normal,
  color: color ?? AppColors.charcoal,
  height: height,
  letterSpacing: -0.3,
);

Color hexColor(String hex) => Color(int.parse('FF${hex.replaceAll('#', '')}', radix: 16));
