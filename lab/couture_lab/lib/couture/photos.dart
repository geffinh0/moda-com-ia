import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Real photographs and fabric scans, decoded once at start-up so Canvas
/// code (flat lays, shader samplers) can draw them synchronously.
/// Sources and licences: assets/CREDITS.md.
abstract final class PhotoBank {
  static const garments = ['camisa', 'blazer', 'alfaiataria', 'jeans', 'trico', 'vestido', 'mocassim', 'tenis', 'bolsa', 'cabide'];
  static const textures = ['black_walnut_veneer_01', 'poly_wool_herringbone', 'denim_fabric', 'rough_linen'];

  static final _images = <String, ui.Image>{};
  static Future<void>? _loading;

  static ui.Image? photo(String name) => _images['photos/$name'];
  static ui.Image? texture(String name) => _images['textures/$name'];

  /// Decodes every asset; failures are logged and the caller falls back to
  /// the vector drawing / flat colour. Safe to call more than once.
  static Future<void> loadAll() => _loading ??= _load();

  static Future<void> _load() async {
    final paths = [for (final g in garments) 'photos/$g', for (final t in textures) 'textures/$t'];
    await Future.wait(paths.map((p) async {
      try {
        final data = await rootBundle.load('assets/$p.webp');
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        _images[p] = (await codec.getNextFrame()).image;
        codec.dispose();
      } catch (e) {
        debugPrint('PhotoBank: $p indisponível ($e)');
      }
    }));
  }

  static bool get isLoaded => _images.length == garments.length + textures.length;
}

/// A repeating texture as a Paint shader (for table tops, swatches).
Paint texturePaint(String name, {double scale = 1, Color? tint, BlendMode tintMode = BlendMode.srcOver}) {
  final img = PhotoBank.texture(name);
  final p = Paint()..filterQuality = FilterQuality.medium;
  if (img == null) return p..color = tint ?? const Color(0xFF3A2A20);
  p.shader = ui.ImageShader(img, TileMode.repeated, TileMode.repeated,
      Float64List.fromList([scale, 0, 0, 0, 0, scale, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]));
  return p;
}
