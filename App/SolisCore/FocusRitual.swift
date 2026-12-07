import CoreTransferable
import Foundation
import UniformTypeIdentifiers

public struct FocusRitual: Identifiable, Codable, Equatable, Hashable, Sendable {
  public let id: UUID
  public var title: String
  public var durationMinutes: Int
  public var sculpture: SculptureStyle
  public var soundscape: AmbientSoundscape
  public var symbolName: String
  public var isArchived: Bool

  public init(
    id: UUID = UUID(),
    title: String,
    durationMinutes: Int,
    sculpture: SculptureStyle,
    soundscape: AmbientSoundscape = .none,
    symbolName: String = "circle.hexagongrid",
    isArchived: Bool = false
  ) {
    self.id = id
    self.title = title
    self.durationMinutes = min(max(durationMinutes, 5), 120)
    self.sculpture = sculpture
    self.soundscape = soundscape
    self.symbolName = symbolName
    self.isArchived = isArchived
  }

  public static var presets: [FocusRitual] {
    [
      FocusRitual(
        id: UUID(uuidString: "A1000001-0000-4000-8000-000000000001")!,
        title: "Deep Study",
        durationMinutes: 45,
        sculpture: .helios,
        soundscape: .none,
        symbolName: "book.closed"
      ),
      FocusRitual(
        id: UUID(uuidString: "A1000001-0000-4000-8000-000000000002")!,
        title: "Studio Craft",
        durationMinutes: 60,
        sculpture: .vitro,
        soundscape: .hearth,
        symbolName: "pencil.and.ruler"
      ),
      FocusRitual(
        id: UUID(uuidString: "A1000001-0000-4000-8000-000000000003")!,
        title: "Quiet Reading",
        durationMinutes: 25,
        sculpture: .tide,
        soundscape: .rain,
        symbolName: "eyeglasses"
      ),
      FocusRitual(
        id: UUID(uuidString: "A1000001-0000-4000-8000-000000000004")!,
        title: "Morning Pages",
        durationMinutes: 15,
        sculpture: .helios,
        soundscape: .wind,
        symbolName: "text.alignleft"
      )
    ]
  }

  public static let availableSymbols: [String] = [
    "book.closed",
    "pencil.and.ruler",
    "eyeglasses",
    "text.alignleft",
    "paintbrush.pointed",
    "pianokeys",
    "cup.and.saucer",
    "leaf",
    "circle.hexagongrid"
  ]
}

extension FocusRitual: Transferable {
  public static var transferRepresentation: some TransferRepresentation {
    CodableRepresentation(contentType: .solisFocusRitual)
  }
}

extension UTType {
  public static let solisFocusRitual = UTType(exportedAs: "app.bitrig.solis.ritual", conformingTo: .json)
}
