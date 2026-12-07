import Foundation

public struct FocusSession: Identifiable, Codable, Equatable, Sendable {
  public let id: UUID
  public var ritualID: UUID?
  public var ritualTitle: String
  public var sculpture: SculptureStyle
  public var plannedDurationSeconds: TimeInterval
  public var completedDurationSeconds: TimeInterval
  public var startedAt: Date
  public var endedAt: Date
  public var solarPhase: SolarPhase
  public var didCompleteFully: Bool

  public init(
    id: UUID = UUID(),
    ritualID: UUID? = nil,
    ritualTitle: String,
    sculpture: SculptureStyle,
    plannedDurationSeconds: TimeInterval,
    completedDurationSeconds: TimeInterval,
    startedAt: Date,
    endedAt: Date,
    solarPhase: SolarPhase,
    didCompleteFully: Bool
  ) {
    self.id = id
    self.ritualID = ritualID
    self.ritualTitle = ritualTitle
    self.sculpture = sculpture
    self.plannedDurationSeconds = max(0, plannedDurationSeconds)
    self.completedDurationSeconds = max(0, completedDurationSeconds)
    self.startedAt = startedAt
    self.endedAt = endedAt
    self.solarPhase = solarPhase
    self.didCompleteFully = didCompleteFully
  }

  public var completedMinutes: Int {
    Int((completedDurationSeconds / 60.0).rounded())
  }
}
