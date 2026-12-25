import UIKit

/// Transparent layer in the same coordinates as one 2:3 outlook tile.
@MainActor enum ChairArt {
  static func paperCenter(_ together: Bool) -> CGPoint {
    together ? CGPoint(x: 964, y: 1715) : CGPoint(x: 1252, y: 1586)
  }
  static func make(
    _ chair: Chair, empty: Bool = false, scene: Together? = nil, paper: Bool = false,
    sheet memory: MemorySheet? = nil, things: [Belonging] = []
  )
    -> UIImage
  {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.preferredRange = .standard
    return UIGraphicsImageRenderer(size: CGSize(width: 1600, height: 2400), format: format).image {
      context in
      let c = context.cgContext
      func shadow(_ rect: CGRect, _ blur: CGFloat) {
        c.saveGState()
        c.setShadow(
          offset: .zero, blur: blur, color: UIColor.black.withAlphaComponent(0.92).cgColor)
        c.setFillColor(UIColor(red: 0.11, green: 0.045, blue: 0.01, alpha: 0.52).cgColor)
        c.fillEllipse(in: rect)
        c.restoreGState()
      }
      let sheet = scene == nil ? nil : UIImage(named: "Beside")?.cgImage
      func prop(_ crop: CGRect, _ rect: CGRect) {
        guard let part = sheet?.cropping(to: crop) else { return }
        UIImage(cgImage: part).draw(in: rect)
      }
      if scene != nil {
        shadow(CGRect(x: 0, y: 1890, width: 1100, height: 200), 68)
        prop(
          CGRect(x: 48, y: 27, width: 568, height: 578),
          CGRect(x: -15, y: 990, width: 1080, height: 1100))
      } else {
        shadow(CGRect(x: 205, y: 1565, width: 670, height: 165), 55)
        for (x, y) in [(228, 1664), (437, 1766), (804, 1686)] {
          shadow(CGRect(x: x - 56, y: y - 14, width: 112, height: 26), 16)
        }
        UIImage(named: "Companion")?.draw(in: CGRect(x: 160, y: 1120, width: 760, height: 700))
      }
      if !chair.name.isEmpty {
        c.saveGState()
        if scene != nil {
          c.translateBy(x: 301, y: 1505)
          c.rotate(by: -0.41)
          c.scaleBy(x: 1.93, y: 1.43)
        } else {
          c.translateBy(x: 435, y: 1544)
          c.rotate(by: -0.055)
        }
        let plate = CGRect(x: -32, y: -16, width: 64, height: 32)
        c.setShadow(offset: CGSize(width: 0, height: 2), blur: 4, color: UIColor.black.cgColor)
        let path = UIBezierPath(roundedRect: plate, cornerRadius: 4)
        UIColor.brown.setFill()
        path.fill()
        path.addClip()
        gradient(c, plate, [0x9a632e, 0xffdf91, 0xc58743, 0xf2ca7c])
        let text = chair.name as NSString
        let font = UIFont(name: "Georgia-Bold", size: 18) ?? UIFont.boldSystemFont(ofSize: 18)
        let size = text.size(withAttributes: [.font: font])
        let scale = min(1, 58 / max(size.width, 1))
        c.scaleBy(x: scale, y: scale)
        let origin = CGPoint(x: -size.width / 2, y: -size.height / 2)
        c.setShadow(offset: CGSize(width: 0, height: 1), blur: 0, color: UIColor.white.cgColor)
        text.draw(
          at: origin,
          withAttributes: [
            .font: font, .foregroundColor: UIColor(red: 0.22, green: 0.095, blue: 0.02, alpha: 1),
          ])
        c.restoreGState()
      }
      if scene != nil {
        prop(
          CGRect(x: 670, y: 93, width: 534, height: 490),
          CGRect(x: 610, y: 1450, width: 1240, height: memory == nil ? 1138 : 1340))
        if scene == .morning {
          let framed = chair.photo != nil
          if framed {
            c.saveGState()
            c.translateBy(x: 947, y: 1474)
            c.scaleBy(x: 0.66, y: 0.66)
            c.translateBy(x: -720, y: -1492)
          }
          for x in [770, 934] {
            shadow(CGRect(x: x, y: 1636, width: 136, height: 38), 14)
          }
          prop(
            CGRect(x: 36, y: 810, width: 570, height: 240),
            CGRect(x: 720, y: 1492, width: 400, height: 168))
          if framed { c.restoreGState() }
        }
      }
      c.saveGState()
      if scene != nil {
        c.translateBy(x: memory == nil ? 1300 : 1340, y: memory == nil ? 1670 : 1610)
        c.scaleBy(x: 1.42, y: 1.42)
        c.translateBy(x: -1426, y: -1526)
      }
      // The entrance shader also samples this area of the furniture texture.
      let tray = CGRect(x: 1296, y: 1488, width: 259, height: 76)
      shadow(tray.offsetBy(dx: 4, dy: 10), 9)
      c.saveGState()
      let rim = tray.offsetBy(dx: 0, dy: 9)
      c.addEllipse(in: rim)
      c.clip()
      gradient(c, rim, [0x341708, 0xb26c35, 0x442110, 0x251103])
      c.restoreGState()
      c.saveGState()
      c.addEllipse(in: tray)
      c.clip()
      UIImage(named: "Walnut")?.draw(in: tray.insetBy(dx: -5, dy: -18))
      c.restoreGState()
      c.setStrokeColor(UIColor(red: 1, green: 0.75, blue: 0.41, alpha: 0.56).cgColor)
      c.setLineWidth(2.5)
      c.strokeEllipse(in: tray.insetBy(dx: 2, dy: 2))
      if !empty {
        shadow(CGRect(x: 1364, y: 1511, width: 123, height: 26), 7)
        UIImage(named: "Stone")?.draw(in: CGRect(x: 1351, y: 1448, width: 148, height: 100))
      }
      c.restoreGState()
      if let data = chair.photo, let photo = UIImage(data: data) {
        c.saveGState()
        if scene != nil {
          let morning = scene == .morning
          c.translateBy(x: morning ? 736 : 780, y: 1640)
          let size: CGFloat = morning ? 1.43 : 2.08
          c.scaleBy(x: size, y: size)
          c.translateBy(x: -1164, y: -1549)
        }
        shadow(CGRect(x: 1178, y: 1541, width: 173, height: 24), 14)
        c.saveGState()
        c.translateBy(x: 1164, y: 1549)
        c.scaleBy(x: 0.69, y: 0.69)
        c.rotate(by: 0.036)
        c.concatenate(CGAffineTransform(a: 1, b: 0, c: -0.08, d: 1, tx: 0, ty: 0))
        let frame = CGRect(x: 0, y: -254, width: 183, height: 254)
        gradient(c, frame.offsetBy(dx: 8, dy: -2), [0x612f19, 0x351506])
        gradient(c, frame, [0x643016, 0xab602b, 0x643015, 0x954921, 0x421c0b])
        c.setStrokeColor(UIColor(red: 0.95, green: 0.72, blue: 0.43, alpha: 1).cgColor)
        c.stroke(frame.insetBy(dx: 4, dy: 4), width: 2)
        let mat = frame.insetBy(dx: 12, dy: 12)
        UIColor(red: 1, green: 0.92, blue: 0.78, alpha: 1).setFill()
        c.fill(mat)
        let glass = mat.insetBy(dx: 6, dy: 6)
        let fit = min(glass.width / photo.size.width, glass.height / photo.size.height)
        let w = photo.size.width * fit
        let h = photo.size.height * fit
        photo.draw(in: CGRect(x: glass.midX - w / 2, y: glass.midY - h / 2, width: w, height: h))
        Self.glass(in: glass, context: c)
        c.restoreGState()
        c.restoreGState()
      }
      if memory == nil {
        let center = paperCenter(scene != nil)
        c.saveGState()
        c.translateBy(x: center.x, y: center.y)
        c.rotate(by: -0.064)
        let scale: CGFloat = scene == nil ? 0.56 : 1
        c.scaleBy(x: scale, y: scale)
        c.concatenate(CGAffineTransform(a: 1, b: 0, c: -0.4, d: 1, tx: 0, ty: 0))
        let page = CGRect(x: -117, y: paper ? -30 : -43, width: 234, height: paper ? 60 : 86)
        c.setShadow(offset: CGSize(width: 4, height: 8), blur: 13, color: UIColor.black.cgColor)
        UIColor.brown.setFill()
        c.fill(page.offsetBy(dx: 1, dy: 4))
        c.setShadow(offset: .zero, blur: 0, color: nil)
        gradient(c, page, [0xc59a64, 0xffedc7, 0xe3bd84])
        c.setStrokeColor(UIColor(white: 1, alpha: 0.7).cgColor)
        c.stroke(page.insetBy(dx: 1, dy: 1), width: 1.5)
        if paper {
          c.beginPath()
          c.move(to: page.origin)
          c.addLine(to: CGPoint(x: 1, y: 14))
          c.addLine(to: CGPoint(x: page.maxX, y: page.minY))
          c.closePath()
          c.setShadow(offset: CGSize(width: 0, height: 3), blur: 4, color: UIColor.brown.cgColor)
          UIColor(red: 1, green: 0.92, blue: 0.76, alpha: 1).setFill()
          c.fillPath()
        } else {
          // The cut edges and a pencil distinguish a fresh sheet from a sealed letter.
          gradient(c, page.offsetBy(dx: -4, dy: -4), [0xe2ba85, 0xfff5df, 0xffe4b8])
          c.rotate(by: 0.14)
          let pencil = CGRect(x: 74, y: -54, width: 11, height: 90)
          c.setShadow(offset: CGSize(width: 3, height: 2), blur: 4, color: UIColor.brown.cgColor)
          gradient(c, pencil, [0x402318, 0xad6839, 0x542717])
          gradient(c, CGRect(x: 74, y: -48, width: 11, height: 8), [0x89532a, 0xffdf91, 0xb88340])
          c.move(to: CGPoint(x: 74, y: 36))
          c.addLine(to: CGPoint(x: 80, y: 49))
          c.addLine(to: CGPoint(x: 85, y: 36))
          c.setFillColor(UIColor.brown.cgColor)
          c.fillPath()
        }
        c.restoreGState()
      }
      if let memory { drawSheet(memory, together: scene != nil, in: c) }
      if scene == .storm {
        prop(
          CGRect(x: 516, y: 638, width: 725, height: 604),
          CGRect(x: -135, y: 1680, width: 1800, height: 1240))
      }
      let pull = drawerCenter(scene != nil)
      c.saveGState()
      c.translateBy(x: pull.x, y: pull.y)
      if scene == nil { c.scaleBy(x: 0.64, y: 0.64) }
      let face = CGRect(x: -170, y: -62, width: 340, height: 124)
      let seam = UIBezierPath(roundedRect: face, cornerRadius: 14)
      c.saveGState()
      seam.addClip()
      c.setAlpha(0.22)
      gradient(c, face, [0xffbe71, 0x713109, 0x280d00])
      c.restoreGState()
      UIColor.black.withAlphaComponent(0.85).setStroke()
      seam.lineWidth = 8
      seam.stroke()
      c.setShadow(offset: CGSize(width: 0, height: 9), blur: 9, color: UIColor.black.cgColor)
      for x in [-102, 102] {
        let disk = CGRect(x: x - 23, y: -23, width: 46, height: 46)
        c.saveGState()
        c.addEllipse(in: disk)
        c.clip()
        gradient(c, disk, [0xffe3a3, 0xc68940, 0x542e15])
        c.restoreGState()
      }
      let bar = CGRect(x: -109, y: -15, width: 218, height: 30)
      c.setFillColor(UIColor.brown.cgColor)
      c.fill(bar)
      gradient(c, bar, [0xa46226, 0xffefbd, 0xffdb82, 0x743408])
      c.setShadow(offset: .zero, blur: 0, color: nil)
      c.setFillColor(UIColor(red: 1, green: 0.98, blue: 0.8, alpha: 0.95).cgColor)
      c.fill(CGRect(x: -108, y: -10, width: 216, height: 5))
      c.restoreGState()
      if scene == nil {
        for item in things.sorted(by: { $0.restingPoint.y < $1.restingPoint.y }) {
          item.draw(in: c)
        }
      }
    }
  }
  static func drawerCenter(_ together: Bool) -> CGPoint {
    together ? CGPoint(x: 1220, y: 1940) : CGPoint(x: 1340, y: 1740)
  }
  // Artwork and hit targets share this projection on the tabletop.
  static func sheetRect(together: Bool, count: Int) -> CGRect {
    let width: CGFloat =
      together ? (count == 1 ? 262 : count == 2 ? 392 : 572) : (count == 1 ? 192 : 314)
    let center: CGFloat = together ? 1070 : 1300
    return CGRect(
      x: center - width / 2, y: together ? 1668 : 1566, width: width, height: together ? 114 : 62)
  }

