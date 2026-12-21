#version 460 core
// Procedural twill (sarja) with a raking light that follows the finger.
// Cost: 2 value-noise lookups + 3 sin per pixel; no loops.
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform vec2 uLight;   // 0..1, light position
uniform vec4 uBase;    // cloth colour (premultiplied, alpha 1)
uniform vec4 uThread;  // highlight thread colour

out vec4 fragColor;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void main() {
  vec2 px = FlutterFragCoord().xy;
  vec2 uv = px / uSize;
  float rib = sin((px.x + px.y) * 0.42 + noise(px * 0.03) * 2.5) * 0.5 + 0.5;  // diagonal twill ribs, irregular
  float weft = sin((px.x - px.y) * 1.3) * 0.5 + 0.5;    // fine cross threads
  float slub = noise(px * vec2(0.04, 0.6));              // irregular yarn
  float cloud = noise(uv * 6.0 + vec2(uTime * 0.02, 0.0));
  float weave = mix(rib, weft, 0.25) * 0.6 + slub * 0.25 + cloud * 0.15;
  vec3 col = mix(uBase.rgb, uThread.rgb, weave * 0.22);

  float aspect = uSize.x / uSize.y;
  float d = distance(uv * vec2(aspect, 1.0), uLight * vec2(aspect, 1.0));
  float light = smoothstep(0.55, 0.0, d);
  col += light * 0.30 * (rib - 0.35) + light * 0.10;     // ribs catch the light
  col *= mix(0.82, 1.0, smoothstep(1.1, 0.3, length(uv - 0.5) * 1.4));
  fragColor = vec4(col, 1.0);
}
