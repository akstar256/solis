import SwiftUI

public struct PencilPaletteOverlay: View {
  public var anchorLocation: CGPoint
  public var containerSize: CGSize
  public var currentSculpture: SculptureStyle
  public var isSoundscapeEnabled: Bool
  public var timerPhase: FocusTimerEngine.Phase
  public var onCycleSculpture: () -> Void
  public var onToggleSoundscape: () -> Void
  public var onTogglePause: () -> Void
  public var onExtendFiveMinutes: () -> Void
  public var onDismiss: () -> Void

  public init(
    anchorLocation: CGPoint,
    containerSize: CGSize,
    currentSculpture: SculptureStyle,
    isSoundscapeEnabled: Bool,
    timerPhase: FocusTimerEngine.Phase,
    onCycleSculpture: @escaping () -> Void,
    onToggleSoundscape: @escaping () -> Void,
    onTogglePause: @escaping () -> Void,
    onExtendFiveMinutes: @escaping () -> Void,
    onDismiss: @escaping () -> Void
  ) {
    self.anchorLocation = anchorLocation
    self.containerSize = containerSize
    self.currentSculpture = currentSculpture
    self.isSoundscapeEnabled = isSoundscapeEnabled
    self.timerPhase = timerPhase
    self.onCycleSculpture = onCycleSculpture
    self.onToggleSoundscape = onToggleSoundscape
    self.onTogglePause = onTogglePause
    self.onExtendFiveMinutes = onExtendFiveMinutes
    self.onDismiss = onDismiss
  }

  private var clampedPosition: CGPoint {
    let padX: CGFloat = 130
    let padY: CGFloat = 130
    let x = min(max(anchorLocation.x, padX), max(padX, containerSize.width - padX))
    let y = min(max(anchorLocation.y, padY), max(padY, containerSize.height - padY))
    return CGPoint(x: x, y: y)
  }

  public var body: some View {
    ZStack {
      Color.black.opacity(0.01)
        .ignoresSafeArea()
        .onTapGesture {
          onDismiss()
        }

      GlassEffectContainer(spacing: 14) {
        ZStack {
          paletteButton(
            title: "Matter",
            systemImage: currentSculpture.symbolName,
            offset: CGSize(width: 0, height: -72),
            action: onCycleSculpture
          )
          paletteButton(
            title: isSoundscapeEnabled ? "Mute" : "Ambient",
            systemImage: isSoundscapeEnabled ? "speaker.wave.2" : "speaker.slash",
            offset: CGSize(width: 78, height: 0),
            action: onToggleSoundscape
          )
          paletteButton(
            title: timerPhase == .running ? "Pause" : "Start",
            systemImage: timerPhase == .running ? "pause.fill" : "play.fill",
            offset: CGSize(width: 0, height: 72),
            action: onTogglePause
          )
          paletteButton(
            title: "+5m",
            systemImage: "plus.circle",
            offset: CGSize(width: -78, height: 0),
            action: onExtendFiveMinutes
          )
        }
      }
      .position(clampedPosition)
      .transition(.scale(scale: 0.85).combined(with: .opacity))
    }
  }

  private func paletteButton(
    title: LocalizedStringKey,
    systemImage: String,
    offset: CGSize,
    action: @escaping () -> Void
  ) -> some View {
    Button {
      action()
      onDismiss()
    } label: {
      VStack(spacing: 4) {
        Image(systemName: systemImage)
          .font(.callout.weight(.semibold))
        Text(title)
          .font(.caption2.weight(.medium))
      }
      .frame(width: 64, height: 64)
      .glassEffect(.regular.interactive(), in: Circle())
    }
    .buttonStyle(.plain)
    .offset(offset)
  }
}
