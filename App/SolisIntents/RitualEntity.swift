import AppIntents
import CoreSpotlight
import Foundation

public struct RitualEntity: AppEntity, IndexedEntity, Sendable {
  public let id: UUID

  @Property(title: "Title", indexingKey: \.title)
  public var title: String

  @Property(title: "Duration (Minutes)")
  public var durationMinutes: Int

  @Property(title: "Sculpture")
  public var sculpture: SculptureAppEnum

  @Property(title: "Symbol")
  public var symbolName: String

  @ComputedProperty(title: "Summary", indexingKey: \.contentDescription)
  public var summary: String {
    "\(durationMinutes) minutes · \(sculpture.rawValue.capitalized)"
  }

  public static let typeDisplayRepresentation: TypeDisplayRepresentation = TypeDisplayRepresentation(
    name: "Focus Ritual",
    numericFormat: "\(placeholder: .int) focus rituals"
  )

  public static let defaultQuery = RitualEntityQuery()

  public var displayRepresentation: DisplayRepresentation {
    DisplayRepresentation(
      title: "\(title)",
      subtitle: "\(durationMinutes) min",
      image: .init(systemName: symbolName)
    )
  }

  public init(ritual: FocusRitual) {
    self.id = ritual.id
    self.title = ritual.title
    self.durationMinutes = ritual.durationMinutes
    self.sculpture = SculptureAppEnum(sculpture: ritual.sculpture)
    self.symbolName = ritual.symbolName
  }
}

public struct RitualEntityQuery: EntityStringQuery, IndexedEntityQuery {
  @Dependency private var store: RitualStore

  public init() {}

  public func entities(for identifiers: [UUID]) async throws -> [RitualEntity] {
    let idSet = Set(identifiers)
    return await MainActor.run {
      store.activeRituals
        .filter { idSet.contains($0.id) }
        .map(RitualEntity.init(ritual:))
    }
  }

  public func entities(matching string: String) async throws -> [RitualEntity] {
    let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
    return await MainActor.run {
      let candidates = store.activeRituals
      if trimmed.isEmpty {
        return candidates.map(RitualEntity.init(ritual:))
      }
      return candidates
        .filter { $0.title.localizedCaseInsensitiveContains(trimmed) }
        .map(RitualEntity.init(ritual:))
    }
  }

  public func suggestedEntities() async throws -> [RitualEntity] {
    await MainActor.run {
      store.activeRituals.map(RitualEntity.init(ritual:))
    }
  }

  public func reindexEntities(
    for identifiers: [UUID],
    indexDescription: CSSearchableIndexDescription
  ) async throws {
    let matched = try await entities(for: identifiers)
    try await CSSearchableIndex.default().indexAppEntities(matched)
  }

  public func reindexAllEntities(
    indexDescription: CSSearchableIndexDescription
  ) async throws {
    let all = try await suggestedEntities()
    try await CSSearchableIndex.default().indexAppEntities(all)
  }
}
