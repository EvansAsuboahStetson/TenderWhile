import Foundation

/// A turn from the entrance or a rise from the chair, then four steps and a sit.
struct OutdoorWalk: Equatable {
  let start: Double
  let seated: Bool
  var initialGaze = Gaze()
  var delay: Double { seated ? 1.12 : 2.38 }
  var end: Double { start + delay + 4.52 }

  struct Pose {
    let heading, pitch, advance, height, sway, roll, look, opening: Double
  }

  func pose(at now: Double) -> Pose {
    let t = now - start - delay
    func ease(_ a: Double, _ b: Double) -> Double {
      let u = min(1, max(0, (t - a) / (b - a)))
      return u * u * (3 - 2 * u)
    }
    let stand = seated ? ease(-0.96, 0.02) : 1
    let stride = (t - 0.44) * .pi / 0.72
    let gait = ease(0, 0.44) * (1 - ease(2.60, 3.04))
    let settle = ease(3.04, 4.17)
    let compression = 0.044 * (ease(3.86, 4.17) - ease(4.17, 4.52))
    let glance = seated ? 1 - ease(-delay, 0) : 0
    return Pose(
      heading: .pi * (seated ? 1 : ease(-delay, -0.04)) + initialGaze.yaw * glance,
      pitch: initialGaze.pitch * glance,
      advance: ease(0, 3.08),
      height: stand - settle - compression - 0.043 * gait * cos(2 * stride),
      sway: 0.012 * gait * cos(stride), roll: 0.006 * gait * sin(stride),
      look: ease(1.38, 2.88) * (1 - ease(3.01, 4.38)),
      opening: ease(-0.28, 0.89))
  }
}
