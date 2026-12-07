import SwiftUI

public struct TactileCircularScrubber: View {
  @Binding public var minutes: Int
  public var minMinutes: Int = 5
  public var maxMinutes: Int = 120
  public var isInteractive: Bool
  public var accentColor: Color
  public var trackColor: Color
  public var isSoundEffectsEnabled: Bool
  public var onMinuteChanged: ((Int) -> Void)?

  @State private var lastEmittedMinute: Int?
  @State private var isDragging = false
  @State private var haptics = HapticDetentEngine()

  public init(
    minutes: Binding<Int>,
    minMinutes: Int = 5,
    maxMinutes: Int = 120,
    isInteractive: Bool = true,
    accentColor: Color,
    trackColor: Color,
    isSoundEffectsEnabled: Bool = true,
    onMinuteChanged: ((Int) -> Void)? = nil
  ) {
    self._minutes = minutes
    self.minMinutes = minMinutes
    self.maxMinutes = maxMinutes
    self.isInteractive = isInteractive
    self.accentColor = accentColor
    self.trackColor = trackColor
    self.isSoundEffectsEnabled = isSoundEffectsEnabled
    self.onMinuteChanged = onMinuteChanged
  }

  private var fraction: Double {
    let span = Double(maxMinutes - minMinutes)
    guard span > 0 else { return 0 }
    return Double(minutes - minMinutes) / span
  }

  public var body: some View {
    GeometryReader { proxy in
      let diameter = min(proxy.size.width, proxy.size.height)
      let radius = diameter * 0.46
      let center = CGPoint(x: proxy.size.width * 0.5, y: proxy.size.height * 0.5)
      let knobAngle = Angle.degrees(fraction * 360.0 - 90.0)
      let knobX = center.x + cos(knobAngle.radians) * radius
      let knobY = center.y + sin(knobAngle.radians) * radius

      ZStack {
        // Subtle perimeter tick marks (every 5-minute interval around 120m = 24 marks)
        ForEach(0..<24, id: \.self) { index in
          let tickAngle = Double(index) / 24.0 * 360.0
          let isQuarter = index % 6 == 0
          Capsule()
            .fill(trackColor.opacity(isQuarter ? 0.55 : 0.25))
            .frame(width: isQuarter ? 2.5 : 1.5, height: isQuarter ? 10 : 6)
            .offset(y: -(radius + 14))
            .rotationEffect(.degrees(tickAngle))
        }

        // Tactile draggable knob when interactive
        if isInteractive {
          Circle()
            .fill(accentColor)
            .frame(width: isDragging ? 22 : 16, height: isDragging ? 22 : 16)
            .overlay {
              Circle()
                .stroke(.white.opacity(0.6), lineWidth: 1.5)
            }
            .shadow(color: accentColor.opacity(0.35), radius: isDragging ? 10 : 4)
            .position(x: knobX, y: knobY)
            .animation(.snappy(duration: 0.22), value: isDragging)
        }
      }
      .contentShape(RingGestureShape(innerRadiusRatio: 0.34, outerRadiusRatio: 0.56))
      .gesture(
        DragGesture(minimumDistance: 0)
          .onChanged { value in
            guard isInteractive else { return }
            if !isDragging {
              isDragging = true
              lastEmittedMinute = minutes
              haptics.prepare()
            }
            updateMinutes(at: value.location, center: center)
          }
          .onEnded { _ in
            isDragging = false
            lastEmittedMinute = nil
          }
      )
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Focus Duration")
      .accessibilityValue("\(minutes) minutes")
      .accessibilityAdjustableAction { direction in
        guard isInteractive else { return }
        switch direction {
        case .increment:
          applyMinuteChange(min(maxMinutes, minutes + 5), forceMajorSound: true)
        case .decrement:
          applyMinuteChange(max(minMinutes, minutes - 5), forceMajorSound: true)
        @unknown default:
          break
        }
      }
    }
  }

  private func updateMinutes(at point: CGPoint, center: CGPoint) {
    let dx = point.x - center.x
    let dy = point.y - center.y
    // Angle starting at 12 o'clock (0 radians = up), increasing clockwise.
    var angle = atan2(dy, dx) + (.pi / 2.0)
    if angle < 0 { angle += 2.0 * .pi }
    let normalized = min(max(angle / (2.0 * .pi), 0), 1)
    let rawMinute = Double(minMinutes) + normalized * Double(maxMinutes - minMinutes)

    // Magnetic snapping to 5-minute detents when within 1.1 minutes.
    let nearestFive = (rawMinute / 5.0).rounded() * 5.0
    let snapped: Int
    if abs(rawMinute - nearestFive) <= 1.1 {
      snapped = Int(nearestFive)
    } else {
      snapped = Int(rawMinute.rounded())
    }
    let clamped = min(max(snapped, minMinutes), maxMinutes)
    applyMinuteChange(clamped, forceMajorSound: false)
  }

  private func applyMinuteChange(_ newMinute: Int, forceMajorSound: Bool) {
    guard newMinute != minutes else { return }
    minutes = newMinute
    onMinuteChanged?(newMinute)

    if lastEmittedMinute != newMinute {
      lastEmittedMinute = newMinute
      let isMajor = forceMajorSound || (newMinute % 5 == 0)
      haptics.fireDetent(major: isMajor)
      if isSoundEffectsEnabled {
        Task {
          await ProceduralAudioEngine.shared.playDialDetent(major: isMajor)
        }
      }
    }
  }
}

private struct RingGestureShape: Shape {
  var innerRadiusRatio: CGFloat
  var outerRadiusRatio: CGFloat

  func path(in rect: CGRect) -> Path {
    let center = CGPoint(x: rect.midX, y: rect.midY)
    let minDim = min(rect.width, rect.height)
    let outer = minDim * outerRadiusRatio
    let inner = minDim * innerRadiusRatio
    var path = Path()
    path.addEllipse(in: CGRect(
      x: center.x - outer,
      y: center.y - outer,
      width: outer * 2,
      height: outer * 2
    ))
    path.addEllipse(in: CGRect(
      x: center.x - inner,
      y: center.y - inner,
      width: inner * 2,
      height: inner * 2
    ))
    return path
  }
}
