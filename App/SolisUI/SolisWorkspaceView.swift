import SwiftUI

public struct SolisWorkspaceView: View {
  @Bindable public var store: RitualStore
  public var engine: FocusTimerEngine
  public var tiltController: TiltMotionController

  @State private var showDailyRhythm = false
  @State private var showLightLog = false
  @State private var showSettings = false
  @State private var showPencilPalette = false
  @State private var pencilAnchor: CGPoint = CGPoint(x: 240, y: 240)

  @State private var scrubberMinutes: Int = 25
  @State private var completionPulse: Double = 0
  @State private var isControlsReceded = false
  @State private var lastInteractionToken = UUID()
  @State private var haptics = HapticDetentEngine()

  @Namespace private var glassNamespace
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled

  private let solarCalculator = SolarPositionCalculator()

  public init(
    store: RitualStore,
    engine: FocusTimerEngine,
    tiltController: TiltMotionController
  ) {
    self.store = store
    self.engine = engine
    self.tiltController = tiltController
  }

  public var body: some View {
    TimelineView(.periodic(from: .now, by: 30)) { context in
      let palette = solarCalculator.palette(
        for: context.date,
        solarHourOverride: store.solarHourOverride
      )
      workspaceNavigationRoot(palette: palette)
    }
  }

  @ViewBuilder
  private func workspaceNavigationRoot(palette: SolarPalette) -> some View {
    NavigationStack {
      GeometryReader { proxy in
        workspaceCanvas(palette: palette, size: proxy.size)
      }
      .toolbar {
        workspaceToolbarContent
      }
      .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
    }
    .preferredColorScheme(palette.colorScheme)
    .tint(palette.accent.color)
    .modifier(WorkspaceSheetsModifier(
      store: store,
      engine: engine,
      tiltController: tiltController,
      palette: palette,
      showDailyRhythm: $showDailyRhythm,
      showLightLog: $showLightLog,
      showSettings: $showSettings
    ))
    .modifier(WorkspaceAudioObserversModifier(
      store: store,
      syncAudio: syncAudioConfiguration
    ))
    .onAppear {
      scrubberMinutes = engine.targetMinutes
      syncAudioConfiguration()
    }
    .onChange(of: engine.targetMinutes) { _, newMinutes in
      if engine.phase == .idle {
        scrubberMinutes = newMinutes
      }
    }
    .onChange(of: engine.phase) { _, newPhase in
      if newPhase == .running {
        scheduleControlsRecede()
      } else {
        withAnimation(.smooth(duration: 0.35)) {
          isControlsReceded = false
        }
      }
    }
    .onChange(of: engine.completionCount) { _, _ in
      handleSessionCompletion()
    }
    .task(id: lastInteractionToken) {
      guard engine.phase == .running, !voiceOverEnabled else { return }
      try? await Task.sleep(for: .seconds(4))
      guard !Task.isCancelled, engine.phase == .running else { return }
      withAnimation(.smooth(duration: 0.9)) {
        isControlsReceded = true
      }
    }
  }

  @ToolbarContentBuilder
  private var workspaceToolbarContent: some ToolbarContent {
    ToolbarItem(placement: .topBarLeading) {
      Button("Daily Rhythm", systemImage: "list.bullet.indent") {
        wakeControls()
        showDailyRhythm = true
      }
    }
    .visibilityPriority(.high)

    ToolbarItem(placement: .topBarTrailing) {
      Button("Light Log", systemImage: "sun.horizon") {
        wakeControls()
        showLightLog = true
      }
    }
    .visibilityPriority(.high)

    ToolbarItem(placement: .topBarTrailing) {
      Button("Studio", systemImage: "slider.horizontal.3") {
        wakeControls()
        showSettings = true
      }
    }
    .visibilityPriority(.low)

    ToolbarOverflowMenu {
      Button(
        store.isSoundscapeEnabled ? "Mute Soundscape" : "Play Soundscape",
        systemImage: store.isSoundscapeEnabled ? "speaker.wave.2" : "speaker.slash"
      ) {
        toggleSoundscape()
      }
      Button("Studio Preferences", systemImage: "slider.horizontal.3") {
        showSettings = true
      }
    }
  }

