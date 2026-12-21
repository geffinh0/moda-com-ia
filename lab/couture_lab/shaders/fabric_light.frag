#version 460 core
// A real fabric scan (Poly Haven, CC0) lit by a moving raking light.
// Relief comes from the scan's own luminance: 4 extra texture taps per
// pixel give a normal, so the weave casts real highlights — no fake pattern.
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;     // surface size, px
uniform vec2 uLight;    // 0..1
uniform float uTile;    // px per texture repeat
uniform vec2 uTexSize;  // texture size, texels
uniform sampler2D uTex;

out vec4 fragColor;

float lum(vec2 uv) { return dot(texture(uTex, fract(uv)).rgb, vec3(0.299, 0.587, 0.114)); }

void main() {
  vec2 px = FlutterFragCoord().xy;
  vec2 uv = px / uTile;
  vec2 e = 1.5 / uTexSize;
  float dx = lum(uv - vec2(e.x, 0.0)) - lum(uv + vec2(e.x, 0.0));
  float dy = lum(uv - vec2(0.0, e.y)) - lum(uv + vec2(0.0, e.y));
  vec3 n = normalize(vec3(dx * 4.0, dy * 4.0, 1.0));
  vec3 base = texture(uTex, fract(uv)).rgb;
  vec2 lp = uLight * uSize;
  vec3 l = normalize(vec3(lp - px, 160.0));
  float diffuse = max(dot(n, l), 0.0);
  float spot = smoothstep(0.75, 0.0, length(lp - px) / max(uSize.x, uSize.y));
  vec3 col = base * (0.38 + 0.9 * diffuse * (0.3 + 0.7 * spot));
  fragColor = vec4(col, 1.0);
}
