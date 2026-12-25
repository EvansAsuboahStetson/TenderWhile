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
  // During a drag, redraw only the area around the print, including its supporting surface.
  @MainActor func dragPreview() -> UIImage {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    return UIGraphicsImageRenderer(size: CGSize(width: 420, height: 720), format: format).image {
      renderer in
      let c = renderer.cgContext
      c.translateBy(x: 210 - restingPoint.x, y: 360 - restingPoint.y)
      draw(in: c)
    }
  }

  @MainActor func draw(in c: CGContext) {
    c.saveGState()
    defer { c.restoreGState() }
    if surface == .chair && !dimensional {
      let clip = UIBezierPath(rect: CGRect(x: 0, y: 0, width: 1600, height: 2400))
      let arm = UIBezierPath()
      arm.move(to: CGPoint(x: 335, y: 1337))
      arm.addLine(to: CGPoint(x: 402, y: 1337))
      arm.addCurve(
        to: CGPoint(x: 471, y: 1595), controlPoint1: CGPoint(x: 469, y: 1398),
        controlPoint2: CGPoint(x: 468, y: 1500))
      arm.addLine(to: CGPoint(x: 404, y: 1595))
      arm.addCurve(
        to: CGPoint(x: 335, y: 1337), controlPoint1: CGPoint(x: 403, y: 1510),
        controlPoint2: CGPoint(x: 395, y: 1375))
      arm.close()
      clip.append(arm)
      clip.usesEvenOddFillRule = true
      clip.addClip()
    }
    c.translateBy(x: restingPoint.x, y: restingPoint.y)
    let wood = UIColor(red: 0.32, green: 0.16, blue: 0.08, alpha: 1)
    drawSupport(in: c)
    // The live renderer supplies the three-dimensional keepsakes.
    guard !dimensional, let picture else { return }
    let factor = displaySpan / max(picture.size.width, picture.size.height)
    let w = picture.size.width * factor
    let h = picture.size.height * factor
    let alpha = picture.cgImage?.alphaInfo
    let cutout =
      alpha == .premultipliedLast || alpha == .premultipliedFirst || alpha == .first
      || alpha == .last
    let framed = surface == .wall || !cutout
    let border: CGFloat = framed ? max(5, min(w, h) * 0.074) : 0
    let rect = CGRect(x: -w / 2, y: -h - border, width: w, height: h)
    let face = rect.insetBy(dx: -border, dy: -border)
    let projection = printTransform
    if surface != .wall {
      c.saveGState()
      c.setShadow(
        offset: CGSize(width: -4, height: 3), blur: 9,
        color: UIColor.black.withAlphaComponent(0.65).cgColor)
      c.setFillColor(UIColor.black.withAlphaComponent(0.45).cgColor)
      c.rotate(by: atan2(projection.b, projection.a))
      let width = face.width * projection.a
      c.fillEllipse(in: CGRect(x: -width / 2, y: -5, width: width, height: 12))
      c.restoreGState()
    }
    c.concatenate(projection)
    let side = CGFloat(sin(angle * .pi / 180)) * (framed ? 13 : 7)
    c.saveGState()
    c.setShadow(
      offset: CGSize(width: -5, height: 5), blur: 8,
      color: UIColor.black.withAlphaComponent(0.48).cgColor)
    if framed {
      let back = face.offsetBy(dx: side, dy: -2)
      c.setFillColor(wood.cgColor)
      c.fill(back)
      c.setShadow(offset: .zero, blur: 0, color: nil)
      c.fill(face.union(back))
      ChairArt.gradient(c, face, [0xb67641, 0x572609, 0x94512a, 0x401c0a])
      c.setStrokeColor(UIColor(red: 1, green: 0.83, blue: 0.54, alpha: 0.8).cgColor)
      c.stroke(face.insetBy(dx: 2, dy: 2), width: 1.5)
      c.setFillColor(UIColor(red: 1, green: 0.94, blue: 0.82, alpha: 1).cgColor)
      c.fill(rect.insetBy(dx: -border * 0.42, dy: -border * 0.42))
    } else {
      // Extrude the subject's actual alpha silhouette without filling its transparent corners.
      let edge = picture.withTintColor(wood, renderingMode: .alwaysOriginal)
      for step in (1...5).reversed() {
        edge.draw(in: rect.offsetBy(dx: side * CGFloat(step) / 5, dy: -CGFloat(step) * 0.32))
        c.setShadow(offset: .zero, blur: 0, color: nil)
      }
    }
    c.restoreGState()
    picture.draw(in: rect)
    if framed { ChairArt.glass(in: rect, context: c) }
  }

  // Draw supports in the furniture layer so the room's colour grade reaches the wood.
  @MainActor private func drawSupport(in c: CGContext) {
    func walnut(_ path: UIBezierPath, _ tones: [Int], vertical: Bool = false) {
      let colors = tones.map {
        UIColor(
          red: CGFloat($0 >> 16) / 255, green: CGFloat(($0 >> 8) & 255) / 255,
          blue: CGFloat($0 & 255) / 255, alpha: 1
        ).cgColor
      }
      guard
        let gradient = CGGradient(
          colorsSpace: CGColorSpaceCreateDeviceRGB(),
          colors: colors as CFArray, locations: nil)
      else { return }
      c.saveGState()
      path.addClip()
      let b = path.bounds
      c.drawLinearGradient(
        gradient, start: b.origin,
        end: CGPoint(x: vertical ? b.minX : b.maxX, y: vertical ? b.maxY : b.minY), options: [])
      if let grain = UIImage(named: "Walnut") {
        grain.draw(
          in: b.insetBy(dx: -b.width * 0.32, dy: -b.height * 0.62),
          blendMode: .softLight, alpha: 0.7)
      }
      c.restoreGState()
    }
    if surface == .table {
      c.saveGState()
      c.setShadow(offset: CGSize(width: -14, height: 2), blur: 24)
      c.setFillColor(UIColor.black.withAlphaComponent(0.29).cgColor)
      c.fillEllipse(in: CGRect(x: -114, y: 149, width: 211, height: 42))
      c.restoreGState()
      let legs: [(CGFloat, CGFloat)] = [(9, 149), (-76, 178), (66, 184)]
      for (x, y) in legs {
        let foot = x * 1.14
        c.saveGState()
        c.setShadow(offset: .zero, blur: 6)
        c.setFillColor(UIColor.black.withAlphaComponent(0.53).cgColor)
        c.fillEllipse(in: CGRect(x: foot - 11, y: y - 3, width: 22, height: 6))
        c.restoreGState()
        let leg = UIBezierPath()
        leg.move(to: CGPoint(x: x - 12, y: 0))
        leg.addLine(to: CGPoint(x: x + 12, y: 0))
        leg.addLine(to: CGPoint(x: foot + 6, y: y))
        leg.addLine(to: CGPoint(x: foot - 6, y: y))
        leg.close()
        walnut(leg, [0x321809, 0x59331d, 0xb67740, 0x48210e])
        walnut(
          UIBezierPath(
            roundedRect: CGRect(x: foot - 6, y: y - 9, width: 12, height: 9), cornerRadius: 2),
          [0x61411b, 0xd7a55e, 0x48260b])
      }
      let disk = CGRect(x: -111, y: -29, width: 222, height: 56)
      walnut(
        UIBezierPath(ovalIn: disk.offsetBy(dx: 0, dy: 16)),
        [0x341908, 0x804421, 0x341d10, 0xb86b35, 0x522b15])
      walnut(UIBezierPath(ovalIn: disk.offsetBy(dx: 0, dy: 4)), [0x743d17, 0xc48146, 0x783b14])
      walnut(UIBezierPath(ovalIn: disk), [0xe0aa72, 0xaf6d40, 0x854526], vertical: true)
    } else if surface == .shelf || surface == .sill || (surface == .wall && dimensional) {
      let ledge = CGRect(x: -115, y: -8, width: 230, height: 21)
      c.saveGState()
      c.setShadow(offset: CGSize(width: -3, height: 7), blur: 8)
      c.setFillColor(UIColor.black.withAlphaComponent(0.48).cgColor)
      c.fill(ledge)
      c.restoreGState()
      walnut(
        UIBezierPath(roundedRect: ledge, cornerRadius: 3), [0x8d522a, 0x693516, 0x43230e],
        vertical: true)
      walnut(
        UIBezierPath(
          roundedRect: ledge.insetBy(dx: 1, dy: 5).offsetBy(dx: 0, dy: -6), cornerRadius: 4),
        [0x8a4b1d, 0xd1945a, 0x9d612d])
    }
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
