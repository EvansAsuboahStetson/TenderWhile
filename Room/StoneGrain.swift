import Foundation

/// A finger crossing a mineral boundary receives a slightly stronger tap.
/// Keep only the most recent point and feedback, never a path.
struct StoneGrain {
  private var anchor: SIMD2<Double>?
  private var lastLight = 0.0
  private var lastTime = -Double.infinity
  mutating func sample(x: Double, y: Double, time: Double, light: Double) -> Double? {
    let point = SIMD2(x, y)
    guard let anchor else {
      self.anchor = point
      lastLight = light
      return nil
    }
    let difference = abs(light - lastLight)
    let spacing = 14 - 6 * min(1, difference * 3)
    guard time - lastTime >= 0.085, hypot(x - anchor.x, y - anchor.y) >= spacing else { return nil }
    self.anchor = point
    lastTime = time
    lastLight = light
    return 0.16 + 0.33 * min(1, difference * 3)
  }
}
