import 'package:material_ui/material_ui.dart';

/// Digital Couture palette — base values from the art-direction spec, plus
/// two derived text tones where the base fails WCAG on the deep surfaces.
/// Contrast (WCAG 2.x) measured in docs/design/DESIGN_SYSTEM.md (Couture).
abstract final class Couture {
  static const obsidian = Color(0xFF171916);
  static const deepForest = Color(0xFF183B30);
  static const green = Color(0xFF285644);
  static const bone = Color(0xFFF1EBDD); // 14.9:1 on obsidian, 10.4:1 on deep forest
  static const chalk = Color(0xFFFBF9F4);
  static const stone = Color(0xFFD8D1C4); // secondary text on dark: 8.1:1 on deep forest
  static const taupe = Color(0xFF8B8175); // decorative / large text on obsidian only (4.6:1)
  static const brass = Color(0xFFA88758); // marks and hairlines; 3.7:1 on forest → not for small text
  static const brassText = Color(0xFFBFA06F); // derived: 5.0:1 on deep forest, 7.1:1 on obsidian
  static const terracotta = Color(0xFFA65F48); // "out of the look" / warnings on light (4.6:1 on chalk)
  static const terracottaText = Color(0xFFD08E72); // derived: 4.6:1 on deep forest
  static const darkSurface = Color(0xFF20231F);
}

abstract final class CoutureFonts {
  static const didone = 'BodoniModa';
  static const sans = 'Manrope';
  static const instrument = 'InstrumentSerif';
  static const cormorant = 'CormorantGaramond';
}

/// UI text. Manrope is variable: set the wght axis as well as fontWeight.
TextStyle sans(double size, {FontWeight weight = FontWeight.w500, Color? color, double? height, double? letter}) =>
    TextStyle(
      fontFamily: CoutureFonts.sans,
      fontSize: size,
      fontWeight: weight,
      fontVariations: [FontVariation('wght', weight.value.toDouble())],
      color: color,
      height: height,
      letterSpacing: letter,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

/// Display text only (look names, a date, one headline). Bodoni Moda has an
/// optical-size axis: large sizes get the high-contrast cut automatically.
TextStyle didone(double size,
        {Color? color, bool italic = false, FontWeight weight = FontWeight.w400, double height = 0.95, String? family}) =>
    TextStyle(
      fontFamily: family ?? CoutureFonts.didone,
      fontSize: size,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      fontWeight: weight,
      fontVariations: [
        FontVariation('wght', weight.value.toDouble()),
        if ((family ?? CoutureFonts.didone) == CoutureFonts.didone) FontVariation('opsz', size.clamp(6, 96).toDouble()),
      ],
      color: color,
      height: height,
      letterSpacing: size > 40 ? -size * 0.02 : 0,
    );

/// Motion tokens: quick = feedback, settle = a piece moving into place,
/// stage = one orchestrated moment per screen.
abstract final class CoutureMotion {
  static const quick = Duration(milliseconds: 160);
  static const settle = Duration(milliseconds: 320);
  static const stage = Duration(milliseconds: 560);
  static const enter = Curves.easeOutCubic;
  static const exit = Curves.easeInCubic;

  static bool reduced(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// Duration honouring reduced motion (cross-fades collapse to ~0).
  static Duration of(BuildContext context, Duration d) => reduced(context) ? Duration.zero : d;
}

const coutureMinTouch = 48.0;
