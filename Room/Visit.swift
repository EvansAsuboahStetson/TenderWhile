enum Light: String, CaseIterable {
  case morning, amber, dusk, midnight
}

struct Visit: Equatable {
  enum Place { case room, walking, chair, stone, outside }
  enum Landing { case stay, returnToRoom }
  enum Action {
    case setDown, finishLanding, interruptLanding
    case enter, sit, hold, toggleStone, rollStone, help, back, leave, toggleMotion
    case approach(reduced: Bool)
    case arrive
    case lighting(Light?)
    case dim(Double)
  }

  private(set) var place = Place.room
  private(set) var landing: Landing?
  private(set) var holdingStone = false
  private(set) var showingHelp = false
  private(set) var override: Light?

  private(set) var motionPaused = false

  func ambience(active: Bool, reduced: Bool) -> Ambience {
    guard place == .chair, !reduced else { return .off }
    return active && !showingHelp && !motionPaused ? .playing : .paused
  }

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
      if showingHelp {
        showingHelp = false
      } else {
        landing = nil
        holdingStone = false
        place = .room
      }
    case .help:
      landing = nil
      if place == .walking { place = .chair }
      showingHelp = true
    default:
      guard !showingHelp else { return }
      switch action {
      case .toggleMotion: if place == .chair { motionPaused.toggle() }
      case .approach(let reduced): if place == .room { place = reduced ? .chair : .walking }
      case .arrive: if place == .walking { place = .chair }
      case .sit: place = .chair
      case .hold: place = .stone
      case .toggleStone:
        guard place == .stone else { return }
        holdingStone.toggle()
        landing = holdingStone ? nil : .stay
      case .rollStone:
        guard place == .stone else { return }
        landing = nil
        holdingStone = true
      case .setDown:
        guard place == .stone else { return }
        if holdingStone {
          holdingStone = false
          landing = .returnToRoom
        } else if landing == nil {
          place = .room
        } else {
          send(.back)
        }
      case .finishLanding:
        guard place == .stone, let destination = landing else { return }
        landing = nil
        if destination == .returnToRoom { place = .room }
      case .interruptLanding: landing = nil
      case .lighting(let value):
        override = value
        dimmer = nil
      case .dim(let value): dimmer = min(1, max(0, value))
      default: break
      }
    }
  }
}
