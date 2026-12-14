#version 460 core
#include <flutter/runtime_effect.glsl>

// Gasoline-spill colouring of the noise pixel field. Each grid cell shows the
// app's brass monochrome for low values and the flowing palette for high
// ones. Keep spill() in step with spillColor() in lib/ui/spill.dart.

uniform vec2 uSize;   // canvas size in pixels
uniform vec2 uGrid;   // pixel-field size in cells
uniform float uTime;  // seconds of flow
uniform float uMono;  // 1 = fully monochrome (paused)
uniform vec3 uDark;   // monochrome ramp, low end
uniform vec3 uLight;  // monochrome ramp, high end
uniform vec3 uPalA;   // palette: a + b * cos(2pi * (c * t + d))
uniform vec3 uPalB;
uniform vec3 uPalC;
uniform vec3 uPalD;
uniform sampler2D uField;

out vec4 fragColor;

vec3 spill(vec2 p, float t) {
  vec2 q = p * 3.0;
  float a = sin(q.x * 1.3 + t * 0.21) + sin(q.y * 1.7 - t * 0.17);
  q += vec2(sin(q.y * 2.1 + t * 0.13 + a), cos(q.x * 1.9 - t * 0.11 + a)) * 0.6;
  float h = 0.5 * (sin(q.x + q.y * 0.7 + t * 0.09) + sin(length(q - vec2(1.5)) * 2.3 - t * 0.15));
  float phase = fract(h * 0.6 + t * 0.03);
  return clamp(uPalA + uPalB * cos(6.2831853 * (uPalC * phase + uPalD)), 0.0, 1.0);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  // Snap to the cell centre: crisp square pixels.
  vec2 cell = (floor(uv * uGrid) + 0.5) / uGrid;
  float v = texture(uField, cell).r;
  vec3 mono = mix(uDark, uLight, v);
  vec3 oil = spill(cell * vec2(uSize.x / uSize.y, 1.0), uTime) * (0.35 + 0.65 * v);
  float w = smoothstep(0.15, 0.9, v) * (1.0 - uMono);
  fragColor = vec4(mix(mono, oil, w), 1.0);
}
