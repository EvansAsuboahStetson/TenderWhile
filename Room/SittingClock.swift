enum Ambience { case off, paused, playing }

/// Relative seconds only. Inactive time never advances the light or particles.
struct SittingClock {
  private var last: Double?
  private(set) var elapsed = 0.0

  mutating func update(_ mode: Ambience, at now: Double) {
    if mode == .off { elapsed = 0 } else if let last { elapsed += max(0, now - last) }
    last = mode == .playing ? now : nil
  }
}
