import AppIntents

public enum SculptureAppEnum: String, AppEnum, Sendable {
  case helios
  case vitro
  case tide

  public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Time Sculpture"

  public static let caseDisplayRepresentations: [SculptureAppEnum: DisplayRepresentation] = [
    .helios: DisplayRepresentation(title: "Helios Sundial", image: .init(systemName: "sun.max")),
    .vitro: DisplayRepresentation(title: "Vitro Hourglass", image: .init(systemName: "hourglass")),
    .tide: DisplayRepresentation(title: "Tide Horizon", image: .init(systemName: "water.waves"))
  ]

  public init(sculpture: SculptureStyle) {
    switch sculpture {
    case .helios: self = .helios
    case .vitro: self = .vitro
    case .tide: self = .tide
    }
  }

  public var sculptureStyle: SculptureStyle {
    switch self {
    case .helios: .helios
    case .vitro: .vitro
    case .tide: .tide
    }
  }
}