  private static func drawSheet(_ sheet: MemorySheet, together: Bool, in c: CGContext) {
    let rect = sheetRect(together: together, count: sheet.prints.count)
    let edge: CGFloat = together ? 10 : 5
    c.saveGState()
    c.translateBy(x: rect.midX, y: rect.midY)
    c.rotate(by: -0.042)
    c.concatenate(CGAffineTransform(a: 1, b: 0, c: -0.27, d: 1, tx: 0, ty: 0))
    c.translateBy(x: -rect.midX, y: -rect.midY)
    c.setShadow(offset: CGSize(width: 3, height: 6), blur: 9, color: UIColor.black.cgColor)
    UIColor.brown.setFill()
    c.fill(rect.offsetBy(dx: 0, dy: 3))
    c.setShadow(offset: .zero, blur: 0, color: nil)
    gradient(c, rect, [0xd8b481, 0xfff3db, 0xe8d4b5])
    drawPrints(sheet, in: rect, edge: edge, context: c)
    c.restoreGState()
  }

  // Draw the same ordered strip before applying the tabletop perspective.
  static func collageImage(_ sheet: MemorySheet) -> UIImage {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let rect = CGRect(x: 0, y: 0, width: 232 * sheet.prints.count + 12, height: 224)
    return UIGraphicsImageRenderer(size: rect.size, format: format).image { renderer in
      gradient(renderer.cgContext, rect, [0xd8b481, 0xfff3db, 0xe8d4b5])
      drawPrints(sheet, in: rect, edge: 12, context: renderer.cgContext)
    }
  }

