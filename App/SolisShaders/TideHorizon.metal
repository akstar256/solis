#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

[[ stitchable ]] half4 tideHorizonShader(
  float2 position,
  half4 currentColor,
  float2 size,
  float time,
  float progress,
  float solarElevation,
  float2 tilt,
  float completionPulse,
  half4 canvasPrimaryColor,
  half4 canvasSecondaryColor,
  half4 lightTintColor,
  half4 shadowTintColor,
  half4 accentColor
) {
  float minDim = max(min(size.x, size.y), 1.0);
  float2 uv = (position - 0.5 * size) / minDim;
  float discRadius = 0.39;
  float r = length(uv);
  float aa = 1.6 / minDim;

  float2 shadowOffset = float2(tilt.x * 0.015, 0.020 + tilt.y * 0.010);
  float outerShadowDist = length(uv - shadowOffset);
  float edgeFade = 1.0 - smoothstep(0.465, 0.495, r);
  float ambientCast = smoothstep(0.488, discRadius - 0.02, outerShadowDist) * 0.22 * edgeFade;

  if (r > discRadius + aa) {
    half a = half(ambientCast);
    return half4(shadowTintColor.rgb * a, a);
  }

  float discMask = 1.0 - smoothstep(discRadius - aa, discRadius + aa, r);

  // Atmospheric sky & solar orb inside the sculptural lens.
  float skyT = clamp((uv.y + discRadius) / (2.0 * discRadius), 0.0, 1.0);
  half3 skyCol = mix(canvasSecondaryColor.rgb, canvasPrimaryColor.rgb, half(1.0 - skyT));

  float sunY = mix(0.08, -0.20, clamp(solarElevation * 0.5 + 0.5, 0.0, 1.0)) + tilt.y * 0.04;
  float2 sunPos = float2(tilt.x * 0.08, sunY);
  float sunDist = length(uv - sunPos);
  float sunOrb = 1.0 - smoothstep(0.060, 0.068, sunDist);
  float sunHalo = exp(-sunDist * 5.2) * 0.46;
  skyCol += lightTintColor.rgb * half(sunHalo + sunOrb * 0.62);

  // As focus progresses (0 -> 1), the tide gently recedes downward, revealing calm shore.
  float baseWaterline = mix(-0.04, 0.20, progress);
  half3 col = skyCol;

  // Wet shoreline strata revealed near low tide.
  float shoreWave = baseWaterline + 0.008 * sin(uv.x * 8.0);
  if (uv.y > shoreWave) {
    half3 wetShore = mix(canvasSecondaryColor.rgb, accentColor.rgb, half(0.18));
    col = mix(col, wetShore, half(0.35));
  }

  // Four layered harmonic ocean swells with subtle coastal mineral slate hue.
  half3 mineralSea = half3(0.20, 0.29, 0.34);
  for (int layer = 0; layer < 4; layer++) {
    float fi = float(layer);
    float depthY = baseWaterline + fi * 0.052;
    float freq = 5.5 + fi * 2.4;
    float speed = (0.55 + fi * 0.22) * (layer % 2 == 0 ? 1.0 : -1.0);
    float amp = (0.017 - fi * 0.0024) * (1.0 - 0.35 * progress);

    float waveY = depthY
      + amp * sin(uv.x * freq + time * speed + fi * 1.3)
      + amp * 0.45 * cos(uv.x * (freq * 1.8) - time * speed * 1.35);

    float inWave = smoothstep(waveY - aa * 1.8, waveY + aa * 1.8, uv.y);
    float crest = exp(-pow((uv.y - waveY) / 0.0055, 2.0)) * 0.34;

    half3 deepTone = mix(shadowTintColor.rgb, canvasSecondaryColor.rgb, half(0.42 - fi * 0.08));
    deepTone = mix(deepTone, mineralSea, half(0.34 - fi * 0.05));
    half3 layerTone = mix(deepTone, lightTintColor.rgb, half(0.12 * (1.0 - fi * 0.2)));

    // Specular sun-glitter path on water aligned with sunPos.x.
    float glitter = exp(-pow((uv.x - sunPos.x) / (0.062 + fi * 0.022), 2.0))
      * (0.26 + 0.14 * sin(uv.x * 42.0 + time * 2.2 + fi));
    layerTone += lightTintColor.rgb * half(glitter + crest);

    col = mix(col, layerTone, half(inWave * 0.88));
  }

  // Subtle carved glass lens border.
  float lensRim = smoothstep(discRadius - 0.007, discRadius, r);
  col = mix(col, shadowTintColor.rgb * half(0.4) + lightTintColor.rgb * half(0.25), half(lensRim * 0.45));

  if (completionPulse > 0.001) {
    float ring = exp(-pow((r - completionPulse * 0.39) / 0.032, 2.0)) * (1.0 - completionPulse);
    col += lightTintColor.rgb * half(ring * 0.5);
  }

  float outAlpha = clamp(max(discMask, ambientCast), 0.0, 1.0);
  half3 outRGB = mix(shadowTintColor.rgb, col, half(discMask));
  return half4(outRGB * half(outAlpha), half(outAlpha));
}
