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
  // Both render paths start with a clear tabletop. Extend a strip of the wall
  // or curtain directly above the old pebble, preserving each tile's lighting.
  static let roomAtlas = clearTable(
    "Rooms", area: CGRect(x: 0.184, y: 0.60, width: 0.1, height: 0.047))
  static let lakeAtlas = clearTable(
    "Outlook", area: CGRect(x: 0.81, y: 0.59, width: 0.15, height: 0.05))
  private static func clearTable(_ name: String, area: CGRect) -> UIImage? {
    guard let atlas = UIImage(named: name), let image = atlas.cgImage else { return nil }
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    let width = atlas.size.width / 2
    let height = atlas.size.height / 2
    return UIGraphicsImageRenderer(size: atlas.size, format: format).image { _ in
      atlas.draw(at: .zero)
      for index in 0..<4 {
        let rect = CGRect(
          x: (CGFloat(index % 2) + area.minX) * width, y: (CGFloat(index / 2) + area.minY) * height,
          width: area.width * width, height: area.height * height)
        if let strip = image.cropping(
          to: CGRect(x: rect.minX, y: rect.minY - 3, width: rect.width, height: 3))
        {
          UIImage(cgImage: strip).draw(in: rect)
        }
      }
    }
  }
  private static let artwork = tiles(roomAtlas)
  static var welcomePicture: UIImage? { artwork[.midnight] }
  static var familyPicture: UIImage? { artwork[.dusk] }
  static let outlook = tiles(lakeAtlas)
  private static func tiles(_ source: UIImage?) -> [Light: UIImage] {
    guard let atlas = source?.cgImage else { return [:] }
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
  @ViewBuilder func scene(_ furniture: UIImage) -> some View {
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
            .overlay {
              if let hardware = furniture.cgImage?.cropping(
                to: CGRect(x: 1221, y: 1691, width: 238, height: 98))
              {
                Image(uiImage: UIImage(cgImage: hardware)).resizable()
                  .frame(width: side * 0.144, height: side * 0.055)
                  .position(x: side * 0.234, y: side * 0.718)
              }
              if let tray = furniture.cgImage?.cropping(
                to: CGRect(x: 1292, y: 1433, width: 268, height: 142))
              {
                Image(uiImage: UIImage(cgImage: tray)).resizable().frame(
                  width: side * 0.146, height: side * 0.042
                )
                .position(x: side * 0.234, y: side * 0.635)
              }
            }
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

extension Habitat {
  static let tabletop: UIImage? = {
    guard
      let tile = UIImage(named: "Beside")?.cgImage?.cropping(
        to: CGRect(x: 670, y: 93, width: 534, height: 490))
    else { return nil }
    return UIImage(cgImage: tile)
  }()
  var picture: UIImage? { self == .lake ? nil : UIImage(named: asset) }
}
struct Atmosphere: View {
  let scene: Together?
  let returning: Bool
  let fromSeat: Bool
  let framed: Bool
  let weather: Weather?
  let weatherAudio: WeatherAudio
  let habitat: Habitat
  var surroundings: WeatherAudio? = nil
  var things: [Belonging] = []
  let furniture: UIImage
  let closeArt: UIImage?
  let motion: SeatMotion?
  let light: Light
  let stone: Bool
  let walkStart: Double?
  let seated: Bool
  let ambience: Ambience
  let illumination: Illumination
  var departure: OutdoorWalk? = nil
  var returnReady: (@MainActor @Sendable (OutdoorWalk) -> Void)? = nil
  private var brightness: Double { illumination.lamp }
  @State private var renderer: RoomRenderer?
  @Environment(\.accessibilityReduceMotion) private var reduced
  var body: some View {
    ZStack {
      light.wall
      if let renderer {
        LitRoom(
          scene: scene, returning: returning, fromSeat: fromSeat, framed: framed,
          closeArt: closeArt, weather: weather,
          weatherAudio: weatherAudio, habitat: habitat, surroundings: surroundings,
          furniture: furniture, things: things, motion: motion,
          renderer: renderer, walkStart: walkStart, departure: departure, returnReady: returnReady,
          seated: seated,
          ambience: ambience,
          illumination: illumination
        )
        .animation(reduced ? nil : .easeInOut(duration: 4), value: illumination.sun)
        .animation(reduced ? nil : .easeInOut(duration: 4), value: illumination.weights)
      } else {
        if seated, let picture = habitat.picture ?? Light.outlook[light] {
          Image(uiImage: picture).resizable().overlay {
            if habitat != .lake, closeArt == nil, let table = Habitat.tabletop {
              GeometryReader { geo in
                Image(uiImage: table).resizable().frame(
                  width: geo.size.width * 0.414, height: geo.size.height * 0.296
                ).position(x: geo.size.width * 0.848, y: geo.size.height * 0.741)
              }.clipped()
            }
            Image(uiImage: closeArt ?? furniture).resizable().brightness(light.dark ? -0.28 : 0)
            if closeArt == nil {
              GeometryReader { geo in
                ForEach(things.filter(\.dimensional)) { thing in
                  if let picture = thing.picture {
                    Image(uiImage: picture).resizable().scaledToFit()
                      .frame(width: geo.size.width * thing.displaySpan / 1600)
                      .position(
                        x: geo.size.width * thing.objectCenter.x / 1600,
                        y: geo.size.height * thing.objectCenter.y / 2400)
                  }
                }
              }
            }
          }.brightness((brightness - light.pendant) * 0.19)
            .overlay(
              LinearGradient(
                colors: [.clear, light.wall.opacity(0.88)], startPoint: UnitPoint(x: 0.5, y: 0.79),
                endPoint: .bottom))
        } else {
          light.scene(furniture).id(light).brightness((brightness - light.pendant) * 0.19)
        }
      }
      ZStack {
        if stone {
          Color(red: 0.057, green: 0.036, blue: 0.028)
          if let lake = habitat.picture ?? Light.outlook[light] {
            Image(uiImage: lake).resizable().blur(radius: 10)
              .overlay(
                LinearGradient(
                  colors: [
                    .black.opacity(0.58), .black.opacity(0.38),
                    Color(red: 0.057, green: 0.036, blue: 0.028), .black.opacity(0.96),
                  ], startPoint: .top, endPoint: .bottom))
          }
        }
      }.opacity(stone ? 1 : 0)
    }
    .animation(reduced || ambience == .paused ? nil : .easeInOut(duration: 1.4), value: habitat)
    .animation(reduced ? nil : .easeInOut(duration: 1.35), value: weather)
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
        .accessibilityLabel("Pendant brightness").guideSpot(.light)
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
