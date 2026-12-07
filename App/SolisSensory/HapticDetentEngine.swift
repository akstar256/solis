import UIKit

@MainActor
public final class HapticDetentEngine {
  private let lightGenerator = UIImpactFeedbackGenerator(style: .light)
  private let mediumGenerator = UIImpactFeedbackGenerator(style: .medium)
  private let notificationGenerator = UINotificationFeedbackGenerator()

  public init() {}

  public func prepare() {
    lightGenerator.prepare()
    mediumGenerator.prepare()
    notificationGenerator.prepare()
  }

  public func fireDetent(major: Bool) {
    if major {
      mediumGenerator.impactOccurred(intensity: 0.72)
      mediumGenerator.prepare()
    } else {
      lightGenerator.impactOccurred(intensity: 0.42)
      lightGenerator.prepare()
    }
  }

  public func fireCompletion() {
    notificationGenerator.notificationOccurred(.success)
    notificationGenerator.prepare()
  }
}
