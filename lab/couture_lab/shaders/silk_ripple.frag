#version 460 core
// Touch ripple that displaces an image like silk being touched.
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform vec2 uTouch;  // pixels
uniform float uTime;  // seconds since touch
uniform float uAmp;   // 0..~14 px, decays from Dart
uniform sampler2D uImage;

out vec4 fragColor;

void main() {
  vec2 px = FlutterFragCoord().xy;
  vec2 d = px - uTouch;
  float r = length(d);
  float wave = sin(r * 0.09 - uTime * 6.0) * exp(-r * 0.012) * uAmp;
  vec2 dir = r > 0.0 ? d / r : vec2(0.0);
  vec4 c = texture(uImage, clamp((px + dir * wave) / uSize, 0.0, 1.0));
  c.rgb += wave * 0.012 * c.a;   // sheen on the crests
  fragColor = c;
}
