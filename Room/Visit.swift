enum Light: String, CaseIterable {
  case morning, amber, dusk, midnight
}

struct Visit: Equatable {
  enum Place { case room, chair, stone, outside }
  enum Action {
    case enter, sit, hold, help, back, leave
    case lighting(Light?)
    case dim(Double)
  }

  private(set) var place = Place.room
  private(set) var showingHelp = false
  private(set) var override: Light?

  private var dimmer: Double?

  func brightness(for light: Light) -> Double {
    dimmer ?? light.pendant
  }

  func light(at localHour: Int) -> Light {
    if let override { return override }
    switch localHour {
    case 6..<12: return .morning
    case 12..<17: return .amber
    case 17..<21: return .dusk
    default: return .midnight
    }
  }

  mutating func send(_ action: Action) {
    if place == .outside {
      if case .enter = action { self = Visit() }
      return
    }
    switch action {
    case .leave:
      self = Visit()
      place = .outside
    case .back:
      if showingHelp { showingHelp = false } else { place = .room }
    case .help: showingHelp = true
    default:
      guard !showingHelp else { return }
      switch action {
      case .sit: place = .chair
      case .hold: place = .stone
      case .lighting(let value):
        override = value
        dimmer = nil
      case .dim(let value): dimmer = min(1, max(0, value))
      default: break
      }
    }
  }
}
