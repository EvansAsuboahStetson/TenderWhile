import UIKit

/// Transparent layer in the same coordinates as one 2:3 outlook tile.
@MainActor enum ChairArt {
  static func make(_ chair: Chair, empty: Bool = false) -> UIImage {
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
      shadow(CGRect(x: 205, y: 1565, width: 670, height: 165), 55)
      for (x, y) in [(228, 1664), (437, 1766), (804, 1686)] {
        shadow(CGRect(x: x - 56, y: y - 14, width: 112, height: 26), 16)
      }
      UIImage(named: "Companion")?.draw(in: CGRect(x: 160, y: 1120, width: 760, height: 700))
      if !chair.name.isEmpty {
        c.saveGState()
        c.translateBy(x: 435, y: 1544)
        c.rotate(by: -0.055)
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
      // The entrance shader also samples this area of the furniture texture.
      let tray = CGRect(x: 1296, y: 1488, width: 259, height: 76)
      shadow(tray.offsetBy(dx: 4, dy: 10), 9)
      c.saveGState()
      c.addEllipse(in: tray)
      c.clip()
      UIImage(named: "Walnut")?.draw(in: tray.insetBy(dx: -5, dy: -18))
      c.restoreGState()
      if !empty {
        shadow(CGRect(x: 1364, y: 1511, width: 123, height: 26), 7)
        UIImage(named: "Stone")?.draw(in: CGRect(x: 1351, y: 1448, width: 148, height: 100))
      }
      if let data = chair.photo, let photo = UIImage(data: data) {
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
        c.setAlpha(0.13)
        gradient(c, glass, [0xfff9de, 0xfff9de, 0x322010, 0x805533])
        c.restoreGState()
      }
    }
  }
  private static func gradient(_ c: CGContext, _ rect: CGRect, _ values: [Int]) {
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
