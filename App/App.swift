import AppIntents
import SwiftUI

@main
struct SolisApp: App {
  @State private var store: RitualStore
  @State private var engine: FocusTimerEngine
  @State private var tiltController: TiltMotionController

  init() {
    let ritualStore = RitualStore()
    let timerEngine = FocusTimerEngine(defaultMinutes: ritualStore.currentRitual?.durationMinutes ?? 25)
    let tilt = TiltMotionController()

    AppDependencyManager.shared.add(dependency: ritualStore)
    AppDependencyManager.shared.add(dependency: timerEngine)

    _store = State(initialValue: ritualStore)
    _engine = State(initialValue: timerEngine)
    _tiltController = State(initialValue: tilt)
  }

  var body: some Scene {
    WindowGroup {
      ContentView(
        store: store,
        engine: engine,
        tiltController: tiltController
      )
    }
  }
}