  private static func drawPrints(
    _ sheet: MemorySheet, in rect: CGRect, edge: CGFloat, context c: CGContext
  ) {
    let stride = (rect.width - edge) / CGFloat(sheet.prints.count)
    for (i, data) in sheet.prints.enumerated() {
      guard let photo = UIImage(data: data) else { continue }
      let frame = CGRect(
        x: rect.minX + edge + stride * CGFloat(i), y: rect.minY + edge,
        width: stride - edge, height: rect.height - 2 * edge)
      c.saveGState()
      c.setShadow(
        offset: CGSize(width: 1, height: 1.4), blur: 2,
        color: UIColor.black.withAlphaComponent(0.4).cgColor)
      c.setFillColor(UIColor(white: 0.99, alpha: 1).cgColor)
      c.fill(frame.insetBy(dx: -edge * 0.23, dy: -edge * 0.23))
      c.setShadow(offset: .zero, blur: 0, color: nil)
      c.clip(to: frame)
      // Crop in print space before foreshortening the sheet.
      let ratio = photo.size.width / photo.size.height
      let aspect: CGFloat = sheet.prints.count == 1 ? 1.5 : 1.10
      let w =
        frame.width * (sheet.prints.count == 1 ? min(1, ratio / aspect) : max(1, ratio / aspect))
      let h =
        frame.height * (sheet.prints.count == 1 ? min(1, aspect / ratio) : max(1, aspect / ratio))
      photo.draw(in: CGRect(x: frame.midX - w / 2, y: frame.midY - h / 2, width: w, height: h))
      c.restoreGState()
    }
  }

