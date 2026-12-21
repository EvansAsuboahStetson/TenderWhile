import Foundation

/// Move from a seated eye point farther back and to the right of the lake seats.
/// The three heel contacts are at 2.38, 3.10 and 3.82 seconds.
struct Arrival: Equatable {
  static let duration = 5.4
  static let stepDelay = 1.94
  let turn, rise, progress, sway, pitch, reveal: Double

  init(seconds: Double) {
    func ease(_ start: Double, _ end: Double) -> Double {
      let x = min(1, max(0, (seconds - start) / (end - start)))
      return x * x * (3 - 2 * x)
    }
    reveal = ease(0, 0.54)
    let glance = ease(0.34, 1.08)
    let stand = ease(1.16, 1.98)
    let settle = ease(4.06, 5.03)
    let give = ease(4.8, 5.03) - ease(5.03, Self.duration)
    progress = ease(2.0, 4.12)
    let gait = ease(2, 2.38) * (1 - ease(3.82, 4.12))
    let stride = (seconds - 2.38) * Double.pi / 0.72
    sway = 0.009 * gait * cos(stride)
    rise = stand - settle - 0.035 * give - 0.039 * gait * cos(2 * stride)
    turn = -0.165 * glance * (1 - ease(3.15, 4.99))
    pitch =
      -0.089 * glance * (1 - ease(3.86, 5.24))
      - 0.035 * (ease(1.08, 1.46) - ease(1.46, 2.0))
  }
}
