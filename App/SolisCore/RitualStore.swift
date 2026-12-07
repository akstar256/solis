import Foundation
import Observation

@Observable
@MainActor
public final class RitualStore {
  public struct Snapshot: Codable, Sendable {
    public var rituals: [FocusRitual]
    public var sessions: [FocusSession]
    public var selectedSculpture: SculptureStyle
    public var selectedSoundscape: AmbientSoundscape
    public var isSoundscapeEnabled: Bool
    public var isSoundEffectsEnabled: Bool
    public var hasCompletedOnboarding: Bool
    public var solarHourOverride: Double?
    public var activeRitualID: UUID?
  }

  public var rituals: [FocusRitual]
  public var sessions: [FocusSession]
  public var selectedSculpture: SculptureStyle {
    didSet { persist() }
  }
  public var selectedSoundscape: AmbientSoundscape {
    didSet { persist() }
  }
  public var isSoundscapeEnabled: Bool {
    didSet { persist() }
  }
  public var isSoundEffectsEnabled: Bool {
    didSet { persist() }
  }
  public var hasCompletedOnboarding: Bool {
    didSet { persist() }
  }
  public var solarHourOverride: Double? {
    didSet { persist() }
  }
  public var activeRitualID: UUID? {
    didSet { persist() }
  }

  @ObservationIgnored
  private let storageURL: URL

  public init(storageURL: URL = RitualStore.defaultStorageURL()) {
    self.storageURL = storageURL
    if let loaded = Self.load(from: storageURL) {
      self.rituals = loaded.rituals
      self.sessions = loaded.sessions
      self.selectedSculpture = loaded.selectedSculpture
      self.selectedSoundscape = loaded.selectedSoundscape
      self.isSoundscapeEnabled = loaded.isSoundscapeEnabled
      self.isSoundEffectsEnabled = loaded.isSoundEffectsEnabled
      self.hasCompletedOnboarding = loaded.hasCompletedOnboarding
      self.solarHourOverride = loaded.solarHourOverride
      self.activeRitualID = loaded.activeRitualID
    } else {
      self.rituals = FocusRitual.presets
      self.sessions = []
      self.selectedSculpture = .helios
      self.selectedSoundscape = .none
      self.isSoundscapeEnabled = false
      self.isSoundEffectsEnabled = true
      self.hasCompletedOnboarding = false
      self.solarHourOverride = nil
      self.activeRitualID = FocusRitual.presets.first?.id
    }
  }

  public var activeRituals: [FocusRitual] {
    rituals.filter { !$0.isArchived }
  }

  public var archivedRituals: [FocusRitual] {
    rituals.filter { $0.isArchived }
  }

  public var currentRitual: FocusRitual? {
    guard let activeRitualID else { return nil }
    return activeRituals.first { $0.id == activeRitualID }
  }

  public func addRitual(_ ritual: FocusRitual) {
    rituals.append(ritual)
    persist()
  }

  public func updateRitual(_ updated: FocusRitual) {
    guard let index = rituals.firstIndex(where: { $0.id == updated.id }) else { return }
    rituals[index] = updated
    persist()
  }

  public func duplicateRitual(_ ritual: FocusRitual) {
    let copy = FocusRitual(
      title: "\(ritual.title) Copy",
      durationMinutes: ritual.durationMinutes,
      sculpture: ritual.sculpture,
      soundscape: ritual.soundscape,
      symbolName: ritual.symbolName,
      isArchived: false
    )
    if let index = rituals.firstIndex(where: { $0.id == ritual.id }) {
      rituals.insert(copy, at: index + 1)
    } else {
      rituals.append(copy)
    }
    persist()
  }

  public func archiveRitual(id: UUID) {
    guard let index = rituals.firstIndex(where: { $0.id == id }) else { return }
    rituals[index].isArchived = true
    if activeRitualID == id {
      activeRitualID = activeRituals.first?.id
    }
    persist()
  }

  public func unarchiveRitual(id: UUID) {
    guard let index = rituals.firstIndex(where: { $0.id == id }) else { return }
    rituals[index].isArchived = false
    persist()
  }

