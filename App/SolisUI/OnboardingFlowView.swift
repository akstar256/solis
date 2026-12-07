import SwiftUI

public struct OnboardingFlowView: View {
  @Bindable public var store: RitualStore
  public var engine: FocusTimerEngine
  public var tiltController: TiltMotionController
  public var onFinish: () -> Void

  @State private var step: Int = 0
  @State private var veilDragPoint: CGPoint = .zero
  @State private var veilRevealProgress: Double = 0.0
  @State private var hasAwakenedLight = false
  @State private var didPlayRevealChime = false

  @State private var sampleMinutes: Int = 25
  @State private var selectedRhythmIDs: [UUID] = [
    FocusRitual.presets[0].id,
    FocusRitual.presets[1].id
  ]
  @State private var onboardingRituals: [FocusRitual] = FocusRitual.presets

  @Namespace private var glassNamespace
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private let solarCalculator = SolarPositionCalculator()

  public init(
    store: RitualStore,
    engine: FocusTimerEngine,
    tiltController: TiltMotionController,
    onFinish: @escaping () -> Void
  ) {
    self.store = store
    self.engine = engine
    self.tiltController = tiltController
    self.onFinish = onFinish
  }

  private var dawnPalette: SolarPalette {
    solarCalculator.palette(forSolarHour: 8.5)
  }

  private var nightPalette: SolarPalette {
    solarCalculator.palette(forSolarHour: 1.0)
  }

  private var activePalette: SolarPalette {
    step == 0 && !hasAwakenedLight ? nightPalette : dawnPalette
  }

  public var body: some View {
    ZStack {
      activePalette.canvasPrimary.color
        .ignoresSafeArea()
        .animation(.smooth(duration: 0.65), value: hasAwakenedLight)

      if step == 0 {
        lightAwakesScene
          .ignoresSafeArea()
          .transition(.opacity)
      }

      VStack(spacing: 0) {
        topBar
          .padding(.horizontal, 28)
          .padding(.top, 16)

        Spacer(minLength: 12)

        if step > 0 {
          Group {
            switch step {
            case 1:
              feelTimeScene
            case 2:
              chooseMatterScene
            default:
              dailyRhythmScene
            }
          }
          .transition(.opacity.combined(with: .scale(scale: 0.985)))
        }

        Spacer(minLength: 16)

        bottomControls
          .padding(.horizontal, 28)
          .padding(.bottom, 28)
      }
    }
    .preferredColorScheme(activePalette.colorScheme)
    .onAppear {
      sampleMinutes = engine.targetMinutes
    }
  }

