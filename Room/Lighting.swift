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

/// The drawer clears the cabinet before the visitor looks down into it.
struct DrawerTravel {
  let slide, lean: Double
  init(progress: Double) {
    func smooth(_ value: Double) -> Double {
      let t = min(1, max(0, value))
      return t * t * (3 - 2 * t)
    }
    slide = smooth(progress / 0.59)
    lean = smooth((progress - 0.25) / 0.75)
  }
}
