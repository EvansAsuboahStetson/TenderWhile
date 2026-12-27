import SwiftUI

enum GuideSpot: String, CaseIterable {
  case menu = "Menu"
  case music = "Music"
  case chair = "Chair"
  case second = "Second chair"
  case stone = "Stone"
  case drawer = "Drawer"
  case clock = "Clock"
  case phone = "Phone"
  case window = "Window"
  case quiet = "Quiet mode"
  case outside = "Outside"
  case leave = "Leave something"
  case remember = "Remember"
  case record = "Record"
  case candle = "Candle"
  case inside = "Go inside"
  case write = "Write"
  case speak = "Speak"
  case paper = "Paper"
  case weather = "Weather"
  case pause = "Motion"
  case back = "Back"
  case light = "Lamp"
  case sit = "Sit"
  case exit = "Exit quiet mode"
  case sound = "Sound"
  case choices = "Choices"
  case tray = "Stone tray"

  var explanation: String {
    switch self {
    case .menu:
      #if FAMILY_CONNECTIONS
        "At the entrance, open the menu for Switch places, Their Things, Family rooms, Telephone and Privacy."
      #else
        "At the entrance, open the menu for Switch places, Their Things, Telephone and Privacy."
      #endif
    case .music: "Open Our Songs to choose music for this place."
    case .chair, .sit:
      "Sit by the window. From there, tap the second chair to give it a name or photo."
    case .second: "Tap for chair options. Touch and hold to change the name or photograph."
    case .stone: "Tap the stone to hold it or put it down. Write and Speak let you keep a thought."
    case .tray:
      "Tap the tray to open the stone. There you can hold it, write a thought or record your voice."
    case .drawer:
      "Open the drawer for letters and photos. For all saved memories, use Remember at the entrance."
    case .clock: "Tap the clock to choose a meaningful date and set an optional reminder."
    case .phone: "Open Telephone to preview sitting together or start a SharePlay session."
    case .window: "Tap the view to change the scenery, weather or time of day."
    case .quiet:
      "Let the controls fade away. Tap the view to show them again, then choose Exit quiet mode."
    case .outside: "Tap the sun to sit outdoors. Go inside brings you back to the indoor chair."
    case .leave: "Write a letter, add photos or record a voice note. Choose where to save it."
    case .remember: "Find saved memories in this place by date. Use the filters to narrow the list."
    case .record: "Tap the record to play or pause. Choose music in Our Songs."
    case .candle: "Tap the candle to light it or put it out."
    case .inside: "Return to the indoor chair in this same place."
    case .write:
      "Write a thought. Save memory adds it to Remember. Save draft keeps it with the stone."
    case .speak: "Record a voice note. You can listen before saving."
    case .paper: "Open the paper to write a letter or read the one on the table."
    case .weather: "Choose the weather for your view."
    case .pause: "Pause or resume movement in the room."
    case .back: "Return to the entrance to leave something or find a memory."
    case .light: "Slide on the lamp to change its brightness."
    case .exit: "Stay seated and return to your usual room settings."
    case .sound: "Turn the sounds of this place on or off."
    case .choices: "Tap the three dots to see more ways to spend time outside."
    }
  }
}

struct GuideAnchors: PreferenceKey {
  static let defaultValue: [GuideSpot: Anchor<CGPoint>] = [:]
  static func reduce(
    value: inout [GuideSpot: Anchor<CGPoint>], nextValue: () -> [GuideSpot: Anchor<CGPoint>]
  ) {
    value.merge(nextValue(), uniquingKeysWith: { _, new in new })
  }
}

extension View {
  func guideSpot(_ spot: GuideSpot) -> some View {
    anchorPreference(key: GuideAnchors.self, value: .center) { [spot: $0] }
  }
}

struct RoomGuide: View {
  let anchors: GuideAnchors.Value
  let close: () -> Void
  @Environment(\.dynamicTypeSize) private var type
  @Environment(\.accessibilityVoiceOverEnabled) private var spoken
  @State private var selected: GuideSpot?
  @State private var list = false
  private let ink = Color(red: 0.14, green: 0.10, blue: 0.08)
  private let cream = Color(red: 1, green: 0.95, blue: 0.84)

