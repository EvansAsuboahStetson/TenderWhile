import SwiftUI

struct Turntable: View {
  let player: OurSongs
  let still: Bool
  private static let plinth = Bundle.main.path(forResource: "Turntable", ofType: "png").flatMap {
    UIImage(contentsOfFile: $0)
  }
  @State private var arm = false
  var body: some View {
    GeometryReader { g in
      let w = g.size.width
      let size = w * 0.576
      ZStack(alignment: .topLeading) {
        if let image = Self.plinth {
          Image(uiImage: image).resizable().frame(width: w, height: w * 2 / 3)
            .mask(
              RoundedRectangle(cornerRadius: w * 0.044).padding(.horizontal, w * 0.02).padding(
                .vertical, w * 0.012))
        }
        TimelineView(.animation(minimumInterval: 1 / 24, paused: still || !player.playing)) { _ in
          ZStack(alignment: .topLeading) {
            let rotation = still ? 0 : player.time * 200
            ZStack {
              Circle().fill(.black)
              Canvas { ctx, sz in
                for i in 0..<88 {
                  let inset = CGFloat(i) * sz.width * 0.00355
                  ctx.stroke(
                    Path(ellipseIn: CGRect(origin: .zero, size: sz).insetBy(dx: inset, dy: inset)),
                    with: .color(.white.opacity(i % 11 == 0 ? 0.22 : 0.105)),
                    lineWidth: max(0.18, sz.width * 0.0018))
                }
              }.drawingGroup()
              Circle().fill(
                AngularGradient(
                  colors: [
                    .clear, .white.opacity(0.12), .clear, .clear, .white.opacity(0.27),
                    .white.opacity(0.025), .clear, .clear, .white.opacity(0.18), .clear,
                  ], center: .center)
              ).rotationEffect(.degrees(-24 + sin(rotation / 57.3) * 4))
              ZStack {
                Circle().fill(
                  LinearGradient(
                    colors: [
                      Color(red: 0.94, green: 0.73, blue: 0.44),
                      Color(red: 0.65, green: 0.32, blue: 0.14),
                    ], startPoint: .topLeading, endPoint: .bottomTrailing))
                Circle().stroke(.black.opacity(0.47), lineWidth: 0.7).padding(size * 0.019)
                VStack(spacing: size * 0.068) {
                  Text("TENDERWHILE").font(
                    .system(size: size * 0.027, weight: .bold, design: .serif)
                  )
                  .tracking(size * 0.002)
                  Image(systemName: "water.waves").font(.system(size: size * 0.047))
                }.foregroundStyle(.black.opacity(0.78))
              }.frame(width: size * 0.336, height: size * 0.336).rotationEffect(.degrees(rotation))
              Circle().fill(
                .linearGradient(
                  colors: [.white, .brown, .black], startPoint: .topLeading,
                  endPoint: .bottomTrailing
                )
              ).frame(width: size * 0.037).shadow(radius: 1, y: 1)
            }.frame(width: size, height: size).position(x: w * 0.384, y: w * 0.322)
              .id(player.current.id).transition(
                .asymmetric(
                  insertion: .move(edge: .bottom).combined(with: .opacity), removal: .opacity))
            let tracking = player.playing && !still ? player.fraction * 17 : 0
            ZStack(alignment: .top) {
              Capsule().fill(brass).frame(width: w * 0.015, height: w * 0.42)
              RoundedRectangle(cornerRadius: w * 0.006).fill(brass).frame(
                width: w * 0.032, height: w * 0.061
              ).offset(y: w * 0.33)
              RoundedRectangle(cornerRadius: w * 0.005).fill(.black).frame(
                width: w * 0.044, height: w * 0.064
              ).overlay(RoundedRectangle(cornerRadius: 2).stroke(.brown, lineWidth: 1)).offset(
                y: w * 0.384)
              Capsule().fill(brass).frame(width: w * 0.055, height: w * 0.006).offset(
                x: w * 0.035, y: w * 0.398)
              Circle().fill(brass).frame(width: w * 0.058).offset(y: -w * 0.029)
            }.frame(width: w * 0.08, height: w * 0.45, alignment: .top)
              .rotationEffect(.degrees((arm ? 33 : 4) + tracking), anchor: .top)
              .shadow(
                color: .black.opacity(0.72), radius: w * 0.008, x: w * 0.006,
                y: w * (arm ? 0.01 : 0.022)
              )
              .position(x: w * 0.857, y: w * 0.308)
          }.frame(width: w, height: w * 2 / 3)
        }
      }.frame(width: w, height: w * 2 / 3).clipped()
        .animation(still ? nil : .easeInOut(duration: 0.6), value: player.current.id)
    }.aspectRatio(1.5, contentMode: .fit)
      .onAppear { arm = player.playing }
      .onChange(of: player.playing) { _, on in
        withAnimation(still ? nil : .easeInOut(duration: 0.61)) { arm = on }
      }
      .accessibilityHidden(true)
  }
  private var brass: LinearGradient {
    LinearGradient(
      colors: [.brown, .yellow.opacity(0.68), .white, .brown, .black], startPoint: .leading,
      endPoint: .trailing)
  }
}

struct PlayerShelf: View {
  let player: OurSongs
  let light: Light
  let still: Bool
  let open: () -> Void
  var body: some View {
    GeometryReader { geo in
      let layout = RoomLayout(width: geo.size.width, height: geo.size.height)
      let width = layout.side * 0.218
      Button(action: open) {
        ZStack {
          RoundedRectangle(cornerRadius: 2).fill(
            .linearGradient(
              colors: [.brown, Color(white: 0.09)], startPoint: .top, endPoint: .bottom)
          ).frame(width: width * 1.16, height: width * 0.067).offset(y: width * 0.19)
          RoundedRectangle(cornerRadius: 3).fill(Color(red: 0.25, green: 0.11, blue: 0.04)).frame(
            width: width * 0.97, height: width * 0.14
          ).offset(y: width * 0.09)
          Turntable(player: player, still: still).frame(width: width).rotation3DEffect(
            .degrees(69), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
        }.brightness(light.dark ? -0.105 : 0).shadow(color: .black.opacity(0.7), radius: 4, y: 5)
          .frame(minHeight: 48).contentShape(Rectangle())
      }.buttonStyle(.plain).accessibilityLabel("Our Songs").accessibilityHint(
        "Open the record player"
      )
      .position(x: geo.size.width / 2 - layout.side * 0.295, y: layout.top + layout.side * 0.445)
    }.ignoresSafeArea()
  }
}
