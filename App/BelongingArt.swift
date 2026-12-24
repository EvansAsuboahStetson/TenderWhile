import UIKit

extension Belonging.Tint {
  var color: UIColor {
    switch self {
    case .clay: UIColor(red: 0.72, green: 0.32, blue: 0.22, alpha: 1)
    case .sage: UIColor(red: 0.34, green: 0.55, blue: 0.42, alpha: 1)
    case .blue: UIColor(red: 0.26, green: 0.46, blue: 0.66, alpha: 1)
    case .honey: UIColor(red: 0.87, green: 0.58, blue: 0.19, alpha: 1)
    }
  }
}

extension Belonging {
  // Bottom-centred coordinates in the chair texture. The hit area moves with the artwork.
  var anchor: CGPoint {
    let base: CGPoint
    switch spot {
    case .table: base = CGPoint(x: 1010, y: 1590)
    case .chair: base = CGPoint(x: 542, y: 1480)
    case .rug: base = CGPoint(x: 380, y: 1830)
    case .sill: base = CGPoint(x: 936, y: 1444)
    case .shelf: base = CGPoint(x: 270, y: 972)
    case .wall: base = CGPoint(x: 280, y: 656)
    }
    return CGPoint(x: base.x + offset * (spot == .chair ? 75 : 26), y: base.y)
  }

  var span: CGFloat {
    switch spot {
    case .table, .shelf, .sill: 138 * scale
    case .chair, .rug: 210 * scale
    case .wall: 168 * scale
    }
  }

  @MainActor func draw(in c: CGContext) {
    guard let picture = picture else { return }
    let factor = span / max(picture.size.width, picture.size.height)
    let w = picture.size.width * factor
    let h = picture.size.height * factor
    c.saveGState()
    defer { c.restoreGState() }
    c.translateBy(x: anchor.x, y: anchor.y)
    let wood = UIColor(red: 0.32, green: 0.16, blue: 0.08, alpha: 1)
    let edge = UIColor(red: 0.74, green: 0.48, blue: 0.25, alpha: 1)
    if spot == .table {
      c.setFillColor(UIColor.black.withAlphaComponent(0.32).cgColor)
      c.fillEllipse(in: CGRect(x: -108, y: 157, width: 216, height: 40))
      c.setFillColor(wood.cgColor)
      for x in [-76, 60] { c.fill(CGRect(x: x, y: 8, width: 16, height: 168)) }
      c.fillEllipse(in: CGRect(x: -112, y: -17, width: 224, height: 56))
      c.setFillColor(edge.cgColor)
      c.fillEllipse(in: CGRect(x: -112, y: -30, width: 224, height: 56))
    } else if spot == .shelf || spot == .sill {
      c.setFillColor(wood.cgColor)
      c.fill(CGRect(x: -115, y: 0, width: 230, height: 18))
      c.setFillColor(edge.cgColor)
      c.fill(CGRect(x: -115, y: -5, width: 230, height: 8))
    }
    let rect = CGRect(x: -w / 2, y: -h, width: w, height: h)
    if spot == .wall {
      c.setShadow(offset: CGSize(width: 6, height: 8), blur: 12)
      c.setFillColor(wood.cgColor)
      c.fill(rect.insetBy(dx: -17, dy: -17))
      c.setFillColor(UIColor(red: 1, green: 0.92, blue: 0.77, alpha: 1).cgColor)
      c.fill(rect.insetBy(dx: -10, dy: -10))
    } else {
      c.setShadow(offset: .zero, blur: 10)
      c.setFillColor(UIColor.black.withAlphaComponent(0.37).cgColor)
      c.fillEllipse(in: CGRect(x: -w * 0.47, y: -8, width: w * 0.94, height: 17))
    }
    c.setShadow(
      offset: CGSize(width: 4, height: 4), blur: 6,
      color: UIColor.black.withAlphaComponent(0.32).cgColor)
    picture.draw(in: rect)
  }

  @MainActor var picture: UIImage? {
    switch source {
    case .photo(let bytes): return UIImage(data: bytes)
    case .keepsake(let kind): return kind.paint(tint.color)
    }
  }
}