  @ViewBuilder
  private func workspaceCanvas(palette: SolarPalette, size: CGSize) -> some View {
    let isCompactWidth = horizontalSizeClass == .compact || size.width < 480
    let sculptureSize = min(size.width * (isCompactWidth ? 0.80 : 0.62), size.height * 0.56, 460)

    ZStack {
      RadialGradient(
        colors: [palette.canvasPrimary.color, palette.canvasSecondary.color],
        center: .center,
        startRadius: sculptureSize * 0.15,
        endRadius: max(size.width, size.height) * 0.78
      )
      .ignoresSafeArea()
      .animation(.smooth(duration: 0.75), value: palette.solarHour)

      VStack(spacing: isCompactWidth ? 18 : 26) {
        Spacer(minLength: 8)

        headerBlock(palette: palette, isCompact: isCompactWidth)
          .opacity(effectiveChromeOpacity)

        centralInstrumentStack(palette: palette, sculptureSize: sculptureSize)

        Spacer(minLength: 8)

        if engine.phase == .completed {
          completionCard(palette: palette)
            .transition(.scale(scale: 0.94).combined(with: .opacity))
        } else {
          bottomControlBar(palette: palette, isCompact: isCompactWidth)
            .opacity(effectiveChromeOpacity)
        }
      }
      .padding(.horizontal, isCompactWidth ? 16 : 32)
      .padding(.bottom, isCompactWidth ? 18 : 28)
      .frame(maxWidth: .infinity, maxHeight: .infinity)

      if showPencilPalette {
        PencilPaletteOverlay(
          anchorLocation: pencilAnchor,
          containerSize: size,
          currentSculpture: store.selectedSculpture,
          isSoundscapeEnabled: store.isSoundscapeEnabled,
          timerPhase: engine.phase,
          onCycleSculpture: { cycleSculpture() },
          onToggleSoundscape: { toggleSoundscape() },
          onTogglePause: { togglePrimaryTimer() },
          onExtendFiveMinutes: { engine.extend(byMinutes: 5) },
          onDismiss: {
            withAnimation(.snappy(duration: 0.22)) {
              showPencilPalette = false
            }
          }
        )
      }
    }
    .contentShape(Rectangle())
    .onContinuousHover { phase in
      switch phase {
      case .active(let point):
        tiltController.setPointerTilt(location: point, in: size)
        wakeControls()
      case .ended:
        tiltController.relaxPointerTilt()
      }
    }
    .onTapGesture {
      wakeControls()
    }
    .onPencilSqueeze { squeezePhase in
      if case .ended(let value) = squeezePhase {
        if let pose = value.hoverPose {
          pencilAnchor = pose.location
        } else {
          pencilAnchor = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
        }
        withAnimation(.spring(duration: 0.35, bounce: 0.25)) {
          showPencilPalette.toggle()
        }
        wakeControls()
      }
    }
    .onPencilDoubleTap { _ in
      cycleSculpture()
      wakeControls()
    }
  }

