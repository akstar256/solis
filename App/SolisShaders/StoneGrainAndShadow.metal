#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static inline float hash21(float2 p) {
  p = fract(p * float2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

static inline float noise2(float2 p) {
  float2 i = floor(p);
  float2 f = fract(p);
  float2 u = f * f * (3.0 - 2.0 * f);
  float a = hash21(i);
  float b = hash21(i + float2(1.0, 0.0));
  float c = hash21(i + float2(0.0, 1.0));
  float d = hash21(i + float2(1.0, 1.0));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

static inline float fbm3(float2 p) {
  float val = 0.0;
  float amp = 0.5;
  for (int i = 0; i < 3; i++) {
    val += amp * noise2(p);
    p *= 2.07;
    amp *= 0.5;
  }
  return val;
}

[[ stitchable ]] half4 heliosSundialShader(
  float2 position,
  half4 currentColor,
  float2 size,
  float time,
  float progress,
  float solarAzimuth,
  float solarElevation,
  float2 tilt,
  float completionPulse,
  half4 stoneBaseColor,
  half4 lightTintColor,
  half4 shadowTintColor,
  half4 accentColor
) {
  float minDim = max(min(size.x, size.y), 1.0);
  float2 uv = (position - 0.5 * size) / minDim;
  float r = length(uv);
  float angle = atan2(uv.y, uv.x);

  float discRadius = 0.39;
  float aa = 1.6 / minDim;

  // Outside the sculpted stone plinth: subtle circular ambient cast shadow fading to 0 before view bounds.
  float2 shadowOffset = float2(tilt.x * 0.015, 0.020 + tilt.y * 0.010);
  float outerShadowDist = length(uv - shadowOffset);
  float ambientCast = smoothstep(0.488, discRadius - 0.02, outerShadowDist) * 0.22;
  // Extra radial clamp ensures zero alpha before touching 0.495 frame edges.
  float edgeFade = 1.0 - smoothstep(0.465, 0.495, length(uv));
  ambientCast *= edgeFade;

  if (r > discRadius + aa) {
    half a = half(ambientCast);
    return half4(shadowTintColor.rgb * a, a);
  }

  float discMask = 1.0 - smoothstep(discRadius - aa, discRadius + aa, r);

  // Travertine stone grain: directional sedimentary strata + fine mineral pores.
  float2 grainCoord = uv * 9.5 + float2(0.0, fbm3(uv * 5.0) * 0.45);
  float strata = fbm3(float2(grainCoord.x * 0.65, grainCoord.y * 3.2));
  float microPore = hash21(floor(position * 0.85));
  half3 stone = stoneBaseColor.rgb;
  stone *= half(0.92 + 0.12 * strata - 0.03 * microPore);

  // Recessed dial well & outer bevel lighting from tilt + solar angle.
  float rimFactor = smoothstep(0.335, 0.39, r);
  float innerBevel = smoothstep(0.330, 0.338, r) * (1.0 - smoothstep(0.338, 0.349, r));
  float2 lightDir = normalize(float2(cos(solarAzimuth) + tilt.x * 0.55, sin(solarAzimuth) + tilt.y * 0.55));
  float2 normalXY = normalize(uv + float2(1e-5));
  float bevelLit = dot(normalXY, lightDir);

  stone += lightTintColor.rgb * half(bevelLit * rimFactor * 0.12);
  stone = mix(stone, shadowTintColor.rgb, half(innerBevel * 0.28 * (1.0 - bevelLit * 0.4)));

  // 12 incised architectural hour markers around r = 0.295...0.326
  float sectorAngle = 2.0 * M_PI_F / 12.0;
  float localAngle = fmod(angle + M_PI_F + 0.5 * sectorAngle, sectorAngle) - 0.5 * sectorAngle;
  float tickArcDist = abs(localAngle) * max(r, 0.001);
  float tickRadial = smoothstep(0.294, 0.298, r) * (1.0 - smoothstep(0.322, 0.326, r));
  float tickMask = (1.0 - smoothstep(0.0022, 0.0042, tickArcDist)) * tickRadial;
  stone = mix(stone, shadowTintColor.rgb, half(tickMask * 0.38));

  // Progress arc etched into the recessed track (starts at 12 o'clock: -pi/2, sweeps clockwise).
  float cwAngle = fmod(angle + M_PI_F * 0.5 + 2.0 * M_PI_F, 2.0 * M_PI_F) / (2.0 * M_PI_F);
  float trackMask = smoothstep(0.352, 0.356, r) * (1.0 - smoothstep(0.366, 0.370, r));
  float arcActive = (cwAngle <= progress) ? 1.0 : 0.0;
  float arcEdge = smoothstep(progress - 0.006, progress, cwAngle);
  float activeTrack = trackMask * mix(arcActive, 0.0, arcEdge);
  stone = mix(stone, shadowTintColor.rgb, half(trackMask * 0.16));
  stone = mix(stone, accentColor.rgb, half(activeTrack * 0.90));

  // Sweeping gnomon shadow: sweeps with session progress around solar baseline.
  float shadowAngle = -M_PI_F * 0.5 + progress * 2.0 * M_PI_F + (solarAzimuth * 0.12);
  float2 shadowDir = float2(cos(shadowAngle), sin(shadowAngle));
  float2 shadowPerp = float2(-shadowDir.y, shadowDir.x);

  float alongShadow = dot(uv, shadowDir);
  float acrossShadow = abs(dot(uv, shadowPerp));
  float shadowLength = mix(0.31, 0.22, clamp(solarElevation * 0.5 + 0.5, 0.0, 1.0));
  float penumbraWidth = 0.013 + max(alongShadow, 0.0) * 0.082;
  float shadowShape = smoothstep(0.0, 0.024, alongShadow)
    * (1.0 - smoothstep(shadowLength - 0.055, shadowLength + 0.02, alongShadow))
    * (1.0 - smoothstep(penumbraWidth * 0.35, penumbraWidth, acrossShadow));

  // Warm solar rim illumination opposite the shadow.
  float solarSheen = max(0.0, dot(uv, -shadowDir)) * 0.16 * (1.0 - r * 1.5);
  stone += lightTintColor.rgb * half(solarSheen);
  stone = mix(stone, shadowTintColor.rgb, half(shadowShape * 0.48));

  // Center brushed-brass & stone gnomon boss.
  float gnomonRadius = 0.038;
  float gnomonMask = 1.0 - smoothstep(gnomonRadius - aa, gnomonRadius + aa, r);
  float gnomonHighlight = smoothstep(gnomonRadius, 0.0, length(uv + shadowDir * 0.014));
  half3 gnomonCol = mix(accentColor.rgb * half(0.85), lightTintColor.rgb, half(gnomonHighlight * 0.55));
  stone = mix(stone, gnomonCol, half(gnomonMask));

  // Subtle ambient completion caustic ripple.
  if (completionPulse > 0.001) {
    float rippleR = completionPulse * 0.39;
    float ring = exp(-pow((r - rippleR) / 0.032, 2.0)) * (1.0 - completionPulse);
    stone += lightTintColor.rgb * half(ring * 0.45);
  }

  float outAlpha = clamp(max(discMask, ambientCast), 0.0, 1.0);
  half3 outRGB = mix(shadowTintColor.rgb, stone, half(discMask));
  return half4(outRGB * half(outAlpha), half(outAlpha));
}
