import Foundation

/// Pinhole camera offsets in units of the distance to the chair.
/// Footfalls land at 0.44, 1.16, 1.88 and 2.60 seconds in Steps.wav.
struct Approach: Equatable {
  static let duration = 6.85
  let right, down, forward, roll, yaw: Double

  init(seconds: Double) {
    func smooth(_ x: Double) -> Double {
      let u = min(max(x, 0), 1)
      return u * u * (3 - 2 * u)
    }
    let time = min(max(seconds, 0), Self.duration)
    let progress = smooth(time / 3.08)
    let stride = (time - 0.44) * Double.pi / 0.72
    let gait = smooth(time / 0.44) * (1 - smooth((time - 2.6) / 0.38))
    let turn = smooth((time - 2.85) / 2.65)
    yaw = Double.pi * turn
    let settle =
      smooth((time - 5.55) / 1.05) + 0.036
      * (smooth((time - 6.25) / 0.35) - smooth((time - 6.6) / 0.25))
    right = 0.016 * progress + 0.009 * gait * cos(stride)
    down =
      0.018 * progress + 0.135 * settle + 0.007 * gait * cos(2 * stride)
      + 0.005 * sin(Double.pi * settle)
    forward = 0.405 * progress
    roll = 0.006 * gait * sin(stride)
  }
}
