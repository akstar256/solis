#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static inline float veilHash(float2 p) {
  p = fract(p * float2(127.1, 311.7));
  p += dot(p, p + 19.19);
  return fract(p.x * p.y);
}

[[ stitchable ]] float2 frostedVeilDistortion(
  float2 position,
  float2 size,
  float2 dragPoint,
  float revealProgress,
  float time
) {
  float minDim = max(min(size.x, size.y), 1.0);
  float2 p = position / minDim;
  float2 center = dragPoint / minDim;
  float d = length(p - center);

  // Reveal wave expands smoothly across the entire screen as revealProgress -> 1.
  float clearRadius = revealProgress * 1.85;
  float veilWeight = smoothstep(clearRadius - 0.22, clearRadius + 0.14, d) * (1.0 - revealProgress);

  float rib = sin(position.x * 0.095 + time * 0.55) * 8.0 + cos(position.y * 0.075 - time * 0.35) * 4.5;
  float grain = (veilHash(floor(position * 0.5)) - 0.5) * 3.0;
  float2 offset = float2(rib + grain, (rib * 0.35) - grain) * veilWeight;
  return clamp(position + offset, float2(1.0), max(size - float2(1.0), float2(1.0)));
}

[[ stitchable ]] half4 frostedVeilTint(
  float2 position,
  half4 currentColor,
  float2 size,
  float2 dragPoint,
  float revealProgress,
  half4 warmLightColor,
  half4 veilDarkColor
) {
  float minDim = max(min(size.x, size.y), 1.0);
  float2 p = position / minDim;
  float2 center = dragPoint / minDim;
  float d = length(p - center);

  float clearRadius = revealProgress * 1.85;
  float veilMask = smoothstep(clearRadius - 0.18, clearRadius + 0.12, d) * (1.0 - smoothstep(0.92, 1.0, revealProgress));

  // Warm solar light rim right at the parting edge once the user begins parting the glass.
  float partingActive = smoothstep(0.02, 0.14, revealProgress);
  float edgeBand = exp(-pow((d - clearRadius) / 0.075, 2.0)) * partingActive * (1.0 - smoothstep(0.90, 1.0, revealProgress));
  float pointGlow = exp(-d * 7.5) * (1.0 - revealProgress * 0.85);

  half3 frostedBase = mix(veilDarkColor.rgb, currentColor.rgb, half(0.08));
  frostedBase += warmLightColor.rgb * half(pointGlow * 0.24);

  half3 outRGB = mix(currentColor.rgb, frostedBase, half(veilMask * 0.96));
  outRGB += warmLightColor.rgb * half(edgeBand * 0.42);
  return half4(outRGB, currentColor.a);
}
