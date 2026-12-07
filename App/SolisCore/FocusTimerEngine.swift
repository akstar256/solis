import Foundation
import Observation

@Observable
@MainActor
public final class FocusTimerEngine {
  public enum Phase: String, Equatable, Sendable {
    case idle
    case running
    case paused
    case completed
  }

  public enum CompletionAction: Sendable {
    case restFiveMinutes
    case resetToPlanned
  }

  public private(set) var phase: Phase = .idle
  public private(set) var targetDuration: TimeInterval
  public private(set) var elapsed: TimeInterval = 0
  public private(set) var activeRitual: FocusRitual?
  public private(set) var isRestSession: Bool = false
  public private(set) var completionCount: Int = 0
  public private(set) var sessionStartedAt: Date?

  public var onSessionCompleted: ((FocusSession) -> Void)?

  @ObservationIgnored
  private let monotonicNow: @Sendable () -> ContinuousClock.Instant
  @ObservationIgnored
  private let wallNow: @Sendable () -> Date
  @ObservationIgnored
  private let solarCalculator = SolarPositionCalculator()

  @ObservationIgnored
  private var runStartInstant: ContinuousClock.Instant?
  @ObservationIgnored
  private var accumulatedElapsed: TimeInterval = 0
  @ObservationIgnored
  private var plannedMinutesBaseline: Int
  @ObservationIgnored
  private var watcherTask: Task<Void, Never>?

  public init(
    defaultMinutes: Int = 25,
    monotonicNow: @escaping @Sendable () -> ContinuousClock.Instant = { ContinuousClock.now },
    wallNow: @escaping @Sendable () -> Date = { Date.now }
  ) {
    let clamped = min(max(defaultMinutes, 5), 120)
    self.plannedMinutesBaseline = clamped
    self.targetDuration = TimeInterval(clamped * 60)
    self.monotonicNow = monotonicNow
    self.wallNow = wallNow
  }

  public var remaining: TimeInterval {
    max(0, targetDuration - elapsed)
  }

  public var progress: Double {
    guard targetDuration > 0 else { return 0 }
    return min(max(elapsed / targetDuration, 0), 1)
  }

  public var targetMinutes: Int {
    Int((targetDuration / 60.0).rounded())
  }

  public var formattedRemaining: String {
    let totalSeconds = Int(ceil(remaining))
    let hours = totalSeconds / 3600
    let minutes = (totalSeconds % 3600) / 60
    let seconds = totalSeconds % 60
    if hours > 0 {
      return String(format: "%d:%02d:%02d", hours, minutes, seconds)
    }
    return String(format: "%02d:%02d", minutes, seconds)
  }

  public func setDuration(minutes: Int) {
    let clamped = min(max(minutes, 5), 120)
    plannedMinutesBaseline = clamped
    if phase == .idle {
      targetDuration = TimeInterval(clamped * 60)
      elapsed = 0
      accumulatedElapsed = 0
    }
  }

  public func selectRitual(_ ritual: FocusRitual?) {
    activeRitual = ritual
    if let ritual, phase == .idle {
      isRestSession = false
      setDuration(minutes: ritual.durationMinutes)
    }
  }

  public func start(ritual: FocusRitual? = nil) {
    if let ritual {
      activeRitual = ritual
      plannedMinutesBaseline = ritual.durationMinutes
      targetDuration = TimeInterval(ritual.durationMinutes * 60)
    }
    isRestSession = false
    accumulatedElapsed = 0
    elapsed = 0
    sessionStartedAt = wallNow()
    runStartInstant = monotonicNow()
    phase = .running
    startWatcher()
  }

  public func pause() {
    guard phase == .running else { return }
    refresh()
    if phase == .running {
      accumulatedElapsed = elapsed
      runStartInstant = nil
      phase = .paused
      watcherTask?.cancel()
      watcherTask = nil
    }
  }

  public func resume() {
    guard phase == .paused else { return }
    runStartInstant = monotonicNow()
    phase = .running
    startWatcher()
  }

