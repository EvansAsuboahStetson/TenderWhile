import Foundation

extension Belonging {
  // Registration points measured in the 1600 x 2400 seated furniture layer.
  // The original slot remains reserved, even when the user moves to another surface.
  var surface: Spot? { position == nil ? spot : attachment }
  var dimensional: Bool {
    if case .keepsake = source { return true }
    return false
  }

  var angle: Double {
    if let rotation { return rotation }
    if !dimensional { return surface == .wall ? 0 : -12 }
    return source == .keepsake(.book) ? -23 : 12
  }

  var restingPoint: CGPoint {
    if position == nil && spot == .chair {
      let x = 607 + offset * 75
      return CGPoint(x: x, y: Self.cushion(x))
    }
    return anchor
  }

  private static func cushion(_ x: Double) -> Double { 1456 - (x - 600) * 0.055 }

  func settling(nearby others: [Belonging]) -> Self {
    guard position != nil else { return self }
    var result = self
    result.attachment = nil
    let x = anchor.x
    let y = anchor.y
    var choices: [(Spot, CGPoint)] = []
    if (380...866).contains(x) && abs(y - Self.cushion(x)) < 120 {
      let seatX = min(750.0, max(448.0, x))
      choices.append((.chair, CGPoint(x: seatX, y: Self.cushion(seatX))))
    }
    // A flat floor is a region, not a single target.
    if (1745...1880).contains(y) && x <= 1120 {
      choices.append((.rug, CGPoint(x: x, y: max(1785, y))))
    }
    for target in [Spot.table, .sill, .shelf, .wall] {
      if target == .wall && dimensional { continue }
      if others.contains(where: { $0.surface == target }) { continue }
      var preset = self
      preset.spot = target
      preset.position = nil
      preset.offset = 0
      choices.append((target, preset.anchor))
    }
    // On broad surfaces try the nearest clear edge of an occupied footprint.
    // Preserve free placement if there is no close fit.
    if let (target, point) = choices.first, target == .rug || target == .chair {
      let limits: ClosedRange<Double> = target == .rug ? 270...1120 : 448...750
      var placed = self
      placed.attachment = target
      let occupied = others.filter { $0.surface == target && $0.id != id }.map {
        ($0.restingPoint.x, (placed.displaySpan + $0.displaySpan) * 0.44 + 6)
      }
      var positions = [point.x]
      for (center, radius) in occupied {
        positions.append(contentsOf: [center - radius, center + radius])
      }
      choices.removeFirst()
      for candidate in positions where limits.contains(candidate) {
        guard occupied.allSatisfy({ abs(candidate - $0.0) >= $0.1 - 0.001 }) else { continue }
        choices.append(
          (target, CGPoint(x: candidate, y: target == .chair ? Self.cushion(candidate) : point.y)))
      }
    }
    var nearest = 110.0
    for (target, point) in choices {
      let distance = hypot(x - point.x, y - point.y)
      guard distance < nearest else { continue }
      nearest = distance
      result.move(to: point)
      result.attachment = target
    }
    return result
  }

  var rotationRange: ClosedRange<Double> { dimensional ? -180...180 : -55...55 }

  // Orthographic projection of an upright print. Its lower edge stays on the support.
  var printTransform: CGAffineTransform {
    let yaw = min(55, max(-55, angle)) * .pi / 180
    let pitch = surface == .wall ? 0.0 : surface == .rug ? 0.39 : 0.24
    let lean = surface == .wall ? 0.0 : 0.14
    return CGAffineTransform(
      a: cos(yaw), b: sin(yaw) * pitch, c: sin(yaw) * lean,
      d: cos(lean), tx: 0, ty: 0)
  }

  var displaySpan: CGFloat {
    guard case .keepsake(let kind) = source else {
      switch surface {
      case .sill, .shelf, .table: return 138 * scale
      case .rug, .chair: return 210 * scale
      case .wall: return 168 * scale
      case nil: return span
      }
    }
    let base: Double
    switch kind {
    case .book: base = 214
    case .tea: base = 143
    case .glasses: base = 176
    case .blanket: base = 260
    case .card: base = 158
    case .rosary: base = 194
    case .flower: base = 174
    case .candle: base = 124
    }
    let depth: Double
    switch surface {
    case .rug: depth = 1.10
    case .sill, .shelf, .wall: depth = 0.78
    case .table: depth = 0.88
    case .chair: depth = 1
    case nil: depth = min(1.1, max(0.76, restingPoint.y / 1500))
    }
    return base * scale * depth
  }

  var objectCenter: CGPoint {
    let lift: Double
    switch source {
    case .keepsake(.book), .keepsake(.glasses), .keepsake(.rosary): lift = 0.08
    case .keepsake(.blanket): lift = 0.16
    default: lift = 0.42
    }
    return CGPoint(x: restingPoint.x, y: restingPoint.y - displaySpan * lift)
  }
}
