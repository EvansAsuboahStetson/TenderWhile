import SwiftUI

struct RotaryPhone: View {
  var body: some View {
    Canvas { context, size in
      context.scaleBy(x: size.width / 180, y: size.height / 120)
      let cream = Color(red: 0.95, green: 0.82, blue: 0.61)
      let brass = Color(red: 0.68, green: 0.39, blue: 0.15)
      func enamel(_ path: Path, _ top: CGFloat, _ height: CGFloat) {
        context.fill(
          path,
          with: .linearGradient(
            Gradient(colors: [.white, cream, cream, brass, .brown]),
            startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: top + height)))
        context.stroke(path, with: .color(.brown.opacity(0.7)), lineWidth: 1.2)
      }
      var cord = Path()
      cord.move(to: CGPoint(x: 25, y: 36))
      for step in 0...44 {
        let t = Double(step) / 44
        cord.addLine(to: CGPoint(x: 24 - 14 * sin(t * 3.14) + 4 * sin(t * 88), y: 37 + 68 * t))
      }
      cord.addLine(to: CGPoint(x: 48, y: 104))
      context.stroke(cord, with: .color(.brown), lineWidth: 3)
      context.fill(
        Path(roundedRect: CGRect(x: 26, y: 92, width: 132, height: 22), cornerRadius: 10),
        with: .color(Color(white: 0.14)))
      var base = Path()
      base.move(to: CGPoint(x: 27, y: 91))
      base.addQuadCurve(to: CGPoint(x: 53, y: 31), control: CGPoint(x: 39, y: 36))
      base.addLine(to: CGPoint(x: 130, y: 31))
      base.addQuadCurve(to: CGPoint(x: 158, y: 92), control: CGPoint(x: 149, y: 38))
      base.addQuadCurve(to: CGPoint(x: 147, y: 108), control: CGPoint(x: 161, y: 108))
      base.addLine(to: CGPoint(x: 38, y: 108))
      base.addQuadCurve(to: CGPoint(x: 27, y: 91), control: CGPoint(x: 23, y: 108))
      enamel(base, 30, 80)
      let receiver = Path(
        roundedRect: CGRect(x: 22, y: 8, width: 140, height: 23), cornerRadius: 11)
      enamel(receiver, 8, 24)
      for x in [16, 130] {
        enamel(
          Path(roundedRect: CGRect(x: x, y: 14, width: 38, height: 31), cornerRadius: 10), 14, 33)
      }
      let dial = Path(ellipseIn: CGRect(x: 56, y: 38, width: 72, height: 62))
      context.fill(
        dial,
        with: .linearGradient(
          Gradient(colors: [.brown, brass, .yellow, brass, .brown]),
          startPoint: CGPoint(x: 56, y: 40), endPoint: CGPoint(x: 112, y: 97)))
      for i in 0..<10 {
        let a = Double(i) * 0.531 + 0.97
        let p = CGPoint(x: 92 + 27 * cos(a), y: 69 + 22 * sin(a))
        context.fill(
          Path(ellipseIn: CGRect(x: p.x - 5.5, y: p.y - 5, width: 11, height: 10)),
          with: .color(Color(white: 0.16)))
        context.draw(
          Text(String((i + 1) % 10)).font(.system(size: 7, weight: .bold)).foregroundColor(cream),
          at: p)
      }
      context.fill(
        Path(ellipseIn: CGRect(x: 77, y: 56, width: 30, height: 26)), with: .color(cream))
      context.draw(
        Text("TW").font(.system(size: 10, weight: .bold, design: .serif)).foregroundColor(.brown),
        at: CGPoint(x: 92, y: 69))
    }.shadow(color: .black.opacity(0.42), radius: 3, x: 1, y: 3)
  }
}
