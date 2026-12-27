import SwiftUI

struct Mantel: View {
  private static let caseImage = Bundle.main.path(forResource: "Mantel", ofType: "png").flatMap {
    UIImage(contentsOfFile: $0)
  }
  let illumination: Illumination
  let still: Bool
  var engraving = ""
  var inspect = false
  var highlight = false

  var body: some View {
    TimelineView(.periodic(from: .now, by: inspect && !still ? 1 : 60)) { tick in
      let time = MeaningfulDay.local.dateComponents([.hour, .minute, .second], from: tick.date)
      let second = Double(time.second ?? 0)
      let minute = Double(time.minute ?? 0) + second / 60
      let hour = Double((time.hour ?? 0) % 12) + minute / 60
      ZStack {
        Canvas { context, size in
          if let image = Self.caseImage {
            context.draw(Image(uiImage: image), in: CGRect(origin: .zero, size: size))
          }
          let unit = size.width / 400
          context.scaleBy(x: unit, y: unit)
          context.translateBy(x: 198, y: 195)
          let ink = Color(red: 0.18, green: 0.105, blue: 0.048)
          for i in 0..<60 {
            var mark = context
            mark.rotate(by: .degrees(Double(i) * 6))
            let major = i % 5 == 0
            mark.fill(
              Path(CGRect(x: -1, y: -109, width: major ? 2 : 1, height: major ? 7 : 3)),
              with: .color(ink))
            if major {
              let angle = Double(i) * .pi / 30
              let numeral = Text(String(i == 0 ? 12 : i / 5)).font(
                .system(size: 25, design: .serif)
              ).foregroundColor(ink)
              context.draw(numeral, at: CGPoint(x: sin(angle) * 85, y: -cos(angle) * 85))
            }
          }
          func hand(_ angle: Double, _ length: CGFloat, _ width: CGFloat, _ color: Color) {
            var pen = context
            pen.rotate(by: .degrees(angle))
            var path = Path()
            path.move(to: CGPoint(x: 0, y: -length))
            path.addLine(to: CGPoint(x: width, y: -length * 0.61))
            path.addLine(to: CGPoint(x: width * 0.52, y: 14))
            path.addLine(to: CGPoint(x: -width * 0.52, y: 14))
            path.addLine(to: CGPoint(x: -width, y: -length * 0.61))
            path.closeSubpath()
            pen.addFilter(.shadow(color: .black.opacity(0.38), radius: 1.8, x: 1, y: 2))
            pen.fill(path, with: .color(color))
          }
          hand(hour * 30, 64, 5.4, ink)
          hand(minute * 6, 98, 3.4, ink)
          if inspect && !still { hand(second * 6, 101, 1.25, .brown) }
          context.fill(
            Path(ellipseIn: CGRect(x: -7, y: -7, width: 14, height: 14)), with: .color(ink))
          context.fill(
            Path(ellipseIn: CGRect(x: -3, y: -3, width: 6, height: 6)), with: .color(.yellow))
          if !engraving.isEmpty {
            context.draw(
              Text(engraving).font(.system(size: 21, weight: .medium, design: .serif))
                .foregroundColor(ink), at: CGPoint(x: 0, y: 161))
          }
        }
        let glint = still ? 0.0 : 0.045 * sin(second * .pi / 30)
        Circle().fill(
          LinearGradient(
            stops: [
              .init(color: .blue.opacity(0.09 + illumination.blue * 0.16), location: 0),
              .init(color: .white.opacity(0.32), location: 0.22 + glint),
              .init(color: .clear, location: 0.26 + glint),
              .init(color: .clear, location: 0.74),
              .init(color: .orange.opacity(0.09 + illumination.lamp * 0.17), location: 1),
            ], startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .overlay(
          Circle().strokeBorder(
            LinearGradient(
              colors: [.white.opacity(0.58), .brown.opacity(0.36), .black.opacity(0.48)],
              startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: inspect ? 2 : 0.65)
        )
        .scaleEffect(0.575).offset(y: -2)
        .animation(still ? nil : .linear(duration: 1), value: glint)
      }
      .brightness(
        0.04 * illumination.gold - (inspect ? 0.07 : 0.12) * illumination.weights.w
          - (inspect ? 0 : 0.12)
      )
      .shadow(color: .orange.opacity(highlight ? 0.53 : 0), radius: inspect ? 22 : 5)
      .shadow(
        color: .black.opacity(0.55), radius: inspect ? 12 : 2,
        x: (inspect ? 5 : 1.5) * (illumination.lamp - illumination.sun), y: inspect ? 7 : 2)
    }.aspectRatio(1, contentMode: .fit).accessibilityHidden(true)
  }
}

struct WindowClock: View {
  var closeView = false
  let motion: SeatMotion?
  let seated: Bool
  let light: Illumination
  let still: Bool
  let today: Bool
  let open: () -> Void
  var body: some View {
    GeometryReader { proxy in
      let size = proxy.size
      let layout = RoomLayout(width: size.width, height: size.height)
      let gaze = motion?.gaze ?? Gaze()
      let ray = -0.413 - gaze.yaw
      let width = layout.side * (seated ? 0.092 : 0.102)
      let x = seated ? size.width * (0.5 + 0.94 * tan(ray)) : size.width / 2 + layout.side * 0.30
      let y =
        seated
        ? size.height * (0.5 + ((closeView ? -0.085 : 0.052) + gaze.pitch) * cos(0.413) / cos(ray))
        : layout.top + layout.side * 0.326
      if !seated || abs(ray) < 0.51 {
        Button(action: open) {
          VStack(spacing: 0) {
            Mantel(illumination: light, still: still, highlight: today).frame(
              width: width, height: width)
            Rectangle().fill(
              LinearGradient(
                colors: [.brown, .black.opacity(0.93)], startPoint: .top, endPoint: .bottom)
            )
            .frame(width: width * 1.48, height: 4).shadow(radius: 3, y: 4)
          }.frame(minWidth: 48, minHeight: 48).contentShape(Rectangle())
        }.buttonStyle(.plain).guideSpot(.clock).position(x: x, y: y)
          .accessibilityLabel("A day that matters").accessibilityHint(
            "Inspect the clock or choose a date"
          )
          .accessibilityIdentifier("roomClock")
      }
    }.ignoresSafeArea()
  }
}