  @ViewBuilder
  private func centralInstrumentStack(palette: SolarPalette, sculptureSize: CGFloat) -> some View {
    let visualProgress = engine.phase == .idle
      ? Double(scrubberMinutes) / 120.0
      : engine.progress

    ZStack {
      SculptureCanvasView(
        style: store.selectedSculpture,
        progress: visualProgress,
        isRunning: engine.phase == .running,
        completionPulse: completionPulse,
        palette: palette,
        tilt: tiltController.tilt
      )
      .frame(width: sculptureSize, height: sculptureSize)

      TactileCircularScrubber(
        minutes: $scrubberMinutes,
        isInteractive: engine.phase == .idle,
        accentColor: palette.accent.color,
        trackColor: palette.textSecondary.color,
        isSoundEffectsEnabled: store.isSoundEffectsEnabled
      ) { updatedMinutes in
        engine.setDuration(minutes: updatedMinutes)
        if var active = store.currentRitual {
          active.durationMinutes = updatedMinutes
          store.updateRitual(active)
        }
        wakeControls()
      }
      .frame(width: sculptureSize, height: sculptureSize)
      .opacity(engine.phase == .idle ? 1.0 : 0.25)
      .animation(.smooth(duration: 0.35), value: engine.phase)

      centerTimeReadout(palette: palette, sculptureSize: sculptureSize)
        .allowsHitTesting(false)
    }
  }

  private var effectiveChromeOpacity: Double {
    if engine.phase != .running || voiceOverEnabled {
      return 1.0
    }
    return isControlsReceded ? 0.16 : 1.0
  }

  private func headerBlock(palette: SolarPalette, isCompact: Bool) -> some View {
    VStack(spacing: 4) {
      Text(engine.isRestSession ? "Quiet Rest" : (store.currentRitual?.title ?? "Free Focus"))
        .font(isCompact ? .title3.weight(.medium) : .title2.weight(.medium))
        .foregroundStyle(palette.textPrimary.color)
        .lineLimit(1)

      HStack(spacing: 6) {
        Image(systemName: palette.phase.symbolName)
        Text(palette.phase.localizedTitle)
        Text("·")
        Text(store.selectedSculpture.localizedTitle)
      }
      .font(.subheadline)
      .foregroundStyle(palette.textSecondary.color)
      .lineLimit(1)
    }
    .accessibilityElement(children: .combine)
  }

  private func centerTimeReadout(palette: SolarPalette, sculptureSize: CGFloat) -> some View {
    let fontSize = max(34, min(64, sculptureSize * 0.155))
    return VStack(spacing: 4) {
      Text(engine.formattedRemaining)
        .font(.system(size: fontSize, weight: .semibold, design: .rounded))
        .monospacedDigit()
        .contentTransition(.numericText(countsDown: true))
        .foregroundStyle(palette.textPrimary.color)
        .padding(.horizontal, 18)
        .padding(.vertical, 5)
        .background(
          Capsule()
            .fill(palette.canvasPrimary.color.opacity(store.selectedSculpture == .tide ? 0.68 : 0.72))
        )

      if engine.phase == .paused {
        Text("Paused")
          .font(.caption.weight(.medium))
          .foregroundStyle(palette.accent.color)
      }
    }
    .accessibilityElement(children: .combine)
    .accessibilityLabel("Remaining focus time")
    .accessibilityValue(engine.formattedRemaining)
  }