  var body: some View {
    GeometryReader { proxy in
      let simple =
        spoken || type.isAccessibilitySize || proxy.size.height < 560 || proxy.size.width < 310
      let spots = GuideSpot.allCases.filter { anchors[$0] != nil }
      let header = min(164.0, proxy.size.height * 0.23)
      ZStack(alignment: .top) {
        Color.black.opacity(0.48).ignoresSafeArea()
        if simple || list {
          VStack {
            HStack {
              if !simple { Button("Map") { list = false } }
              Spacer()
              done
            }
            ScrollView {
              VStack(alignment: .leading, spacing: 16) {
                ForEach(spots, id: \.self) { spot in
                  VStack(alignment: .leading, spacing: 4) {
                    Text(spot.rawValue).font(.headline).accessibilityAddTraits(.isHeader)
                    Text(spot.explanation)
                  }
                }
              }.frame(maxWidth: .infinity, alignment: .leading)
            }
          }.padding(.horizontal, 20).padding(.bottom).background(ink)
        } else {
          let labels = pins(spots, proxy, header)
          ForEach(labels, id: \.spot) { pin in
            Path { line in
              line.move(to: pin.point)
              line.addLine(to: pin.center)
            }.stroke(cream, lineWidth: 1.5).allowsHitTesting(false)
            Circle().fill(cream).frame(width: 7, height: 7).position(pin.point)
              .accessibilityHidden(true)
          }
          ForEach(labels, id: \.spot) { pin in
            Button {
              selected = pin.spot
            } label: {
              Text(pin.spot.rawValue).font(.system(size: 14, weight: .semibold))
                .foregroundStyle(selected == pin.spot ? ink : cream)
                .frame(width: pin.width, height: 32)
                .background(selected == pin.spot ? cream : ink, in: Capsule())
                .overlay(Capsule().stroke(cream, lineWidth: 1))
                .frame(height: 44).contentShape(Rectangle())
            }.position(pin.center)
          }
          VStack(alignment: .leading, spacing: 0) {
            HStack {
              Button("List") { list = true }.frame(minWidth: 44, minHeight: 44)
              Spacer()
              done
            }
            ScrollView {
              VStack(alignment: .leading, spacing: 4) {
                Text(selected?.rawValue ?? "Show me around")
                  .font(.system(.title3, design: .serif).weight(.medium))
                Text(
                  selected?.explanation
                    ?? "Tap a label to see what it does. Choose Done to try it yourself."
                )
                .font(.subheadline).fixedSize(horizontal: false, vertical: true)
              }.frame(maxWidth: .infinity, alignment: .leading)
            }.scrollBounceBehavior(.basedOnSize)
          }.padding(.horizontal, 16).padding(.bottom, 10)
            .frame(height: header).background(ink, in: RoundedRectangle(cornerRadius: 22))
            .padding(.horizontal, 12).padding(.top, 52)
        }
      }.foregroundStyle(cream).buttonStyle(.plain)
        .accessibilityAction(.escape, close)
    }
  }

  private var done: some View {
    Button("Done", action: close).font(.headline).frame(minWidth: 56, minHeight: 44)
      .accessibilityIdentifier("guide.done")
  }

  private struct Pin {
    let spot: GuideSpot
    let point, center: CGPoint
    let width: CGFloat
  }

  private func pins(_ spots: [GuideSpot], _ proxy: GeometryProxy, _ header: CGFloat) -> [Pin] {
    let size = proxy.size
    var result: [Pin] = []
    var used = [CGRect(x: 0, y: 52, width: size.width, height: header)]
    for spot in spots {
      guard let anchor = anchors[spot] else { continue }
      let point = proxy[anchor]
      guard CGRect(origin: .zero, size: size).contains(point) else { continue }
      let width =
        ceil(
          (spot.rawValue as NSString).size(withAttributes: [
            .font: UIFont.systemFont(ofSize: 14, weight: .semibold)
          ]).width) + 24
      let x = min(size.width - width / 2 - 8, max(width / 2 + 8, point.x))
      var best: CGPoint?
      var distance = CGFloat.infinity
      for y in stride(from: CGFloat(24), through: size.height - 22, by: 4) {
        let score = abs(point.y - y)
        guard score < distance else { continue }
        let frame = CGRect(x: x - width / 2, y: y - 22, width: width, height: 44)
        if !used.contains(where: { $0.intersects(frame) }) {
          distance = score
          best = CGPoint(x: x, y: y)
        }
      }
      if let center = best {
        result.append(Pin(spot: spot, point: point, center: center, width: width))
        used.append(CGRect(x: x - width / 2 - 4, y: center.y - 22, width: width + 8, height: 44))
      }
    }
    return result
  }
}
