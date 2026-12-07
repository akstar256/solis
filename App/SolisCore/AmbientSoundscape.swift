import Foundation

public enum AmbientSoundscape: String, CaseIterable, Codable, Sendable, Identifiable {
  case none
  case rain
  case hearth
  case wind

  public var id: String { rawValue }

  public var localizedTitle: LocalizedStringResource {
    switch self {
    case .none:
      "Silence"
    case .rain:
      "Soft Rain"
    case .hearth:
      "Warm Hearth"
    case .wind:
      "Alpine Wind"
    }
  }

  public var symbolName: String {
    switch self {
    case .none:
      "speaker.slash"
    case .rain:
      "cloud.rain"
    case .hearth:
      "flame"
    case .wind:
      "wind"
    }
  }
}
