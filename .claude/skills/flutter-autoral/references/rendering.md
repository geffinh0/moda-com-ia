# Rendering, gestures and motion — rules that bite

Verified against docs.flutter.dev / api.flutter.dev (Dec 2026) and the
Couture Lab. Flutter 3.50 / Dart 3.14 in this repo; Material lives in the
`material_ui` package.

## CustomPainter

- Use it for things with no widget equivalent (garment silhouettes, tape
  measures, colour wheels with uncertainty bands, pattern grids). A rounded
  rectangle is a `DecoratedBox`, not a painter.
- Drive animation through `CustomPainter(repaint: animation)` so only paint
  reruns, not build/layout. `shouldRepaint` compares the actual inputs.
- Wrap animated painters in `RepaintBoundary` so siblings don't repaint.
- No allocation-heavy work in `paint`: build `Path`s/`Paint`s once (fields or
  a cache keyed on size) when they don't change per frame.
- Hit testing: override `hitTest(Offset)` when the painted shape is not the
  whole box; otherwise taps in empty corners count.
- Semantics: `CustomPaint` has none by default. Wrap in `Semantics` or
  implement `semanticsBuilder` with `CustomPainterSemantics` for multiple
  regions.
- Static decorative layers can be recorded once with `PictureRecorder` and
  replayed (`canvas.drawPicture`) or rasterised with `Picture.toImageSync`.

## Fragment shaders (GLSL → `FragmentProgram`)

- Declare under `flutter: shaders:` in pubspec; load once with
  `FragmentProgram.fromAsset` and **cache the program** (a provider/static
  future). Create `FragmentShader` per widget instance, reuse it across
  frames, `dispose()` it.
- Float uniforms are looked up by name: `shader.getUniformFloat('uTime')`,
  `getUniformVec2/3/4`. Unset floats default to 0.
- **Samplers: bind by index, `shader.setImageSampler(0, image)`**, in the
  order the `sampler2D`s are declared. `getImageSampler('uTex')` throws
  `UnsupportedError` on Flutter web (CanvasKit and Skwasm) in 3.50 — found
  in the Couture Lab, verified in the engine source.
- `#include <flutter/runtime_effect.glsl>` and use `FlutterFragCoord()`,
  never `gl_FragCoord`. Output is premultiplied alpha.
- Limits: only `sampler2D`, only 2-arg `texture()`, no UBO/SSBO, no
  unsigned ints/bools, no extra varyings, precision hints ignored on Skia.
- `ImageFilter.shader` (shader as a filter over rendered content /
  `BackdropFilter`) is **Impeller-only** — it throws on Skia, which includes
  Flutter web. Use `Paint.shader` on a `CustomPaint` for anything that must
  run on web.
- Never put an animated shader inside a scrolling list item. One shader
  surface per screen, sized to its region, behind a `RepaintBoundary`.
- Fallback: if the program fails to load, or `MediaQuery.disableAnimations`
  is true, paint a static gradient/texture instead. A shader never carries
  information that isn't also available as text/semantics.
- Cost scales with pixels × per-pixel work: keep noise octaves low (≤ 4),
  avoid loops with dynamic bounds, and prefer smaller surfaces on low-end
  Android.

## Gestures

- `GestureDetector`/`Draggable`/`DragTarget` cover most needs; use
  `Listener` (raw pointers) only for multi-touch logic the arena can't express.
- Scale and pan together: use `onScaleStart/Update/End` (scale subsumes pan);
  don't register both.
- Velocity on release: `DragEndDetails.velocity` →
  `SpringSimulation`/`FrictionSimulation` via
  `AnimationController.animateWith`, for throws that settle physically.
- Every gesture has a tap or semantic-action equivalent
  (`Semantics(onIncrease:, onDecrease:, customSemanticsActions:)`), and the
  affordance is visible (handle, hint on first use), not secret.
- Don't fight scroll: horizontal drags inside vertical scroll are fine;
  same-axis drags inside a scrollable need a long-press start.

## Motion

- Tokens: `CoutureMotion` durations (quick ≈ 160 ms, settle ≈ 320 ms,
  stage ≈ 560 ms) and curves (`Curves.easeOutCubic` for entering,
  `easeInCubic` for leaving, springs for anything thrown).
- `MediaQuery.disableAnimations` (`maybeDisableAnimationsOf`) → jump to end
  states or cross-fade at ≤ 120 ms.
- One orchestrated moment per screen. Entrance cascades on every element
  read as generated.
- `AnimatedBuilder`/`*Transition` widgets rebuild only their subtree; pass a
  `child` for the static part. Avoid `Opacity` widget on animated big trees;
  use `FadeTransition` or paint alpha.
- Shared-element between routes: `Hero` with a custom `flightShuttleBuilder`
  when the two ends differ in shape.

## Images

- Decode at display size: `Image(cacheWidth: (w * dpr).round())` or
  `ResizeImage`. Thumbnails for lists, full size only for heroes.
- `precacheImage` the next look in a pager.

## Rive

- Runtime `rive` (MIT, pub.dev 0.14.x, depends on `rive_native`): good for
  state-machine illustrations (onboarding, empty states, feedback). The
  editor is a paid SaaS for teams; free-tier terms change — check before
  committing to it. Marketplace files carry their own licences: read each.
- A Rive file is an asset with weight; measure before adding. Not needed for
  anything a `CustomPainter` + `AnimationController` does in 100 lines.

## Variable display fonts: check the punctuation

Bodoni Moda (variable, `opsz` 6–96): above `opsz` ≈ 20 the horizontal bars of hyphen, en/em dash, minus, plus and equals become hairlines that disappear on screen at any DPR, so "Guarda-roupa" renders as "Guarda roupa". In the app `display()` caps `opsz` at 18 and only fixed text without those signs (`highContrast: true`) gets the full axis. Before adopting any variable display face, render `- – — + =` at the sizes you plan to use.