  private func bottomControlBar(palette: SolarPalette, isCompact: Bool) -> some View {
    GlassEffectContainer(spacing: 14) {
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 14) {
          sculptureSwitcherPill(palette: palette)
          primaryTransportPill(palette: palette)
          soundscapeTogglePill(palette: palette)
        }

        VStack(spacing: 12) {
          primaryTransportPill(palette: palette)
          HStack(spacing: 12) {
            sculptureSwitcherPill(palette: palette)
            soundscapeTogglePill(palette: palette)
          }
        }
      }
    }
    .animation(.spring(duration: 0.42, bounce: 0.22), value: engine.phase)
    .animation(.spring(duration: 0.42, bounce: 0.22), value: store.selectedSculpture)
  }

  private func primaryTransportPill(palette: SolarPalette) -> some View {
    HStack(spacing: 10) {
      Button {
        togglePrimaryTimer()
      } label: {
        Label(
          primaryActionTitle,
          systemImage: engine.phase == .running ? "pause.fill" : "play.fill"
        )
        .font(.body.weight(.semibold))
        .foregroundStyle(palette.textPrimary.color)
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
      }
      .buttonStyle(.plain)
      .glassEffect(.regular.interactive(), in: Capsule())
      .glassEffectID("primary-transport", in: glassNamespace)
      .glassEffectTransition(.matchedGeometry)
      .sensoryFeedback(.impact(weight: .medium), trigger: engine.phase)

      if engine.phase == .running || engine.phase == .paused {
        Button("+5m") {
          wakeControls()
          engine.extend(byMinutes: 5)
        }
        .font(.subheadline.weight(.medium).monospacedDigit())
        .foregroundStyle(palette.textPrimary.color)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: Capsule())
        .accessibilityLabel("Add five minutes")

        Button("End", systemImage: "stop.fill") {
          wakeControls()
          engine.reset(recordPartialIfMeaningful: true)
        }
        .labelStyle(.iconOnly)
        .font(.subheadline.weight(.medium))
        .foregroundStyle(palette.textSecondary.color)
        .padding(12)
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: Circle())
        .accessibilityLabel("End session")
      }
    }
  }

  private func sculptureSwitcherPill(palette: SolarPalette) -> some View {
    HStack(spacing: 4) {
      ForEach(SculptureStyle.allCases) { style in
        let isSelected = store.selectedSculpture == style
        Button {
          wakeControls()
          withAnimation(.spring(duration: 0.4, bounce: 0.22)) {
            store.selectedSculpture = style
          }
          if store.isSoundEffectsEnabled {
            Task {
              await ProceduralAudioEngine.shared.playDialDetent(major: true)
            }
          }
        } label: {
          Image(systemName: style.symbolName)
            .font(.subheadline.weight(isSelected ? .semibold : .regular))
            .foregroundStyle(isSelected ? palette.accent.color : palette.textSecondary.color)
            .frame(width: 38, height: 38)
            .background {
              if isSelected {
                Circle()
                  .fill(palette.accent.color.opacity(0.18))
                  .glassEffectID("sculpture-active", in: glassNamespace)
                  .glassEffectTransition(.matchedGeometry)
              }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(style.localizedTitle)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
      }
    }
    .padding(4)
    .glassEffect(.regular.interactive(), in: Capsule())
  }

  private func soundscapeTogglePill(palette: SolarPalette) -> some View {
    let activeSound = store.isSoundscapeEnabled && store.selectedSoundscape != .none
    return Button {
      wakeControls()
      toggleSoundscape()
    } label: {
      Image(systemName: activeSound ? store.selectedSoundscape.symbolName : "speaker.slash")
        .font(.subheadline.weight(.medium))
        .foregroundStyle(activeSound ? palette.accent.color : palette.textSecondary.color)
        .frame(width: 44, height: 44)
    }
    .buttonStyle(.plain)
    .glassEffect(.regular.interactive(), in: Circle())
    .accessibilityLabel(activeSound ? "Mute ambient soundscape" : "Enable ambient soundscape")
  }

  private func completionCard(palette: SolarPalette) -> some View {
    VStack(spacing: 14) {
      Text(engine.isRestSession ? "Rest Complete" : "Session Complete")
        .font(.system(.title3, design: .serif))
        .foregroundStyle(palette.textPrimary.color)

      Text(engine.isRestSession
           ? "Ready when you are to begin your next block."
           : "Light recorded. Take a quiet breath or rest for five minutes.")
        .font(.subheadline)
        .foregroundStyle(palette.textSecondary.color)
        .multilineTextAlignment(.center)

      GlassEffectContainer(spacing: 12) {
        HStack(spacing: 12) {
          if !engine.isRestSession {
            Button("Rest 5m") {
              engine.acknowledgeCompletion(.restFiveMinutes)
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(palette.textPrimary.color)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: Capsule())
          }

          Button("Finish") {
            engine.acknowledgeCompletion(.resetToPlanned)
          }
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(palette.accent.color)
          .padding(.horizontal, 22)
          .padding(.vertical, 10)
          .buttonStyle(.plain)
          .glassEffect(.regular.interactive(), in: Capsule())
        }
      }
    }
    .padding(22)
    .frame(maxWidth: 420)
    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
  }

  private var primaryActionTitle: LocalizedStringKey {
    switch engine.phase {
    case .idle:
      "Begin"
    case .running:
      "Pause"
    case .paused:
      "Resume"
    case .completed:
      "Done"
    }
  }

  private func togglePrimaryTimer() {
    wakeControls()
    switch engine.phase {
    case .idle:
      engine.start(ritual: store.currentRitual)
    case .running:
      engine.pause()
    case .paused:
      engine.resume()
    case .completed:
      engine.acknowledgeCompletion(.resetToPlanned)
    }
  }

  private func cycleSculpture() {
    let all = SculptureStyle.allCases
    guard let idx = all.firstIndex(of: store.selectedSculpture) else { return }
    let next = all[(idx + 1) % all.count]
    withAnimation(.spring(duration: 0.4, bounce: 0.22)) {
      store.selectedSculpture = next
    }
    if store.isSoundEffectsEnabled {
      Task {
        await ProceduralAudioEngine.shared.playDialDetent(major: true)
      }
    }
  }

  private func toggleSoundscape() {
    if store.selectedSoundscape == .none {
      store.selectedSoundscape = .rain
      store.isSoundscapeEnabled = true
    } else {
      store.isSoundscapeEnabled.toggle()
    }
  }

  private func syncAudioConfiguration() {
    let soundscape = store.selectedSoundscape
    let soundscapeOn = store.isSoundscapeEnabled
    let sfxOn = store.isSoundEffectsEnabled
    Task {
      await ProceduralAudioEngine.shared.configure(
        soundscape: soundscape,
        soundscapeEnabled: soundscapeOn,
        soundEffectsEnabled: sfxOn
      )
    }
  }

  private func handleSessionCompletion() {
    haptics.fireCompletion()
    if store.isSoundEffectsEnabled {
      Task {
        await ProceduralAudioEngine.shared.playCompletionChime()
      }
    }
    guard !reduceMotion else { return }
    completionPulse = 0.001
    withAnimation(.easeOut(duration: 1.6)) {
      completionPulse = 1.0
    }
    Task {
      try? await Task.sleep(for: .seconds(1.7))
      completionPulse = 0.0
    }
  }

  private func wakeControls() {
    if isControlsReceded {
      withAnimation(.snappy(duration: 0.3)) {
        isControlsReceded = false
      }
    }
    scheduleControlsRecede()
  }

  private func scheduleControlsRecede() {
    lastInteractionToken = UUID()
  }
}

private struct WorkspaceSheetsModifier: ViewModifier {
  @Bindable var store: RitualStore
  var engine: FocusTimerEngine
  var tiltController: TiltMotionController
  var palette: SolarPalette
  @Binding var showDailyRhythm: Bool
  @Binding var showLightLog: Bool
  @Binding var showSettings: Bool

  func body(content: Content) -> some View {
    content
      .sheet(isPresented: $showDailyRhythm) {
        DailyRhythmSheet(store: store, engine: engine, palette: palette)
      }
      .sheet(isPresented: $showLightLog) {
        LightLogView(store: store, palette: palette)
      }
      .sheet(isPresented: $showSettings) {
        SolisSettingsSheet(store: store, tiltController: tiltController)
      }
  }
}

private struct WorkspaceAudioObserversModifier: ViewModifier {
  var store: RitualStore
  var syncAudio: () -> Void

  func body(content: Content) -> some View {
    content
      .onChange(of: store.selectedSoundscape) { _, _ in
        syncAudio()
      }
      .onChange(of: store.isSoundscapeEnabled) { _, _ in
        syncAudio()
      }
      .onChange(of: store.isSoundEffectsEnabled) { _, _ in
        syncAudio()
      }
  }
}
