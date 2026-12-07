import CoreMotion
import Foundation
import Observation
import SwiftUI

@Observable
@MainActor
public final class TiltMotionController {
  public private(set) var tilt: CGSize = .zero

  @ObservationIgnored
  private let motionManager = CMMotionManager()
  @ObservationIgnored
  private var isRunning = false
  @ObservationIgnored
  private var baselinePitch: Double?
  @ObservationIgnored
  private var baselineRoll: Double?

  public init() {}

  public func start() {
    guard !isRunning else { return }
    isRunning = true

    guard motionManager.isDeviceMotionAvailable else { return }
    motionManager.deviceMotionUpdateInterval = 1.0 / 60.0
    motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
      guard let self, let motion else { return }
      Task { @MainActor in
        self.applyDeviceAttitude(pitch: motion.attitude.pitch, roll: motion.attitude.roll)
      }
    }
  }

  public func stop() {
    guard isRunning else { return }
    isRunning = false
    if motionManager.isDeviceMotionActive {
      motionManager.stopDeviceMotionUpdates()
    }
    baselinePitch = nil
    baselineRoll = nil
  }

  public func recalibrate() {
    baselinePitch = nil
    baselineRoll = nil
    tilt = .zero
  }

  /// Provides subtle interactive tilt in Simulator or via hover/drag.
  public func setPointerTilt(location: CGPoint, in size: CGSize) {
    guard size.width > 1, size.height > 1 else { return }
    let nx = ((location.x / size.width) - 0.5) * 2.0
    let ny = ((location.y / size.height) - 0.5) * 2.0
    let target = CGSize(
      width: min(max(nx, -1.0), 1.0),
      height: min(max(ny, -1.0), 1.0)
    )
    tilt = CGSize(
      width: tilt.width * 0.78 + target.width * 0.22,
      height: tilt.height * 0.78 + target.height * 0.22
    )
  }

  public func relaxPointerTilt() {
    tilt = CGSize(width: tilt.width * 0.5, height: tilt.height * 0.5)
  }

  private func applyDeviceAttitude(pitch: Double, roll: Double) {
    if baselinePitch == nil || baselineRoll == nil {
      baselinePitch = pitch
      baselineRoll = roll
    }
    let refPitch = baselinePitch ?? pitch
    let refRoll = baselineRoll ?? roll

    let rawX = min(max((roll - refRoll) * 1.6, -1.0), 1.0)
    let rawY = min(max((pitch - refPitch) * 1.6, -1.0), 1.0)

    tilt = CGSize(
      width: tilt.width * 0.88 + rawX * 0.12,
      height: tilt.height * 0.88 + rawY * 0.12
    )
  }
}
