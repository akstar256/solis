import Foundation
import SwiftUI

public enum SolarPhase: String, CaseIterable, Codable, Sendable, Identifiable {
  case dawn
  case morning
  case zenith
  case goldenHour
  case dusk
  case night

  public var id: String { rawValue }

  public var localizedTitle: LocalizedStringResource {
    switch self {
    case .dawn:
      "Dawn"
    case .morning:
      "Morning"
    case .zenith:
      "Zenith"
    case .goldenHour:
      "Golden Hour"
    case .dusk:
      "Dusk"
    case .night:
      "Night"
    }
  }

  public var symbolName: String {
    switch self {
    case .dawn:
      "sunrise"
    case .morning:
      "sun.horizon"
    case .zenith:
      "sun.max"
    case .goldenHour:
      "sun.haze"
    case .dusk:
      "sunset"
    case .night:
      "moon.stars"
    }
  }
}

public struct RGBColor: Equatable, Sendable {
  public var red: Double
  public var green: Double
  public var blue: Double

  public init(red: Double, green: Double, blue: Double) {
    self.red = red
    self.green = green
    self.blue = blue
  }

  public var color: Color {
    Color(red: red, green: green, blue: blue)
  }

  public var simd3: SIMD3<Float> {
    SIMD3<Float>(Float(red), Float(green), Float(blue))
  }

  public var simd4: SIMD4<Float> {
    SIMD4<Float>(Float(red), Float(green), Float(blue), 1.0)
  }

  public func interpolated(to other: RGBColor, t: Double) -> RGBColor {
    let clamped = min(max(t, 0.0), 1.0)
    return RGBColor(
      red: red + (other.red - red) * clamped,
      green: green + (other.green - green) * clamped,
      blue: blue + (other.blue - blue) * clamped
    )
  }

  /// Relative luminance per WCAG 2.1 specification for contrast verification.
  public var relativeLuminance: Double {
    func linearize(_ channel: Double) -> Double {
      channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linearize(red) + 0.7152 * linearize(green) + 0.0722 * linearize(blue)
  }

  public func contrastRatio(against other: RGBColor) -> Double {
    let l1 = max(relativeLuminance, other.relativeLuminance)
    let l2 = min(relativeLuminance, other.relativeLuminance)
    return (l1 + 0.05) / (l2 + 0.05)
  }
}

public struct SolarPalette: Equatable, Sendable {
  public var phase: SolarPhase
  public var solarHour: Double
  public var elevation: Double
  public var azimuthRadians: Double
  public var isDarkAppearance: Bool

  public var canvasPrimary: RGBColor
  public var canvasSecondary: RGBColor
  public var stoneBase: RGBColor
  public var lightTint: RGBColor
  public var shadowTint: RGBColor
  public var accent: RGBColor
  public var textPrimary: RGBColor
  public var textSecondary: RGBColor

  public var colorScheme: ColorScheme {
    isDarkAppearance ? .dark : .light
  }
}
