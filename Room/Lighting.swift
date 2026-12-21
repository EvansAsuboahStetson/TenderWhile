struct RoomLayout {
  let side, top, lampX, lampY: Double
  init(width: Double, height: Double) {
    side = min(width * 1.11, height * 0.64)
    top = height * 0.694 - side
    lampX = width * 0.5 - side * 0.212
    lampY = top + side * 0.30
  }
}

extension Light {
  var pendant: Double {
    switch self {
    case .morning: 0
    case .amber: 0.88
    case .dusk: 0.68
    case .midnight: 0.46
    }
  }
}