  static func glass(in rect: CGRect, context c: CGContext) {
    c.saveGState()
    c.clip(to: rect)
    c.setStrokeColor(UIColor.black.withAlphaComponent(0.36).cgColor)
    c.stroke(rect, width: 3)
    c.setAlpha(0.13)
    gradient(c, rect, [0xfff9de, 0xfff9de, 0x322010, 0x805533])
    c.setFillColor(UIColor.white.cgColor)
    for (start, width) in [(0.31, 0.17), (0.53, 0.035)] {
      let x = rect.minX + rect.width * start
      c.move(to: CGPoint(x: x, y: rect.minY))
      c.addLine(to: CGPoint(x: x + width * rect.width, y: rect.minY))
      c.addLine(to: CGPoint(x: x + (width - 0.54) * rect.width, y: rect.maxY))
      c.addLine(to: CGPoint(x: x - 0.54 * rect.width, y: rect.maxY))
      c.closePath()
      c.fillPath()
    }
    c.restoreGState()
  }

  static func gradient(_ c: CGContext, _ rect: CGRect, _ values: [Int]) {
    let colors = values.map { v in
      UIColor(
        red: CGFloat(v >> 16) / 255, green: CGFloat((v >> 8) & 255) / 255,
        blue: CGFloat(v & 255) / 255, alpha: 1
      ).cgColor
    }
    guard
      let g = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: nil)
    else { return }
    c.saveGState()
    c.clip(to: rect)
    c.drawLinearGradient(
      g, start: rect.origin, end: CGPoint(x: rect.maxX, y: rect.maxY), options: [])
    c.restoreGState()
  }
}
