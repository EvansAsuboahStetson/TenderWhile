import Foundation

/// Angular offsets from the orientation at the start of a seated visit, in radians.
struct Gaze: Equatable {
  private(set) var yaw = 0.0
  private(set) var pitch = 0.0

  mutating func follow(right: Double, up: Double, dt: Double) {
    guard right.isFinite, up.isFinite, dt > 0 else { return }
    let gain = 1 - exp(-dt / 0.075)
    func limit(_ value: Double, _ bound: Double) -> Double {
      let magnitude = max(0, abs(value) - 0.003)
      return bound * tanh(magnitude / bound) * (value < 0 ? -1 : 1)
    }
    // Keep ordinary turns proportional, easing only near the edge of the set.
    let turn = max(0, abs(right) * 1.25 - 0.003)
    let angle = min(0.87, turn) + 0.44 * tanh(max(0, turn - 0.87) / 0.44)
    yaw += ((right < 0 ? -angle : angle) - yaw) * gain
    pitch += (limit(up, 0.17) - pitch) * gain
  }

  // Inverse of the seated projection in Relight.txt, in screen fractions.
  var lamp: SIMD2<Double> {
    let azimuth = atan((0.839 - 0.5) / (0.84 * 0.94))
    let ray = azimuth - yaw
    return SIMD2(
      0.5 + 0.94 * tan(ray), 0.5 + ((0.23 - 0.395) / 1.12 + pitch) * cos(azimuth) / cos(ray))
  }
  var lampVisible: Bool {
    yaw > -0.09 && (0...1).contains(lamp.x)
  }
}
