/// Input coordinates are relative to the centre, in half-widths and half-heights.
struct StonePose: Equatable {
  let tiltX, tiltY, lift, warmth: Double

  init(held: Bool, x: Double, y: Double, reduced: Bool) {
    let moves = held && !reduced
    tiltX = moves ? min(1, max(-1, y)) * 0.24 : 0
    tiltY = moves ? min(1, max(-1, x)) * 0.32 : 0
    lift = moves ? 0.055 : 0
    warmth = held ? 1 : 0
  }
}