  private var topBar: some View {
    HStack {
      HStack(spacing: 8) {
        ForEach(0..<4, id: \.self) { idx in
          Capsule()
            .fill(idx == step ? activePalette.accent.color : activePalette.textSecondary.color.opacity(0.28))
            .frame(width: idx == step ? 24 : 8, height: 6)
            .animation(.snappy(duration: 0.3), value: step)
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Onboarding progress")
      .accessibilityValue("Step \(step + 1) of 4")

      Spacer()

      Button("Skip") {
        completeOnboarding()
      }
      .font(.subheadline.weight(.medium))
      .foregroundStyle(activePalette.textSecondary.color)
      .buttonStyle(.plain)
      .padding(.horizontal, 14)
      .padding(.vertical, 8)
      .glassEffect(.regular.interactive(), in: Capsule())
      .accessibilityHint("Enter the Solis focus workspace immediately")
    }
  }

  // MARK: - Screen 1: Light Awakes
  private var lightAwakesScene: some View {
    GeometryReader { proxy in
      let size = proxy.size
      let center = CGPoint(x: size.width * 0.5, y: size.height * 0.45)
      let currentDrag = veilDragPoint == .zero ? center : veilDragPoint

      TimelineView(.animation(paused: reduceMotion || hasAwakenedLight)) { timeline in
        let time = reduceMotion ? 0.0 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600.0)

        ZStack {
          ZStack {
            dawnPalette.canvasPrimary.color

            VStack(spacing: 22) {
              SculptureCanvasView(
                style: .helios,
                progress: 0.18,
                isRunning: false,
                completionPulse: 0,
                palette: dawnPalette,
                tilt: tiltController.tilt
              )
              .frame(maxWidth: min(size.width * 0.62, 380), maxHeight: min(size.height * 0.50, 380))
              .aspectRatio(1, contentMode: .fit)

              VStack(spacing: 8) {
                Text("Solis")
                  .font(.system(.largeTitle, design: .serif, weight: .regular))
                  .tracking(1.5)
                  .foregroundStyle(dawnPalette.textPrimary.color)
                  .keyframeAnimator(initialValue: 0.94, trigger: hasAwakenedLight) { content, scale in
                    content
                      .scaleEffect(scale)
                  } keyframes: { _ in
                    SpringKeyframe(1.03, duration: 0.45, spring: .bouncy)
                    SpringKeyframe(1.0, duration: 0.35, spring: .smooth)
                  }

                Text("Touch and part the glass to awaken daylight.")
                  .font(.title3)
                  .foregroundStyle(dawnPalette.textSecondary.color)
                  .multilineTextAlignment(.center)
              }
              .padding(.horizontal, 24)
            }
          }
          .frame(width: size.width, height: size.height)
          .compositingGroup()
          .modifier(
            FrostedVeilModifier(
              size: size,
              dragPoint: currentDrag,
              revealProgress: veilRevealProgress,
              time: time,
              warmLightColor: dawnPalette.lightTint.color,
              veilDarkColor: nightPalette.canvasPrimary.color,
              reduceMotion: reduceMotion
            )
          )

          if !hasAwakenedLight {
            VStack(spacing: 22) {
              Circle()
                .fill(dawnPalette.lightTint.color)
                .frame(width: 16, height: 16)
                .shadow(color: dawnPalette.lightTint.color.opacity(0.6), radius: 14)
                .phaseAnimator([false, true]) { content, phase in
                  content.scaleEffect(phase ? 1.18 : 0.92)
                } animation: { _ in
                  .smooth(duration: 1.6)
                }

              Text("Drag across the glass")
                .font(.callout.weight(.medium))
                .foregroundStyle(nightPalette.textPrimary.color.opacity(0.92))
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(nightPalette.canvasPrimary.color.opacity(0.55), in: Capsule())
            }
            .position(x: center.x, y: center.y + 18)
            .allowsHitTesting(false)
          }
        }
        .contentShape(Rectangle())
        .gesture(
          DragGesture(minimumDistance: 0)
            .onChanged { value in
              veilDragPoint = value.location
              let distance = hypot(value.location.x - value.startLocation.x, value.location.y - value.startLocation.y)
              let progress = min(max(0.18 + distance / max(min(size.width, size.height) * 0.40, 140), veilRevealProgress), 1.0)
              veilRevealProgress = progress
              if progress >= 0.58 && !hasAwakenedLight {
                awakenLight()
              }
            }
            .onEnded { value in
              let distance = hypot(value.location.x - value.startLocation.x, value.location.y - value.startLocation.y)
              if distance < 14 || veilRevealProgress >= 0.28 {
                awakenLight()
              } else {
                withAnimation(.smooth(duration: 0.5)) {
                  veilRevealProgress = 0.0
                }
              }
            }
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Part the frosted glass to reveal Solis")
        .accessibilityAddTraits(.isButton)
      }
    }
  }

  private func awakenLight() {
    hasAwakenedLight = true
    withAnimation(.smooth(duration: 0.85)) {
      veilRevealProgress = 1.0
    }
    if !didPlayRevealChime && store.isSoundEffectsEnabled {
      didPlayRevealChime = true
      Task {
        await ProceduralAudioEngine.shared.playRevealShimmer()
      }
    }
  }

  // MARK: - Screen 2: Feel Time
  private var feelTimeScene: some View {
    GeometryReader { proxy in
      let dialSize = min(proxy.size.width * 0.72, proxy.size.height * 0.62, 370)
      let previewProgress = Double(sampleMinutes) / 120.0

      VStack(spacing: 24) {
        ZStack {
          SculptureCanvasView(
            style: .helios,
            progress: previewProgress,
            isRunning: false,
            completionPulse: 0,
            palette: dawnPalette,
            tilt: tiltController.tilt
          )
          .frame(width: dialSize, height: dialSize)

          TactileCircularScrubber(
            minutes: $sampleMinutes,
            accentColor: dawnPalette.accent.color,
            trackColor: dawnPalette.textSecondary.color,
            isSoundEffectsEnabled: store.isSoundEffectsEnabled
          ) { newMinutes in
            engine.setDuration(minutes: newMinutes)
          }
          .frame(width: dialSize, height: dialSize)

          VStack(spacing: 4) {
            Text("\(sampleMinutes)")
              .font(.system(size: max(36, dialSize * 0.16), weight: .semibold, design: .rounded))
              .monospacedDigit()
              .contentTransition(.numericText())
              .foregroundStyle(dawnPalette.textPrimary.color)
            Text("minutes")
              .font(.subheadline)
              .foregroundStyle(dawnPalette.textSecondary.color)
          }
          .allowsHitTesting(false)
        }

        VStack(spacing: 8) {
          Text("Feel Time")
            .font(.system(.title, design: .serif))
            .foregroundStyle(dawnPalette.textPrimary.color)
          Text("Turn the ring to shape your focus length.")
            .font(.body)
            .foregroundStyle(dawnPalette.textSecondary.color)
            .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 24)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }

  // MARK: - Screen 3: Choose Your Matter
  private var chooseMatterScene: some View {
    VStack(spacing: 26) {
      VStack(spacing: 8) {
        Text("Choose Your Matter")
          .font(.system(.title, design: .serif))
          .foregroundStyle(dawnPalette.textPrimary.color)
        Text("Each instrument renders time through a different physical medium.")
          .font(.body)
          .foregroundStyle(dawnPalette.textSecondary.color)
          .multilineTextAlignment(.center)
      }
      .padding(.horizontal, 24)

      GlassEffectContainer(spacing: 20) {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 20) {
            ForEach(SculptureStyle.allCases) { style in
              matterOptionCard(style, cardWidth: 210)
            }
          }
          VStack(spacing: 14) {
            ForEach(SculptureStyle.allCases) { style in
              matterOptionCard(style, cardWidth: 280)
            }
          }
        }
      }
      .padding(.horizontal, 24)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private func matterOptionCard(_ style: SculptureStyle, cardWidth: CGFloat) -> some View {
    let isSelected = store.selectedSculpture == style
    return Button {
      withAnimation(.spring(duration: 0.45, bounce: 0.25)) {
        store.selectedSculpture = style
      }
      if store.isSoundEffectsEnabled {
        Task {
          await ProceduralAudioEngine.shared.playDialDetent(major: true)
        }
      }
    } label: {
      VStack(spacing: 12) {
        SculptureCanvasView(
          style: style,
          progress: 0.38,
          isRunning: true,
          completionPulse: 0,
          palette: dawnPalette,
          tilt: tiltController.tilt
        )
        .frame(width: min(cardWidth - 36, 150), height: min(cardWidth - 36, 150))

        VStack(spacing: 4) {
          Text(style.localizedTitle)
            .font(.headline)
            .foregroundStyle(dawnPalette.textPrimary.color)
          Text(style.localizedMaterialSubtitle)
            .font(.caption)
            .foregroundStyle(dawnPalette.textSecondary.color)
            .multilineTextAlignment(.center)
            .lineLimit(2)
        }
      }
      .padding(18)
      .frame(width: cardWidth)
      .background(
        RoundedRectangle(cornerRadius: 24, style: .continuous)
          .fill(isSelected ? dawnPalette.accent.color.opacity(0.11) : dawnPalette.canvasSecondary.color.opacity(0.58))
      )
      .overlay {
        RoundedRectangle(cornerRadius: 24, style: .continuous)
          .stroke(
            isSelected ? dawnPalette.accent.color.opacity(0.75) : dawnPalette.textSecondary.color.opacity(0.10),
            lineWidth: isSelected ? 2 : 1
          )
      }
      .shadow(color: dawnPalette.accent.color.opacity(isSelected ? 0.14 : 0), radius: 14, y: 6)
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
  }

  // MARK: - Screen 4: Your Daily Rhythm
  private var dailyRhythmScene: some View {
    let selectedRituals = selectedRhythmIDs.compactMap { id in
      onboardingRituals.first { $0.id == id }
    }

    return VStack(spacing: 24) {
      VStack(spacing: 8) {
        Text("Your Daily Rhythm")
          .font(.system(.title, design: .serif))
          .foregroundStyle(dawnPalette.textPrimary.color)
        Text("Select up to three rituals and drag to order them.")
          .font(.body)
          .foregroundStyle(dawnPalette.textSecondary.color)
          .multilineTextAlignment(.center)
      }
      .padding(.horizontal, 24)

      // Preset picker pills
      FlowLayoutGrid(items: onboardingRituals) { ritual in
        let isPicked = selectedRhythmIDs.contains(ritual.id)
        Button {
          toggleRitualSelection(ritual.id)
        } label: {
          Label {
            VStack(alignment: .leading, spacing: 2) {
              Text(ritual.title)
                .font(.subheadline.weight(.semibold))
              Text("\(ritual.durationMinutes) min")
                .font(.caption)
                .foregroundStyle(dawnPalette.textSecondary.color)
            }
          } icon: {
            Image(systemName: ritual.symbolName)
              .foregroundStyle(isPicked ? dawnPalette.accent.color : dawnPalette.textSecondary.color)
          }
          .padding(.horizontal, 16)
          .padding(.vertical, 12)
          .frame(maxWidth: .infinity, alignment: .leading)
          .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
              .fill(isPicked ? dawnPalette.accent.color.opacity(0.14) : dawnPalette.canvasSecondary.color.opacity(0.65))
          )
          .overlay {
            if isPicked {
              RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(dawnPalette.accent.color.opacity(0.6), lineWidth: 1.5)
            }
          }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isPicked ? [.isSelected] : [])
      }
      .frame(maxWidth: 540)
      .padding(.horizontal, 24)

      // Reorderable rhythm bar (SwiftUI 27 .reorderable() + .reorderContainer)
      VStack(alignment: .leading, spacing: 10) {
        Text("Today's Queue")
          .font(.footnote.weight(.medium))
          .foregroundStyle(dawnPalette.textSecondary.color)

        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: 12) {
            ForEach(selectedRituals) { ritual in
              HStack(spacing: 8) {
                Image(systemName: ritual.symbolName)
                  .foregroundStyle(dawnPalette.accent.color)
                Text(ritual.title)
                  .font(.subheadline.weight(.medium))
                Text("\(ritual.durationMinutes)m")
                  .font(.caption.monospacedDigit())
                  .foregroundStyle(dawnPalette.textSecondary.color)
              }
              .padding(.horizontal, 14)
              .padding(.vertical, 10)
              .glassEffect(.regular.interactive(), in: Capsule())
            }
            .reorderable()
          }
          .padding(.vertical, 4)
        }
        .reorderContainer(for: FocusRitual.self) { difference in
          applySelectionReorder(difference)
        }
      }
      .frame(maxWidth: 540)
      .padding(.horizontal, 24)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private func toggleRitualSelection(_ id: UUID) {
    withAnimation(.spring(duration: 0.4, bounce: 0.25)) {
      if let existingIndex = selectedRhythmIDs.firstIndex(of: id) {
        if selectedRhythmIDs.count > 1 {
          selectedRhythmIDs.remove(at: existingIndex)
        }
      } else if selectedRhythmIDs.count < 3 {
        selectedRhythmIDs.append(id)
      } else {
        selectedRhythmIDs.removeFirst()
        selectedRhythmIDs.append(id)
      }
    }
  }

  private func applySelectionReorder(_ difference: ReorderDifference<UUID, ReorderableSingleCollectionIdentifier>) {
    let moving = Set(difference.sources)
    guard !moving.isEmpty else { return }
    var moved: [UUID] = []
    selectedRhythmIDs.removeAll { id in
      guard moving.contains(id) else { return false }
      moved.append(id)
      return true
    }
    switch difference.destination.position {
    case .before(let targetID):
      let index = selectedRhythmIDs.firstIndex(of: targetID) ?? selectedRhythmIDs.endIndex
      selectedRhythmIDs.insert(contentsOf: moved, at: index)
    case .end:
      selectedRhythmIDs.append(contentsOf: moved)
    }
  }

  // MARK: - Bottom Navigation
  private var bottomControls: some View {
    HStack {
      if step > 0 {
        Button("Back") {
          withAnimation(.smooth(duration: 0.4)) {
            step -= 1
          }
        }
        .font(.body.weight(.medium))
        .foregroundStyle(activePalette.textSecondary.color)
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .glassEffect(.regular.interactive(), in: Capsule())
      }

      Spacer()

      if step == 0 {
        if hasAwakenedLight {
          Button("Continue") {
            withAnimation(.smooth(duration: 0.45)) {
              step = 1
            }
          }
          .font(.body.weight(.semibold))
          .foregroundStyle(dawnPalette.textPrimary.color)
          .padding(.horizontal, 24)
          .padding(.vertical, 12)
          .glassEffect(.regular.interactive(), in: Capsule())
          .transition(.opacity.combined(with: .scale(scale: 0.92)))
        }
      } else if step < 3 {
        Button("Next") {
          withAnimation(.smooth(duration: 0.45)) {
            step += 1
          }
        }
        .font(.body.weight(.semibold))
        .foregroundStyle(dawnPalette.textPrimary.color)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .glassEffect(.regular.interactive(), in: Capsule())
      } else {
        Button("Enter Studio") {
          completeOnboarding()
        }
        .font(.body.weight(.semibold))
        .foregroundStyle(dawnPalette.textPrimary.color)
        .padding(.horizontal, 26)
        .padding(.vertical, 12)
        .glassEffect(.regular.interactive(), in: Capsule())
      }
    }
  }

  private func completeOnboarding() {
    let chosen = selectedRhythmIDs.compactMap { id in
      onboardingRituals.first { $0.id == id }
    }
    if !chosen.isEmpty {
      store.replaceActiveRitualsWithOnboardingSelection(chosen)
      if let first = chosen.first {
        var adjusted = first
        adjusted.durationMinutes = sampleMinutes
        adjusted.sculpture = store.selectedSculpture
        store.updateRitual(adjusted)
        engine.selectRitual(adjusted)
      }
    }
    engine.setDuration(minutes: sampleMinutes)
    store.hasCompletedOnboarding = true
    onFinish()
  }
}

private struct FlowLayoutGrid<Item: Identifiable, Content: View>: View {
  var items: [Item]
  @ViewBuilder var content: (Item) -> Content

  var body: some View {
    LazyVGrid(
      columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2),
      spacing: 12
    ) {
      ForEach(items) { item in
        content(item)
      }
    }
  }
}
