import SwiftUI

struct ContentView: View {
  @Bindable var store: RitualStore
  var engine: FocusTimerEngine
  var tiltController: TiltMotionController

  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    Group {
      if store.hasCompletedOnboarding {
        SolisWorkspaceView(
          store: store,
          engine: engine,
          tiltController: tiltController
        )
        .transition(.opacity)
      } else {
        OnboardingFlowView(
          store: store,
          engine: engine,
          tiltController: tiltController
        ) {
          withAnimation(.smooth(duration: 0.6)) {
            store.hasCompletedOnboarding = true
          }
        }
        .transition(.opacity)
      }
    }
    .animation(.smooth(duration: 0.55), value: store.hasCompletedOnboarding)
    .onAppear {
      tiltController.start()
      if let active = store.currentRitual, engine.phase == .idle {
        engine.selectRitual(active)
      }
      engine.onSessionCompleted = { session in
        store.recordSession(session)
      }
    }
    .onChange(of: store.rituals) { _, _ in
      SolisShortcuts.updateAppShortcutParameters()
    }
    .onChange(of: scenePhase) { _, newPhase in
      switch newPhase {
      case .active:
        engine.refresh()
        tiltController.start()
      case .background:
        tiltController.stop()
      default:
        break
      }
    }
  }
}