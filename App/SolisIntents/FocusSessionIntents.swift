import AppIntents
import Foundation
import SwiftUI

public struct StartFocusRitualIntent: AppIntent, UndoableIntent {
  public static let title: LocalizedStringResource = "Start Focus Ritual"
  public static let description = IntentDescription("Begins a focus session with a chosen ritual and displays live controls.")
  public static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }

  @Parameter(title: "Ritual")
  public var ritual: RitualEntity

  @Dependency private var store: RitualStore
  @Dependency private var engine: FocusTimerEngine

  public init() {}

  public init(ritual: RitualEntity) {
    self.ritual = ritual
  }

  @MainActor
  public func perform() async throws -> some IntentResult & ReturnsValue<RitualEntity> & ShowsSnippetIntent & ProvidesDialog {
    let previousRitualID = store.activeRitualID
    let previousSculpture = store.selectedSculpture

    guard let matched = store.activeRituals.first(where: { $0.id == ritual.id }) else {
      throw IntentError.ritualNotFound
    }

    store.activeRitualID = matched.id
    store.selectedSculpture = matched.sculpture
    store.selectedSoundscape = matched.soundscape
    store.isSoundscapeEnabled = matched.soundscape != .none
    engine.start(ritual: matched)

    let capturedEngine = engine
    let capturedStore = store
    undoManager?.registerUndo(withTarget: capturedEngine) { targetEngine in
      targetEngine.reset(recordPartialIfMeaningful: false)
      capturedStore.activeRitualID = previousRitualID
      capturedStore.selectedSculpture = previousSculpture
    }

    return .result(
      value: ritual,
      dialog: "Started \(matched.title) for \(matched.durationMinutes) minutes.",
      snippetIntent: CurrentFocusSnippetIntent()
    )
  }

  public enum IntentError: Error, CustomLocalizedStringResourceConvertible {
    case ritualNotFound

    public var localizedStringResource: LocalizedStringResource {
      switch self {
      case .ritualNotFound:
        "That focus ritual is no longer active."
      }
    }
  }
}

public struct CurrentFocusSnippetIntent: SnippetIntent {
  public static let title: LocalizedStringResource = "Current Focus Status"

  @Dependency private var store: RitualStore
  @Dependency private var engine: FocusTimerEngine

  public init() {}

  @MainActor
  public func perform() async throws -> some IntentResult & ShowsSnippetView {
    engine.refresh()
    let title = store.currentRitual?.title ?? "Free Focus"
    let remaining = engine.formattedRemaining
    let phase = engine.phase
    let sculpture = store.selectedSculpture

    return .result(
      view: CurrentFocusSnippetView(
        ritualTitle: title,
        formattedRemaining: remaining,
        phase: phase,
        sculpture: sculpture
      )
    )
  }
}

public struct TogglePauseFocusIntent: AppIntent {
  public static let title: LocalizedStringResource = "Pause or Resume Focus"
  public static var supportedModes: IntentModes { .background }

  @Dependency private var engine: FocusTimerEngine

  public init() {}

  @MainActor
  public func perform() async throws -> some IntentResult {
    engine.togglePause()
    return .result()
  }
}

public struct ExtendFocusFiveMinutesIntent: AppIntent {
  public static let title: LocalizedStringResource = "Add 5 Minutes"
  public static var supportedModes: IntentModes { .background }

  @Dependency private var engine: FocusTimerEngine

  public init() {}

  @MainActor
  public func perform() async throws -> some IntentResult {
    engine.extend(byMinutes: 5)
    return .result()
  }
}

public struct CurrentFocusSnippetView: View {
  public var ritualTitle: String
  public var formattedRemaining: String
  public var phase: FocusTimerEngine.Phase
  public var sculpture: SculptureStyle

  public var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(spacing: 10) {
        Image(systemName: sculpture.symbolName)
          .font(.title3)
          .foregroundStyle(.tint)

        VStack(alignment: .leading, spacing: 2) {
          Text(ritualTitle)
            .font(.headline)
          Text(sculpture.localizedTitle)
            .font(.caption)
            .foregroundStyle(.secondary)
        }

        Spacer()

        Text(formattedRemaining)
          .font(.title2.weight(.semibold))
          .fontDesign(.rounded)
          .monospacedDigit()
      }

      HStack(spacing: 10) {
        Button(intent: TogglePauseFocusIntent()) {
          Label(
            phase == .running ? "Pause" : (phase == .paused ? "Resume" : "Start"),
            systemImage: phase == .running ? "pause.fill" : "play.fill"
          )
          .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)

        Button(intent: ExtendFocusFiveMinutesIntent()) {
          Text("+5m")
            .monospacedDigit()
            .frame(minWidth: 56)
        }
        .buttonStyle(.bordered)
      }
    }
    .padding(16)
  }
}
