#version 460 core
// Transition between two looks along a "cutting line": a diagonal sweep
// roughened by fabric-like noise, with a brass edge where the cut is.
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uProgress; // 0 = from, 1 = to
uniform vec4 uEdge;      // edge colour
uniform sampler2D uFrom;
uniform sampler2D uTo;

out vec4 fragColor;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 15731.743); }

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  float n = noise(uv * vec2(5.0, 3.0)) * 0.6 + noise(uv * vec2(14.0, 9.0)) * 0.4;  // 2 octaves only
  float field = (uv.x * 0.6 + (1.0 - uv.y) * 0.4) * 0.7 + n * 0.3;
  float t = uProgress * 1.3 - 0.15;
  float keepOld = smoothstep(t - 0.015, t + 0.015, field);
  vec4 a = texture(uFrom, uv);
  vec4 b = texture(uTo, uv);
  vec4 col = mix(b, a, keepOld);
  float cutting = step(0.001, uProgress) * step(uProgress, 0.999);
  float edge = smoothstep(0.03, 0.0, abs(field - t)) * cutting;
  col.rgb = mix(col.rgb, uEdge.rgb, edge);
  fragColor = col;
}
