import Foundation

public enum SculptureStyle: String, CaseIterable, Codable, Sendable, Identifiable {
  case helios
  case vitro
  case tide

  public var id: String { rawValue }

  public var localizedTitle: LocalizedStringResource {
    switch self {
    case .helios:
      "Helios Sundial"
    case .vitro:
      "Vitro Hourglass"
    case .tide:
      "Tide Horizon"
    }
  }

  public var localizedMaterialSubtitle: LocalizedStringResource {
    switch self {
    case .helios:
      "Carved travertine & feathered gnomon shadow"
    case .vitro:
      "Blown optical glass & luminous caustics"
    case .tide:
      "Layered coastal swell & atmospheric scatter"
    }
  }

  public var symbolName: String {
    switch self {
    case .helios:
      "sun.max"
    case .vitro:
      "hourglass"
    case .tide:
      "water.waves"
    }
  }
}
