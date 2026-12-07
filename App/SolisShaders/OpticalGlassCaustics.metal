#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static inline float vHash(float2 p) {
  p = fract(p * float2(234.34, 435.345));
  p += dot(p, p + 34.23);
  return fract(p.x * p.y);
}

static inline float hourglassHalfWidth(float yNorm) {
  float ay = abs(yNorm);
  // Pinched hyperbolic glass waist at y = 0, expanding into blown bulbs above & below.
  float bulb = 0.028 + 0.225 * pow(smoothstep(0.0, 0.85, ay), 0.72);
  // Taper cleanly near top and bottom caps.
  float capTaper = 1.0 - 0.32 * smoothstep(0.76, 1.0, ay);
  return bulb * capTaper;
}

[[ stitchable ]] half4 vitroHourglassShader(
  float2 position,
  half4 currentColor,
  float2 size,
  float time,
  float progress,
  float isRunning,
  float2 tilt,
  float completionPulse,
  half4 stoneBaseColor,
  half4 lightTintColor,
  half4 shadowTintColor,
  half4 accentColor
) {
  float minDim = max(min(size.x, size.y), 1.0);
  float2 uv = (position - 0.5 * size) / minDim;
  float aa = 1.6 / minDim;

  // Map vertical glass span to [-1, 1] inside [-0.38, 0.38].
  float halfHeight = 0.38;
  float yNorm = uv.y / halfHeight;
  float hw = hourglassHalfWidth(yNorm);

  float verticalMask = 1.0 - smoothstep(1.0 - aa * 2.0, 1.0 + aa * 2.0, abs(yNorm));
  float radialDist = abs(uv.x) - hw;
  float interiorMask = (1.0 - smoothstep(-aa, aa, radialDist)) * verticalMask;

  // Soft caustic reflection pool below the glass vessel, clamped cleanly inside view bounds.
  float2 poolUV = uv - float2(tilt.x * 0.022, 0.405);
  float poolDist = length(float2(poolUV.x * 0.72, poolUV.y * 2.6));
  float edgeFade = (1.0 - smoothstep(0.45, 0.495, abs(uv.x))) * (1.0 - smoothstep(0.45, 0.495, abs(uv.y)));
  float poolGlow = exp(-poolDist * 9.5) * 0.30 * edgeFade;

  if (interiorMask < 0.001) {
    // Subtle blown-glass end caps at yNorm = +-1.0.
    float capTop = exp(-pow((uv.y + halfHeight) / 0.011, 2.0)) * (1.0 - smoothstep(0.145, 0.195, abs(uv.x)));
    float capBot = exp(-pow((uv.y - halfHeight) / 0.011, 2.0)) * (1.0 - smoothstep(0.145, 0.195, abs(uv.x)));
    float capAlpha = clamp((capTop + capBot) * 0.55, 0.0, 1.0);
    float outAlpha = clamp(max(poolGlow, capAlpha), 0.0, 1.0);
    half3 outCol = mix(lightTintColor.rgb, stoneBaseColor.rgb * half(0.85), half(capAlpha));
    return half4(outCol * half(outAlpha), half(outAlpha));
  }

  // Normalized X across glass cross-section [-1, 1] for Fresnel & speculars.
  float nx = clamp(uv.x / max(hw, 0.005), -1.0, 1.0);
  float fresnel = pow(abs(nx), 2.5);

  // Subtle chromatic rim dispersion.
  float dispersion = pow(abs(nx), 4.0) * 0.14;
  half3 glassTint = mix(stoneBaseColor.rgb * half(0.92), lightTintColor.rgb, half(0.30 + fresnel * 0.45));
  glassTint.r += half(dispersion * 0.6);
  glassTint.b -= half(dispersion * 0.25);

  // Tilt-shifted fluid meniscus surface.
  float tiltSlope = tilt.x * 0.09;
  float upperRemaining = clamp(1.0 - progress, 0.0, 1.0);
  float lowerFilled = clamp(progress, 0.0, 1.0);

  // Upper chamber fluid/luminous sand (yNorm in [-0.94, -0.04]).
  float upperTopSurface = mix(-0.04, -0.88, pow(upperRemaining, 0.62)) + uv.x * tiltSlope;
  float upperFill = (yNorm < -0.02)
    ? smoothstep(upperTopSurface - 0.025, upperTopSurface + 0.025, yNorm) * step(0.002, upperRemaining)
    : 0.0;

  // Lower chamber conical sand/glass pool (yNorm in [0.02, 0.96]).
  float moundPeak = mix(0.95, 0.16, pow(lowerFilled, 0.58));
  float moundSurface = moundPeak + abs(uv.x - tilt.x * 0.03) * 1.15;
  float lowerFill = (yNorm > 0.02)
    ? smoothstep(moundSurface - 0.025, moundSurface + 0.025, yNorm) * step(0.002, lowerFilled)
    : 0.0;

  // Flowing luminous filament through waist while running.
  float streamWidth = 0.0055 * (1.0 + 0.25 * sin(uv.y * 55.0 - time * 14.0));
  float streamMask = (yNorm > -0.03 && yNorm < moundSurface)
    ? (1.0 - smoothstep(streamWidth * 0.4, streamWidth, abs(uv.x - tilt.x * 0.01))) * isRunning * step(progress, 0.995)
    : 0.0;

  // Mineral shimmer inside the luminous sand/molten glass.
  float shimmer = vHash(floor(position * 0.7 + float2(0.0, -time * isRunning * 18.0)));
  half3 sandColor = mix(accentColor.rgb, lightTintColor.rgb, half(0.32 + 0.22 * shimmer));

  float totalMatter = clamp(upperFill + lowerFill + streamMask, 0.0, 1.0);
  half3 vesselRGB = mix(glassTint, sandColor, half(totalMatter * 0.92));

  // Tilt-driven glass specular streak.
  float specPos = -0.45 + tilt.x * 0.28;
  float specular = exp(-pow((nx - specPos) / 0.14, 2.0)) * 0.42;
  vesselRGB += lightTintColor.rgb * half(specular + fresnel * 0.30);

  // Outer etched glass rim line.
  float wallEdge = smoothstep(-0.008, 0.0, radialDist);
  vesselRGB = mix(vesselRGB, shadowTintColor.rgb * half(0.65) + lightTintColor.rgb * half(0.35), half(wallEdge * 0.50));

  if (completionPulse > 0.001) {
    float bloom = exp(-pow((length(uv) - completionPulse * 0.42) / 0.04, 2.0)) * (1.0 - completionPulse);
    vesselRGB += lightTintColor.rgb * half(bloom * 0.55);
  }

  float glassAlpha = interiorMask * (0.48 + 0.50 * max(max(totalMatter, fresnel), wallEdge * 0.6));
  float outAlpha = clamp(max(glassAlpha, poolGlow), 0.0, 1.0);
  return half4(vesselRGB * half(outAlpha), half(outAlpha));
}