  public func deleteRitual(id: UUID) {
    rituals.removeAll { $0.id == id }
    if activeRitualID == id {
      activeRitualID = activeRituals.first?.id
    }
    persist()
  }

  public func applyReorder(sources: [UUID], before destinationID: UUID?) {
    let movingSet = Set(sources)
    guard !movingSet.isEmpty else { return }

    var active = activeRituals
    var moved: [FocusRitual] = []
    moved.reserveCapacity(movingSet.count)
    active.removeAll { ritual in
      guard movingSet.contains(ritual.id) else { return false }
      moved.append(ritual)
      return true
    }

    if let destinationID, let targetIndex = active.firstIndex(where: { $0.id == destinationID }) {
      active.insert(contentsOf: moved, at: targetIndex)
    } else {
      active.append(contentsOf: moved)
    }

    rituals = active + archivedRituals
    persist()
  }

  public func replaceActiveRitualsWithOnboardingSelection(_ selected: [FocusRitual]) {
    guard !selected.isEmpty else { return }
    let selectedIDs = Set(selected.map(\.id))
    let remainingPresets = rituals.filter { !selectedIDs.contains($0.id) }
    rituals = selected + remainingPresets
    activeRitualID = selected.first?.id
    if let first = selected.first {
      selectedSculpture = first.sculpture
      selectedSoundscape = first.soundscape
      isSoundscapeEnabled = first.soundscape != .none
    }
    persist()
  }

  public func recordSession(_ session: FocusSession) {
    sessions.insert(session, at: 0)
    persist()
  }

  public func sessions(on day: Date, calendar: Calendar = .current) -> [FocusSession] {
    sessions.filter { calendar.isDate($0.startedAt, inSameDayAs: day) }
  }

  public func dailyLightMinutes(
    days: Int = 14,
    referenceDate: Date = .now,
    calendar: Calendar = .current
  ) -> [(date: Date, minutes: Int)] {
    let startOfToday = calendar.startOfDay(for: referenceDate)
    return (0..<days).reversed().compactMap { offset in
      guard let day = calendar.date(byAdding: .day, value: -offset, to: startOfToday) else { return nil }
      let daySessions = sessions(on: day, calendar: calendar)
      let totalSeconds = daySessions.reduce(0.0) { $0 + $1.completedDurationSeconds }
      return (date: day, minutes: Int((totalSeconds / 60.0).rounded()))
    }
  }

  public func totalMinutesToday(referenceDate: Date = .now, calendar: Calendar = .current) -> Int {
    let todaySessions = sessions(on: referenceDate, calendar: calendar)
    let totalSeconds = todaySessions.reduce(0.0) { $0 + $1.completedDurationSeconds }
    return Int((totalSeconds / 60.0).rounded())
  }

  public func resetOnboarding() {
    hasCompletedOnboarding = false
  }

  public func persist() {
    let snapshot = Snapshot(
      rituals: rituals,
      sessions: sessions,
      selectedSculpture: selectedSculpture,
      selectedSoundscape: selectedSoundscape,
      isSoundscapeEnabled: isSoundscapeEnabled,
      isSoundEffectsEnabled: isSoundEffectsEnabled,
      hasCompletedOnboarding: hasCompletedOnboarding,
      solarHourOverride: solarHourOverride,
      activeRitualID: activeRitualID
    )
    do {
      let directory = storageURL.deletingLastPathComponent()
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let encoder = JSONEncoder()
      encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
      encoder.dateEncodingStrategy = .iso8601
      let data = try encoder.encode(snapshot)
      try data.write(to: storageURL, options: .atomic)
    } catch {
      // Persistence errors are non-fatal; in-memory state remains intact.
    }
  }

  public static func defaultStorageURL() -> URL {
    let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
      ?? URL.temporaryDirectory
    return appSupport.appendingPathComponent("Solis", isDirectory: true).appendingPathComponent("solis_state.json")
  }

  private static func load(from url: URL) -> Snapshot? {
    guard let data = try? Data(contentsOf: url) else { return nil }
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return try? decoder.decode(Snapshot.self, from: data)
  }
}
