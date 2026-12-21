import CoreMotion
import Observation
import QuartzCore
import simd

/// Poll only while the visible Metal surface is drawing. No callbacks or recorded samples.
@MainActor @Observable final class SeatMotion {
  private let manager = CMMotionManager()
  @ObservationIgnored private var origin: simd_quatd?
  @ObservationIgnored private var last: Double?
  @ObservationIgnored private var running = false
  private(set) var gaze = Gaze()
  #if DEBUG
    private let preview = CommandLine.arguments.contains("-previewLook")
  #else
    private let preview = false
  #endif
  var available: Bool { preview || manager.isDeviceMotionAvailable }

  func center() {
    origin = nil
    last = nil
    gaze = Gaze()
  }

  func configure(_ mode: Ambience) {
    if mode == .off && gaze != Gaze() { center() }
    let next = mode == .playing && available
    guard running != next else { return }
    running = next
    origin = nil
    last = nil
    if next {
      if !preview {
        manager.deviceMotionUpdateInterval = 1.0 / 60
        manager.startDeviceMotionUpdates(using: .xArbitraryZVertical)
      }
    } else {
      manager.stopDeviceMotionUpdates()
    }
  }

  func sample(elapsed: Double) -> Gaze {
    guard running else { return gaze }
    let now = CACurrentMediaTime()
    let dt = min(0.08, now - (last ?? now))
    last = now
    if preview {
      let phase = min(2 * Double.pi, max(0, elapsed - 1) * Double.pi / 5)
      gaze.follow(right: 1.05 * sin(phase), up: -0.08 * sin(phase), dt: dt)
    } else if let q = manager.deviceMotion?.attitude.quaternion {
      let attitude = simd_quatd(ix: q.x, iy: q.y, iz: q.z, r: q.w)
      if origin == nil { origin = attitude }
      guard let origin else { return gaze }
      // Project the phone's back-facing axis in the initial phone frame.
      let ray = (origin.inverse * attitude).act(SIMD3(0, 0, -1))
      gaze.follow(right: atan2(ray.x, -ray.z), up: asin(min(1, max(-1, ray.y))), dt: dt)
    }
    return gaze
  }
}