extension Belonging.Keepsake {
  @MainActor func paint(_ color: UIColor) -> UIImage {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 2
    let height: CGFloat =
      switch self {
      case .glasses: 62
      case .blanket, .book: 78
      case .tea, .card: 102
      default: 148
      }
    return UIGraphicsImageRenderer(size: CGSize(width: 150, height: height), format: format).image {
      ctx in
      let c = ctx.cgContext
      let cream = UIColor(red: 1, green: 0.92, blue: 0.74, alpha: 1)
      let dark = UIColor(red: 0.24, green: 0.115, blue: 0.05, alpha: 1)
      let gold = UIColor(red: 0.94, green: 0.69, blue: 0.29, alpha: 1)
      func shape(_ rect: CGRect, _ fill: UIColor, _ radius: CGFloat = 0) {
        let path = UIBezierPath(roundedRect: rect, cornerRadius: radius)
        fill.setFill()
        path.fill()
        dark.withAlphaComponent(0.5).setStroke()
        path.lineWidth = 1.3
        path.stroke()
      }
      func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ fill: UIColor) {
        fill.setFill()
        c.fillEllipse(in: CGRect(x: x, y: y, width: w, height: h))
      }
      func line(_ a: CGPoint, _ b: CGPoint, _ ink: UIColor, _ width: CGFloat) {
        c.setStrokeColor(ink.cgColor)
        c.setLineWidth(width)
        c.setLineCap(.round)
        c.move(to: a)
        c.addLine(to: b)
        c.strokePath()
      }
      switch self {
      case .tea:
        oval(4, 76, 142, 25, dark)
        oval(4, 72, 142, 25, cream)
        c.setStrokeColor(color.cgColor)
        c.setLineWidth(11)
        c.strokeEllipse(in: CGRect(x: 95, y: 25, width: 45, height: 40))
        shape(CGRect(x: 16, y: 14, width: 97, height: 74), color, 27)
        oval(16, 3, 97, 25, cream)
        oval(21, 8, 87, 17, dark)
        oval(29, 11, 68, 9, UIColor.brown)
        line(CGPoint(x: 27, y: 32), CGPoint(x: 30, y: 56), cream.withAlphaComponent(0.6), 4)
        oval(54, 43, 21, 20, cream)
        oval(60, 48, 9, 10, gold)
      case .book:
        shape(CGRect(x: 5, y: 5, width: 140, height: 70), color, 6)
        shape(CGRect(x: 15, y: 46, width: 124, height: 22), cream, 3)
        for y in [51, 56, 62] { line(CGPoint(x: 24, y: y), CGPoint(x: 133, y: y), .brown, 0.6) }
        shape(CGRect(x: 6, y: 4, width: 138, height: 43), color, 5)
        shape(CGRect(x: 49, y: 14, width: 57, height: 20), gold, 2)
        line(CGPoint(x: 58, y: 24), CGPoint(x: 96, y: 24), dark, 1.8)
        shape(CGRect(x: 105, y: 49, width: 10, height: 28), color)
      case .flower:
        for x in [45, 75, 105] {
          let y = x == 75 ? 21 : 49
          line(CGPoint(x: 75, y: 115), CGPoint(x: x, y: y), .systemGreen, 4)
          for i in 0..<6 {
            let angle = Double(i) * .pi / 3
            oval(Double(x) - 9 + 12 * cos(angle), Double(y) - 9 + 12 * sin(angle), 18, 18, color)
          }
          oval(Double(x) - 6, Double(y) - 6, 12, 12, gold)
        }
        shape(CGRect(x: 56, y: 82, width: 38, height: 34), cream, 5)
        shape(CGRect(x: 40, y: 97, width: 70, height: 50), cream, 22)
        shape(CGRect(x: 41, y: 115, width: 68, height: 11), color, 4)
      case .candle:
        oval(16, 123, 118, 24, gold)
        shape(CGRect(x: 40, y: 46, width: 70, height: 91), color, 11)
        oval(40, 39, 70, 19, cream)
        line(CGPoint(x: 75, y: 47), CGPoint(x: 75, y: 27), dark, 3)
        oval(64, 1, 22, 38, gold)
        oval(69, 12, 12, 24, cream)
        line(CGPoint(x: 50, y: 61), CGPoint(x: 50, y: 115), cream.withAlphaComponent(0.5), 4)
      case .glasses:
        for x in [6, 84] {
          line(CGPoint(x: x + 6, y: 23), CGPoint(x: x + 54, y: 4), dark, 5)
          let lens = CGRect(x: x, y: 13, width: 60, height: 45)
          c.setStrokeColor(color.cgColor)
          c.setLineWidth(7)
          c.strokeEllipse(in: lens)
          c.setFillColor(cream.withAlphaComponent(0.32).cgColor)
          c.fillEllipse(in: lens)
        }
        line(CGPoint(x: 66, y: 28), CGPoint(x: 84, y: 28), gold, 6)
      case .blanket:
        for y in [44, 24, 4] {
          shape(CGRect(x: 5, y: y, width: 140, height: 31), color, 13)
          for x in [25, 32, 115, 122] {
            line(CGPoint(x: x, y: y + 2), CGPoint(x: x, y: y + 28), cream, 3)
          }
        }
      case .card:
        shape(CGRect(x: 4, y: 3, width: 142, height: 96), cream, 3)
        shape(CGRect(x: 11, y: 10, width: 128, height: 82), color, 2)
        shape(CGRect(x: 14, y: 13, width: 122, height: 76), cream, 1)
        for y in [32, 46, 60] {
          for x in stride(from: 27, to: 114, by: 9) {
            line(CGPoint(x: x, y: y), CGPoint(x: x + 6, y: y - x % 7), dark, 1.6)
          }
        }
        oval(100, 68, 18, 14, color)
      case .rosary:
        for i in 0..<28 {
          let a = Double(i) * .pi / 14
          oval(69 + 48 * cos(a), 45 + 40 * sin(a), 12, 12, i % 7 == 0 ? gold : color)
        }
        line(CGPoint(x: 75, y: 90), CGPoint(x: 75, y: 112), dark, 3)
        oval(69, 97, 12, 12, color)
        line(CGPoint(x: 75, y: 114), CGPoint(x: 75, y: 144), gold, 8)
        line(CGPoint(x: 62, y: 125), CGPoint(x: 88, y: 125), gold, 8)
      }
    }
  }
}