  public func togglePause() {
    switch phase {
    case .idle:
      start(ritual: activeRitual)
    case .running:
      pause()
    case .paused:
      resume()
    case .completed:
      acknowledgeCompletion(.resetToPlanned)
    }
  }

  public func extend(byMinutes minutes: Int) {
    guard minutes > 0 else { return }
    let additionalSeconds = TimeInterval(minutes * 60)
    targetDuration = min(targetDuration + additionalSeconds, 180 * 60)
    if phase == .completed {
      accumulatedElapsed = elapsed
      runStartInstant = monotonicNow()
      phase = .running
      startWatcher()
    }
  }

  public func reset(recordPartialIfMeaningful: Bool = false) {
    refresh()
    if recordPartialIfMeaningful, phase == .running || phase == .paused, elapsed >= 60, !isRestSession {
      emitSessionRecord(didCompleteFully: false)
    }
    watcherTask?.cancel()
    watcherTask = nil
    runStartInstant = nil
    accumulatedElapsed = 0
    elapsed = 0
    sessionStartedAt = nil
    isRestSession = false
    let baseline = activeRitual?.durationMinutes ?? plannedMinutesBaseline
    targetDuration = TimeInterval(baseline * 60)
    phase = .idle
  }

  public func completeNow() {
    guard phase == .running || phase == .paused else { return }
    refresh()
    elapsed = targetDuration
    accumulatedElapsed = targetDuration
    finishSession()
  }

  public func acknowledgeCompletion(_ action: CompletionAction) {
    watcherTask?.cancel()
    watcherTask = nil
    runStartInstant = nil
    accumulatedElapsed = 0
    elapsed = 0
    switch action {
    case .restFiveMinutes:
      isRestSession = true
      targetDuration = 5 * 60
      sessionStartedAt = wallNow()
      runStartInstant = monotonicNow()
      phase = .running
      startWatcher()
    case .resetToPlanned:
      isRestSession = false
      sessionStartedAt = nil
      let baseline = activeRitual?.durationMinutes ?? plannedMinutesBaseline
      targetDuration = TimeInterval(baseline * 60)
      phase = .idle
    }
  }

  public func refresh() {
    guard phase == .running, let startInstant = runStartInstant else { return }
    let delta = startInstant.duration(to: monotonicNow())
    let deltaSeconds = max(0, Double(delta.components.seconds) + Double(delta.components.attoseconds) / 1e18)
    let total = accumulatedElapsed + deltaSeconds
    if total >= targetDuration {
      elapsed = targetDuration
      accumulatedElapsed = targetDuration
      finishSession()
    } else {
      elapsed = total
    }
  }

  private func finishSession() {
    watcherTask?.cancel()
    watcherTask = nil
    runStartInstant = nil
    phase = .completed
    completionCount += 1
    if !isRestSession {
      emitSessionRecord(didCompleteFully: true)
    }
  }

  private func emitSessionRecord(didCompleteFully: Bool) {
    let endDate = wallNow()
    let startDate = sessionStartedAt ?? endDate.addingTimeInterval(-elapsed)
    let hour = solarCalculator.fractionalHour(from: startDate)
    let solarPhase = solarCalculator.phase(forSolarHour: hour)
    let session = FocusSession(
      ritualID: activeRitual?.id,
      ritualTitle: activeRitual?.title ?? "Free Focus",
      sculpture: activeRitual?.sculpture ?? .helios,
      plannedDurationSeconds: targetDuration,
      completedDurationSeconds: elapsed,
      startedAt: startDate,
      endedAt: endDate,
      solarPhase: solarPhase,
      didCompleteFully: didCompleteFully
    )
    onSessionCompleted?(session)
  }

  private func startWatcher() {
    watcherTask?.cancel()
    watcherTask = Task { [weak self] in
      while !Task.isCancelled {
        try? await Task.sleep(for: .milliseconds(200))
        guard !Task.isCancelled, let self else { return }
        self.refresh()
        if self.phase != .running {
          return
        }
      }
    }
  }
}
