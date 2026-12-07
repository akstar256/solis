import SwiftUI

public struct SculptureCanvasView: View {
  public var style: SculptureStyle
  public var progress: Double
  public var isRunning: Bool
  public var completionPulse: Double
  public var palette: SolarPalette
  public var tilt: CGSize

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  public init(
    style: SculptureStyle,
    progress: Double,
    isRunning: Bool,
    completionPulse: Double,
    palette: SolarPalette,
    tilt: CGSize
  ) {
    self.style = style
    self.progress = progress
    self.isRunning = isRunning
    self.completionPulse = completionPulse
    self.palette = palette
    self.tilt = tilt
  }

  private var needsContinuousAnimation: Bool {
    guard !reduceMotion else { return false }
    if completionPulse > 0.001 { return true }
    switch style {
    case .helios:
      return isRunning
    case .vitro:
      return isRunning
    case .tide:
      return true
    }
  }

  public var body: some View {
    TimelineView(.animation(paused: !needsContinuousAnimation)) { context in
      let elapsedTime = reduceMotion ? 0.0 : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600.0)
      GeometryReader { proxy in
        SculptureShaderSurface(
          style: style,
          size: proxy.size,
          time: elapsedTime,
          progress: progress,
          isRunning: isRunning,
          completionPulse: completionPulse,
          palette: palette,
          tilt: reduceMotion ? .zero : tilt
        )
      }
    }
  }
}

@Animatable
private struct SculptureShaderSurface: View {
  @AnimatableIgnored var style: SculptureStyle
  @AnimatableIgnored var size: CGSize
  @AnimatableIgnored var time: Double
  var progress: Double
  @AnimatableIgnored var isRunning: Bool
  var completionPulse: Double
  @AnimatableIgnored var palette: SolarPalette
  @AnimatableIgnored var tilt: CGSize

  var body: some View {
    Rectangle()
      .fill(.white)
      .colorEffect(activeShader)
  }

  private var activeShader: Shader {
    switch style {
    case .helios:
      ShaderLibrary.heliosSundialShader(
        .float2(size),
        .float(time),
        .float(progress),
        .float(palette.azimuthRadians),
        .float(palette.elevation),
        .float2(tilt),
        .float(completionPulse),
        .color(palette.stoneBase.color),
        .color(palette.lightTint.color),
        .color(palette.shadowTint.color),
        .color(palette.accent.color)
      )
    case .vitro:
      ShaderLibrary.vitroHourglassShader(
        .float2(size),
        .float(time),
        .float(progress),
        .float(isRunning ? 1.0 : 0.0),
        .float2(tilt),
        .float(completionPulse),
        .color(palette.stoneBase.color),
        .color(palette.lightTint.color),
        .color(palette.shadowTint.color),
        .color(palette.accent.color)
      )
    case .tide:
      ShaderLibrary.tideHorizonShader(
        .float2(size),
        .float(time),
        .float(progress),
        .float(palette.elevation),
        .float2(tilt),
        .float(completionPulse),
        .color(palette.canvasPrimary.color),
        .color(palette.canvasSecondary.color),
        .color(palette.lightTint.color),
        .color(palette.shadowTint.color),
        .color(palette.accent.color)
      )
    }
  }
}

public struct FrostedVeilModifier: ViewModifier {
  public var size: CGSize
  public var dragPoint: CGPoint
  public var revealProgress: Double
  public var time: Double
  public var warmLightColor: Color
  public var veilDarkColor: Color
  public var reduceMotion: Bool

  public init(
    size: CGSize,
    dragPoint: CGPoint,
    revealProgress: Double,
    time: Double,
    warmLightColor: Color,
    veilDarkColor: Color,
    reduceMotion: Bool
  ) {
    self.size = size
    self.dragPoint = dragPoint
    self.revealProgress = revealProgress
    self.time = time
    self.warmLightColor = warmLightColor
    self.veilDarkColor = veilDarkColor
    self.reduceMotion = reduceMotion
  }

  public func body(content: Content) -> some View {
    if reduceMotion {
      content
        .overlay {
          veilDarkColor
            .opacity(max(0, 1.0 - revealProgress))
            .allowsHitTesting(false)
        }
    } else {
      content
        .distortionEffect(
          ShaderLibrary.frostedVeilDistortion(
            .float2(size),
            .float2(dragPoint),
            .float(revealProgress),
            .float(time)
          ),
          maxSampleOffset: CGSize(width: 24, height: 24)
        )
        .colorEffect(
          ShaderLibrary.frostedVeilTint(
            .float2(size),
            .float2(dragPoint),
            .float(revealProgress),
            .color(warmLightColor),
            .color(veilDarkColor)
          )
        )
    }
  }
}
