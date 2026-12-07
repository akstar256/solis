import Foundation

public struct SolarPositionCalculator: Sendable {
  private struct Anchor {
    var hour: Double
    var phase: SolarPhase
    var isDark: Bool
    var canvasPrimary: RGBColor
    var canvasSecondary: RGBColor
    var stoneBase: RGBColor
    var lightTint: RGBColor
    var shadowTint: RGBColor
    var accent: RGBColor
    var textPrimary: RGBColor
    var textSecondary: RGBColor
  }

  // Physically grounded solar material anchors across 24 hours.
  private static let anchors: [Anchor] = [
    Anchor(
      hour: 0.0,
      phase: .night,
      isDark: true,
      canvasPrimary: RGBColor(red: 0.055, green: 0.063, blue: 0.082),
      canvasSecondary: RGBColor(red: 0.095, green: 0.110, blue: 0.145),
      stoneBase: RGBColor(red: 0.130, green: 0.142, blue: 0.175),
      lightTint: RGBColor(red: 0.620, green: 0.710, blue: 0.860),
      shadowTint: RGBColor(red: 0.025, green: 0.030, blue: 0.045),
      accent: RGBColor(red: 0.855, green: 0.675, blue: 0.440),
      textPrimary: RGBColor(red: 0.945, green: 0.935, blue: 0.910),
      textSecondary: RGBColor(red: 0.680, green: 0.695, blue: 0.740)
    ),
    Anchor(
      hour: 4.75,
      phase: .night,
      isDark: true,
      canvasPrimary: RGBColor(red: 0.075, green: 0.078, blue: 0.105),
      canvasSecondary: RGBColor(red: 0.120, green: 0.115, blue: 0.155),
      stoneBase: RGBColor(red: 0.150, green: 0.145, blue: 0.180),
      lightTint: RGBColor(red: 0.740, green: 0.680, blue: 0.780),
      shadowTint: RGBColor(red: 0.030, green: 0.032, blue: 0.048),
      accent: RGBColor(red: 0.880, green: 0.640, blue: 0.460),
      textPrimary: RGBColor(red: 0.945, green: 0.935, blue: 0.910),
      textSecondary: RGBColor(red: 0.710, green: 0.700, blue: 0.740)
    ),
    Anchor(
      hour: 5.5,
      phase: .dawn,
      isDark: false,
      canvasPrimary: RGBColor(red: 0.945, green: 0.898, blue: 0.855),
      canvasSecondary: RGBColor(red: 0.895, green: 0.825, blue: 0.775),
      stoneBase: RGBColor(red: 0.915, green: 0.865, blue: 0.815),
      lightTint: RGBColor(red: 0.985, green: 0.785, blue: 0.640),
      shadowTint: RGBColor(red: 0.430, green: 0.360, blue: 0.370),
      accent: RGBColor(red: 0.750, green: 0.380, blue: 0.240),
      textPrimary: RGBColor(red: 0.145, green: 0.115, blue: 0.105),
      textSecondary: RGBColor(red: 0.365, green: 0.305, blue: 0.285)
    ),
    Anchor(
      hour: 8.5,
      phase: .morning,
      isDark: false,
      canvasPrimary: RGBColor(red: 0.960, green: 0.945, blue: 0.915),
      canvasSecondary: RGBColor(red: 0.910, green: 0.890, blue: 0.850),
      stoneBase: RGBColor(red: 0.935, green: 0.915, blue: 0.880),
      lightTint: RGBColor(red: 1.000, green: 0.945, blue: 0.840),
      shadowTint: RGBColor(red: 0.420, green: 0.405, blue: 0.385),
      accent: RGBColor(red: 0.730, green: 0.435, blue: 0.165),
      textPrimary: RGBColor(red: 0.125, green: 0.115, blue: 0.100),
      textSecondary: RGBColor(red: 0.340, green: 0.320, blue: 0.295)
    ),
    Anchor(
      hour: 12.5,
      phase: .zenith,
      isDark: false,
      canvasPrimary: RGBColor(red: 0.952, green: 0.946, blue: 0.930),
      canvasSecondary: RGBColor(red: 0.895, green: 0.888, blue: 0.868),
      stoneBase: RGBColor(red: 0.920, green: 0.912, blue: 0.890),
      lightTint: RGBColor(red: 1.000, green: 0.975, blue: 0.920),
      shadowTint: RGBColor(red: 0.360, green: 0.370, blue: 0.385),
      accent: RGBColor(red: 0.685, green: 0.415, blue: 0.135),
      textPrimary: RGBColor(red: 0.110, green: 0.112, blue: 0.115),
      textSecondary: RGBColor(red: 0.330, green: 0.335, blue: 0.340)
    ),
    Anchor(
      hour: 17.5,
      phase: .goldenHour,
      isDark: false,
      canvasPrimary: RGBColor(red: 0.935, green: 0.875, blue: 0.805),
      canvasSecondary: RGBColor(red: 0.875, green: 0.785, blue: 0.695),
      stoneBase: RGBColor(red: 0.895, green: 0.820, blue: 0.735),
      lightTint: RGBColor(red: 0.990, green: 0.735, blue: 0.455),
      shadowTint: RGBColor(red: 0.410, green: 0.310, blue: 0.265),
      accent: RGBColor(red: 0.680, green: 0.315, blue: 0.125),
      textPrimary: RGBColor(red: 0.145, green: 0.105, blue: 0.080),
      textSecondary: RGBColor(red: 0.365, green: 0.285, blue: 0.235)
    ),
    Anchor(
      hour: 18.75,
      phase: .goldenHour,
      isDark: false,
      canvasPrimary: RGBColor(red: 0.910, green: 0.840, blue: 0.770),
      canvasSecondary: RGBColor(red: 0.850, green: 0.755, blue: 0.670),
      stoneBase: RGBColor(red: 0.870, green: 0.790, blue: 0.710),
      lightTint: RGBColor(red: 0.985, green: 0.680, blue: 0.420),
      shadowTint: RGBColor(red: 0.380, green: 0.280, blue: 0.250),
      accent: RGBColor(red: 0.680, green: 0.315, blue: 0.125),
      textPrimary: RGBColor(red: 0.135, green: 0.095, blue: 0.075),
      textSecondary: RGBColor(red: 0.350, green: 0.270, blue: 0.225)
    ),
    Anchor(
      hour: 19.8,
      phase: .dusk,
      isDark: true,
      canvasPrimary: RGBColor(red: 0.115, green: 0.105, blue: 0.135),
      canvasSecondary: RGBColor(red: 0.180, green: 0.145, blue: 0.165),
      stoneBase: RGBColor(red: 0.195, green: 0.165, blue: 0.180),
      lightTint: RGBColor(red: 0.910, green: 0.560, blue: 0.380),
      shadowTint: RGBColor(red: 0.045, green: 0.040, blue: 0.060),
      accent: RGBColor(red: 0.910, green: 0.625, blue: 0.380),
      textPrimary: RGBColor(red: 0.950, green: 0.925, blue: 0.895),
      textSecondary: RGBColor(red: 0.735, green: 0.685, blue: 0.675)
    ),
    Anchor(
      hour: 22.0,
      phase: .night,
      isDark: true,
      canvasPrimary: RGBColor(red: 0.055, green: 0.063, blue: 0.082),
      canvasSecondary: RGBColor(red: 0.095, green: 0.110, blue: 0.145),
      stoneBase: RGBColor(red: 0.130, green: 0.142, blue: 0.175),
      lightTint: RGBColor(red: 0.620, green: 0.710, blue: 0.860),
      shadowTint: RGBColor(red: 0.025, green: 0.030, blue: 0.045),
      accent: RGBColor(red: 0.855, green: 0.675, blue: 0.440),
      textPrimary: RGBColor(red: 0.945, green: 0.935, blue: 0.910),
      textSecondary: RGBColor(red: 0.680, green: 0.695, blue: 0.740)
    )
  ]

