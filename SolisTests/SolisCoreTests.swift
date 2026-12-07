import Foundation
import Testing
@testable import Solis

@Suite("Solar Position Calculator")
struct SolarPositionCalculatorTests {
  private let calculator = SolarPositionCalculator()

  @Test(arguments: [
    (0.0, SolarPhase.night, true),
    (5.5, SolarPhase.dawn, false),
    (8.5, SolarPhase.morning, false),
    (12.5, SolarPhase.zenith, false),
    (17.5, SolarPhase.goldenHour, false),
    (19.8, SolarPhase.dusk, true),
    (22.5, SolarPhase.night, true)
  ])
  func solarPhaseAndAppearanceMatchTimeOfDay(
    hour: Double,
    expectedPhase: SolarPhase,
    expectedDark: Bool
  ) {
    let palette = calculator.palette(forSolarHour: hour)
    #expect(palette.phase == expectedPhase)
    #expect(palette.isDarkAppearance == expectedDark)
  }

  @Test(arguments: [0.0, 3.0, 5.5, 8.5, 12.5, 17.5, 19.8, 22.0, 23.9])
  func textContrastMeetsWCAGAA(hour: Double) {
    let palette = calculator.palette(forSolarHour: hour)
    let ratioOnPrimary = palette.textPrimary.contrastRatio(against: palette.canvasPrimary)
    let ratioOnSecondary = palette.textPrimary.contrastRatio(against: palette.canvasSecondary)
    #expect(ratioOnPrimary >= 4.5)
    #expect(ratioOnSecondary >= 4.5)
  }

  @Test func solarElevationPeaksNearMiddayAndDipsAtMidnight() {
    let noon = calculator.palette(forSolarHour: 12.5)
    let midnight = calculator.palette(forSolarHour: 0.5)
    #expect(noon.elevation > 0.9)
    #expect(midnight.elevation < -0.9)
  }
}

@Suite("Focus Timer Engine")
@MainActor
struct FocusTimerEngineTests {
  @Test func durationClampsAndUpdatesIdleRemaining() {
    let engine = FocusTimerEngine(defaultMinutes: 25)
    #expect(engine.targetMinutes == 25)
    #expect(engine.formattedRemaining == "25:00")

    engine.setDuration(minutes: 2)
    #expect(engine.targetMinutes == 5)

    engine.setDuration(minutes: 200)
    #expect(engine.targetMinutes == 120)
  }

  @Test func monotonicClockProgressionPauseResumeAndCompletion() {
    final class FakeClock: @unchecked Sendable {
      var current: ContinuousClock.Instant = .now
    }
    let clock = FakeClock()
    var recordedSessions: [FocusSession] = []

    let engine = FocusTimerEngine(
      defaultMinutes: 10,
      monotonicNow: { clock.current },
      wallNow: { Date(timeIntervalSince1970: 1_700_000_000) }
    )
    engine.onSessionCompleted = { recordedSessions.append($0) }

    engine.start()
    #expect(engine.phase == .running)

    clock.current = clock.current.advanced(by: .seconds(120))
    engine.refresh()
    #expect(abs(engine.elapsed - 120) < 0.01)
    #expect(abs(engine.remaining - 480) < 0.01)

    engine.pause()
    #expect(engine.phase == .paused)

    // Advancing clock while paused must not advance elapsed time.
    clock.current = clock.current.advanced(by: .seconds(300))
    engine.refresh()
    #expect(abs(engine.elapsed - 120) < 0.01)

    engine.resume()
    #expect(engine.phase == .running)

    clock.current = clock.current.advanced(by: .seconds(480))
    engine.refresh()
    #expect(engine.phase == .completed)
    #expect(engine.completionCount == 1)
    #expect(recordedSessions.count == 1)
    #expect(recordedSessions.first?.didCompleteFully == true)
  }

  @Test func extendCompletedSessionResumesRunning() {
    final class FakeClock: @unchecked Sendable {
      var current: ContinuousClock.Instant = .now
    }
    let clock = FakeClock()
    let engine = FocusTimerEngine(defaultMinutes: 5, monotonicNow: { clock.current })

    engine.start()
    clock.current = clock.current.advanced(by: .seconds(300))
    engine.refresh()
    #expect(engine.phase == .completed)

    engine.extend(byMinutes: 5)
    #expect(engine.phase == .running)
    #expect(engine.targetMinutes == 10)
    #expect(abs(engine.remaining - 300) < 0.01)
  }
}

@Suite("Ritual Store Persistence & Reordering")
@MainActor
struct RitualStoreTests {
  private func makeTempStorageURL() -> URL {
    URL.temporaryDirectory
      .appendingPathComponent("SolisTests-\(UUID().uuidString)", isDirectory: true)
      .appendingPathComponent("state.json")
  }

  @Test func reorderAndPersistenceRoundTrip() throws {
    let url = makeTempStorageURL()
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

    let store = RitualStore(storageURL: url)
    #expect(store.activeRituals.count == 4)

    let lastID = try #require(store.activeRituals.last?.id)
    let firstID = try #require(store.activeRituals.first?.id)

    store.applyReorder(sources: [lastID], before: firstID)
    #expect(store.activeRituals.first?.id == lastID)

    store.hasCompletedOnboarding = true
    store.selectedSculpture = .vitro
    store.selectedSoundscape = .rain

    let reloaded = RitualStore(storageURL: url)
    #expect(reloaded.hasCompletedOnboarding == true)
    #expect(reloaded.selectedSculpture == .vitro)
    #expect(reloaded.selectedSoundscape == .rain)
    #expect(reloaded.activeRituals.first?.id == lastID)
  }

  @Test func archiveAndDuplicateRitual() throws {
    let url = makeTempStorageURL()
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

    let store = RitualStore(storageURL: url)
    let first = try #require(store.activeRituals.first)
    store.duplicateRitual(first)
    #expect(store.activeRituals.count == 5)

    store.archiveRitual(id: first.id)
    #expect(store.activeRituals.count == 4)
    #expect(store.archivedRituals.count == 1)
  }
}
