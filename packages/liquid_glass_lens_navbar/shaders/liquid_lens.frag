#include <flutter/runtime_effect.glsl>

// Set by the engine: size of the backdrop texture, in physical pixels.
uniform vec2 u_size;
// Lens rect in the backdrop texture (left, top, width, height), physical px.
uniform vec4 u_rect;
// Corner radius, physical px.
uniform float u_radius;
// 0..1 overall effect strength.
uniform float u_strength;
// Chromatic aberration amount, physical px at the rim.
uniform float u_chroma;
// 0 = light, 1 = dark — tunes the specular rim.
uniform float u_dark;
// Interior magnification (0 = none, 0.12 = 12% zoom).
uniform float u_mag;
// Width of the refracting band along the edge, physical px.
uniform float u_rim;
// How far light bends at the very edge, physical px. Positive pulls from
// inside the shape, negative from outside it.
uniform float u_bend;

uniform sampler2D u_texture;

out vec4 frag_color;

float sdRoundBox(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

vec4 sampleAt(vec2 px) {
  vec2 uv = clamp(px / u_size, vec2(0.0), vec2(1.0));
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  return texture(u_texture, uv);
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 halfSize = u_rect.zw * 0.5;
  vec2 center = u_rect.xy + halfSize;
  vec2 local = p - center;

  float r = min(u_radius, min(halfSize.x, halfSize.y));
  float d = sdRoundBox(local, halfSize, r);       // < 0 inside

  // Outward surface normal from the SDF gradient — correct along long
  // straight edges as well as around the rounded caps.
  vec2 e = vec2(1.0, 0.0);
  vec2 grad = vec2(
      sdRoundBox(local + e.xy, halfSize, r) - sdRoundBox(local - e.xy, halfSize, r),
      sdRoundBox(local + e.yx, halfSize, r) - sdRoundBox(local - e.yx, halfSize, r));
  vec2 n = length(grad) > 0.0 ? normalize(grad) : vec2(0.0);

  // 1 at the edge, 0 once we are u_rim inside it.
  float rim = pow(clamp(1.0 + d / max(u_rim, 1.0), 0.0, 1.0), 2.2);

  // Interior magnification plus an inward bend confined to the rim band.
  vec2 base = center + local * (1.0 - u_mag * u_strength)
      - n * (u_bend * rim * u_strength);
  vec2 ca = n * u_chroma * u_strength * rim;

  float red = sampleAt(base + ca).r;
  vec4 mid = sampleAt(base);
  float blue = sampleAt(base - ca).b;
  vec3 col = vec3(red, mid.g, blue);

  // Specular rim: brighter where the edge faces the light (upper-left).
  // Dark glass also catches a fainter bounce light on the opposite side and
  // a slightly wider rim, so the edge reads against dark content.
  float edge = smoothstep(mix(3.0, 4.0, u_dark), 0.0, abs(d));
  float light = clamp(dot(n, normalize(vec2(-0.45, -1.0))) * 0.5 + 0.5, 0.0, 1.0);
  float key = mix(0.10, 0.5, light);
  float bounce = u_dark * 0.28 * smoothstep(0.5, 0.0, light);
  float spec = edge * (key + bounce) * u_strength;
  col += vec3(spec);

  // Inner glow along the rim, like light trapped in the glass edge.
  // On dark glass it is the main cue that the edge is refracting.
  float glow = rim * mix(0.06, 0.10, u_dark) * u_strength;
  col = mix(col, vec3(1.0), glow);

  frag_color = vec4(col, 1.0);
}
