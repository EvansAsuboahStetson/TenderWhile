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
  private static let artwork: [Light: UIImage] = {
    guard let atlas = UIImage(named: "Rooms")?.cgImage else { return [:] }
    let side = atlas.width / 2
    var images: [Light: UIImage] = [:]
    for (index, light) in allCases.enumerated() {
      let tile = CGRect(x: index % 2 * side, y: index / 2 * side, width: side, height: side)
      if let image = atlas.cropping(to: tile.insetBy(dx: 2, dy: 2)) {
        images[light] = UIImage(cgImage: image)
      }
    }
    return images
  }()

  @ViewBuilder var scene: some View {
    if let picture = Self.artwork[self] {
      Image(uiImage: picture).resizable().aspectRatio(contentMode: .fit)
        .mask(
          LinearGradient(
            stops: [
              .init(color: .clear, location: 0), .init(color: .black, location: 0.12),
              .init(color: .black, location: 0.91), .init(color: .clear, location: 1),
            ], startPoint: .top, endPoint: .bottom)
        )
        .accessibilityHidden(true)
    }
  }
}

struct Stone: View {
  @Environment(\.accessibilityReduceMotion) private var reduced
  @GestureState private var touching = false
  @State private var latched = false
  private var held: Bool { touching || latched }
  var body: some View {
    Image(uiImage: UIImage(named: "Stone") ?? UIImage()).resizable().scaledToFit()
      .shadow(color: .orange.opacity(held ? 0.65 : 0.15), radius: held ? 36 : 14)
      .brightness(held ? 0.08 : -0.06)
      .scaleEffect(held && !reduced ? 0.96 : 1)
      .animation(reduced ? nil : .easeOut(duration: 0.32), value: held)
      .sensoryFeedback(.impact(weight: .light), trigger: held)
      .contentShape(Rectangle())
      .gesture(DragGesture(minimumDistance: 0).updating($touching) { _, state, _ in state = true })
      .accessibilityElement()
      .accessibilityLabel(latched ? "Release the stone" : "Hold the stone")
      .accessibilityAddTraits(.isButton)
      .accessibilityAction { latched.toggle() }
  }
}