  public init() {}

  public func palette(
    for date: Date,
    calendar: Calendar = .current,
    solarHourOverride: Double? = nil
  ) -> SolarPalette {
    let hour = solarHourOverride ?? fractionalHour(from: date, calendar: calendar)
    return palette(forSolarHour: hour)
  }

  public func fractionalHour(from date: Date, calendar: Calendar = .current) -> Double {
    let components = calendar.dateComponents([.hour, .minute, .second], from: date)
    let hour = Double(components.hour ?? 12)
    let minute = Double(components.minute ?? 0) / 60.0
    let second = Double(components.second ?? 0) / 3600.0
    return hour + minute + second
  }

  public func palette(forSolarHour rawHour: Double) -> SolarPalette {
    let wrapped = rawHour.truncatingRemainder(dividingBy: 24.0)
    let hour = wrapped < 0 ? wrapped + 24.0 : wrapped

    // Solar elevation peaks at 12:30 (~+1.0) and bottoms at 00:30 (~-1.0).
    let elevation = sin(((hour - 6.5) / 24.0) * (2.0 * .pi))
    let azimuthRadians = (hour / 24.0) * (2.0 * .pi) - (.pi / 2.0)

    let (lower, upper, t) = boundingAnchors(for: hour)
    let smoothT = t * t * (3.0 - 2.0 * t)
    let activePhase = smoothT < 0.5 ? lower.phase : upper.phase

    let canvasPrimary = lower.canvasPrimary.interpolated(to: upper.canvasPrimary, t: smoothT)
    let canvasSecondary = lower.canvasSecondary.interpolated(to: upper.canvasSecondary, t: smoothT)
    let stoneBase = lower.stoneBase.interpolated(to: upper.stoneBase, t: smoothT)
    let lightTint = lower.lightTint.interpolated(to: upper.lightTint, t: smoothT)
    let shadowTint = lower.shadowTint.interpolated(to: upper.shadowTint, t: smoothT)
    let accent = lower.accent.interpolated(to: upper.accent, t: smoothT)

    // Choose text ink polarity directly from the interpolated surface luminance
    // so text never passes through low-contrast mid-grey during twilight.
    let minSurfaceLuminance = min(canvasPrimary.relativeLuminance, canvasSecondary.relativeLuminance)
    let maxSurfaceLuminance = max(canvasPrimary.relativeLuminance, canvasSecondary.relativeLuminance)
    let darkInk = RGBColor(red: 0.085, green: 0.078, blue: 0.072)
    let lightInk = RGBColor(red: 0.965, green: 0.955, blue: 0.935)
    let darkContrast = darkInk.contrastRatio(against: minSurfaceLuminance < 0.25 ? canvasPrimary : canvasSecondary)
    let lightContrast = lightInk.contrastRatio(against: maxSurfaceLuminance > 0.25 ? canvasPrimary : canvasSecondary)
    let useDarkSurfaceMode = lightContrast >= darkContrast

    let textPrimary = useDarkSurfaceMode
      ? RGBColor(red: 0.965, green: 0.955, blue: 0.935)
      : RGBColor(red: 0.095, green: 0.088, blue: 0.080)
    let textSecondary = useDarkSurfaceMode
      ? RGBColor(red: 0.760, green: 0.750, blue: 0.745)
      : RGBColor(red: 0.300, green: 0.285, blue: 0.270)

    return SolarPalette(
      phase: activePhase,
      solarHour: hour,
      elevation: elevation,
      azimuthRadians: azimuthRadians,
      isDarkAppearance: useDarkSurfaceMode,
      canvasPrimary: canvasPrimary,
      canvasSecondary: canvasSecondary,
      stoneBase: stoneBase,
      lightTint: lightTint,
      shadowTint: shadowTint,
      accent: accent,
      textPrimary: textPrimary,
      textSecondary: textSecondary
    )
  }

  public func phase(forSolarHour rawHour: Double) -> SolarPhase {
    palette(forSolarHour: rawHour).phase
  }

  private func boundingAnchors(for hour: Double) -> (Anchor, Anchor, Double) {
    for index in 0..<(Self.anchors.count - 1) {
      let current = Self.anchors[index]
      let next = Self.anchors[index + 1]
      if hour >= current.hour && hour <= next.hour {
        let span = max(0.0001, next.hour - current.hour)
        return (current, next, (hour - current.hour) / span)
      }
    }

    // Wrap between last anchor (22:00) and first anchor (24:00 == 00:00).
    let last = Self.anchors[Self.anchors.count - 1]
    let first = Self.anchors[0]
    let span = 24.0 - last.hour + first.hour
    let offset = hour >= last.hour ? (hour - last.hour) : (24.0 - last.hour + hour)
    return (last, first, offset / max(0.0001, span))
  }
}
