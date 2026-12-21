import SwiftUI

extension Light {
  var dark: Bool { self == .midnight || self == .dusk }
  var ink: Color { dark ? Color(red: 1, green: 0.94, blue: 0.82) : .black }
  var wall: Color {
    switch self {
    case .morning: Color(red: 0.97, green: 0.83, blue: 0.68)
    case .amber: Color(red: 0.94, green: 0.47, blue: 0.19)
    case .dusk: Color(red: 0.34, green: 0.17, blue: 0.14)
    case .midnight: Color(red: 0.075, green: 0.078, blue: 0.09)
    }
  }

  // Crop only once. The atlas is row-major in daylight order.
  private static let artwork = tiles("Rooms")
  static let outlook = tiles("Outlook")
  private static func tiles(_ name: String) -> [Light: UIImage] {
    guard let atlas = UIImage(named: name)?.cgImage else { return [:] }
    let side = atlas.width / 2
    let height = atlas.height / 2
    var images: [Light: UIImage] = [:]
    for (index, light) in allCases.enumerated() {
      let tile = CGRect(x: index % 2 * side, y: index / 2 * height, width: side, height: height)
      if let image = atlas.cropping(to: tile.insetBy(dx: 2, dy: 2)) {
        images[light] = UIImage(cgImage: image)
      }
    }
    return images
  }

  // Continue the plaster, cord and floor to the safe-area edges without
  // stretching the furniture. A thin strip preserves the light across the wall.
  @ViewBuilder var scene: some View {
    if let picture = Self.artwork[self], let cg = picture.cgImage {
      GeometryReader { proxy in
        let size = proxy.size
        let side = min(size.width * 1.11, size.height * 0.64)
        let top = size.height * 0.694 - side
        VStack(spacing: 0) {
          ZStack(alignment: .leading) {
            strip(cg, y: 0)
              .overlay(alignment: .leading) {
                // Fill behind the wire with adjacent plaster before diffusing the strip.
                strip(cg, y: 0).offset(x: side * 0.03).mask(alignment: .leading) {
                  Rectangle().frame(width: side * 0.024).offset(x: side * 0.276)
                }
              }
              .blur(radius: 6, opaque: true)
            // The pendant cord runs through the same column of every tile.
            strip(cg, y: 0).mask(alignment: .leading) {
              Rectangle().frame(width: side * 0.012).offset(x: side * 0.282)
            }
          }.frame(height: top).clipped()
          Image(uiImage: picture).resizable().frame(height: side)
          strip(cg, y: cg.height - 6).blur(radius: 9, opaque: true).frame(
            height: size.height - top - side)
        }
        .frame(width: max(side, size.width))
        .frame(width: size.width)
        .clipped()
        .overlay {
          LinearGradient(
            stops: [
              .init(color: wall.opacity(0.65), location: 0),
              .init(color: .clear, location: 0.27),
              .init(color: .clear, location: 0.61),
              .init(color: wall.opacity(0.82), location: 0.74),
              .init(color: wall.opacity(0.96), location: 1),
            ], startPoint: .top, endPoint: .bottom)
        }
      }.accessibilityHidden(true)
    }
  }
  private func strip(_ image: CGImage, y: Int) -> some View {
    let section = image.cropping(to: CGRect(x: 0, y: y, width: image.width, height: 6)) ?? image
    return Image(uiImage: UIImage(cgImage: section)).resizable()
  }
}

struct Atmosphere: View {
  let furniture: UIImage
  let motion: SeatMotion?
  let light: Light
  let stone: Bool
  let walkStart: Double?
  let seated: Bool
  let ambience: Ambience
  let brightness: Double
  let sun: Double
  @State private var renderer: RoomRenderer?
  @Environment(\.accessibilityReduceMotion) private var reduced
  var body: some View {
    ZStack {
      light.wall
      if let renderer {
        LitRoom(
          furniture: furniture, motion: motion, renderer: renderer, walkStart: walkStart,
          seated: seated,
          ambience: ambience,
          light: light, brightness: brightness, sun: sun
        )
        .animation(reduced ? nil : .easeInOut(duration: 4), value: sun)
      } else {
        if seated, let picture = Light.outlook[light] {
          Image(uiImage: picture).resizable().overlay {
            Image(uiImage: furniture).resizable().brightness(light.dark ? -0.28 : 0)
          }.brightness((brightness - light.pendant) * 0.19)
            .overlay(
              LinearGradient(
                colors: [.clear, light.wall.opacity(0.88)], startPoint: UnitPoint(x: 0.5, y: 0.79),
                endPoint: .bottom))
        } else {
          light.scene.id(light).brightness((brightness - light.pendant) * 0.19)
        }
      }
      ZStack {
        light.wall
        RadialGradient(
          colors: [.orange.opacity(0.48), light.wall, .black.opacity(0.09)],
          center: .center, startRadius: 0, endRadius: 480
        )
      }.opacity(stone ? 1 : 0)
    }
    .animation(reduced ? nil : .easeInOut(duration: 1.35), value: light)
    .animation(reduced ? nil : .easeInOut(duration: 0.48), value: stone)
    .ignoresSafeArea().allowsHitTesting(false)
    .task { renderer = await RoomRenderer.load.value }
    .onChange(of: renderer != nil && motion != nil ? ambience : .off, initial: true) { _, next in
      motion?.configure(next)
    }
    .onDisappear { motion?.configure(.off) }
  }
}

struct PendantControl: View {
  let motion: SeatMotion?
  let seated: Bool
  let brightness: Double
  let set: (Double) -> Void
  @Environment(\.accessibilityReduceMotion) private var reduced
  @State private var start: Double?
  var body: some View {
    GeometryReader { proxy in
      let layout = RoomLayout(width: proxy.size.width, height: proxy.size.height)
      let gaze = motion?.gaze ?? Gaze()
      let diameter = max(48, layout.side * 0.17)
      Color.clear.frame(width: diameter, height: diameter)
        .contentShape(Rectangle())
        .gesture(
          DragGesture(minimumDistance: 0)
            .onChanged { drag in
              let initial = start ?? brightness
              start = initial
              if abs(drag.translation.height) > 3 {
                set(initial - drag.translation.height / 170)
              }
            }
            .onEnded { drag in
              if abs(drag.translation.height) <= 3 { toggle() }
              start = nil
            }
        )
        .accessibilityElement()
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Pendant brightness")
        .accessibilityValue(brightness.formatted(.percent.precision(.fractionLength(0))))
        .accessibilityAction { toggle() }
        .accessibilityAdjustableAction { direction in
          set(brightness + (direction == .increment ? 0.1 : -0.1))
        }
        .position(
          x: seated ? proxy.size.width * gaze.lamp.x : layout.lampX,
          y: seated ? proxy.size.height * gaze.lamp.y : layout.lampY
        )
        .allowsHitTesting(!seated || gaze.lampVisible)
        .accessibilityHidden(seated && !gaze.lampVisible)
    }
  }
  private func toggle() {
    withAnimation(reduced ? nil : .easeInOut(duration: 0.65)) { set(brightness > 0 ? 0 : 1) }
  }
}
