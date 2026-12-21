import Foundation

enum Light: String, CaseIterable {
  case morning, amber, dusk, midnight
}

struct Visit: Equatable {
  enum Place { case room, walking, chair, stone, outside }
  enum Landing: Equatable {
    case stay, returnToRoom
    case glide(Double)
  }
  enum Action {
    case glide(Double)
    case setDown, finishLanding, interruptLanding
    case enter, sit, hold, toggleStone, rollStone, help, back, leave, toggleMotion
    case approach(reduced: Bool)
    case walkBack(reduced: Bool)
    case arrive
    case lighting(Light?)
    case weather(Weather?)
    case together(Together, reduced: Bool)
    case toggleWeatherAudio
    case dim(Double)
  }

  private(set) var place = Place.room
  private var fromChair = false
  private(set) var landing: Landing?
  private(set) var holdingStone = false
  private(set) var showingHelp = false
  private(set) var override: Light?

  private(set) var returning = false
  private(set) var fromSeat = false
  private(set) var scene: Together?
  private var roomWeather: Weather?
  private var roomDimmer: Double?
  var weather: Weather? { scene?.sky ?? roomWeather }
  private mutating func endScene() {
    guard scene != nil else { return }
    returning = false
    scene = nil
    fromSeat = false
    dimmer = roomDimmer
  }
  private(set) var weatherAudio = false
  func soundscape(active: Bool) -> Weather? {
    guard active, weatherAudio, place == .chair, !showingHelp, !motionPaused else { return nil }
    return weather
  }
  private(set) var motionPaused = false

  func ambience(active: Bool, reduced: Bool) -> Ambience {
    guard place == .chair || (place == .walking && scene != nil), !reduced else { return .off }
    return active && !showingHelp && !motionPaused ? .playing : .paused
  }

  private var dimmer: Double?

  func brightness(for light: Light) -> Double {
    dimmer ?? light.pendant
  }

  func light(at localHour: Int) -> Light {
    Illumination.clock(Double(localHour), preset: weather?.light ?? override).light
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
        place = fromChair ? .chair : .room
        if place == .room { endScene() }
        fromChair = false
      }
    case .help:
      landing = nil
      if place == .walking { send(.arrive) }
      showingHelp = true
    default:
      guard !showingHelp else { return }
      switch action {
      case .toggleMotion: if place == .chair { motionPaused.toggle() }
      case .approach(let reduced): if place == .room { place = reduced ? .chair : .walking }
      case .walkBack(let reduced):
        guard place == .chair, scene != nil else { return }
        if reduced || motionPaused {
          send(.back)
        } else {
          returning = true
          place = .walking
        }
      case .arrive:
        guard place == .walking else { return }
        if returning { send(.back) } else { place = .chair }
      case .sit: place = .chair
      case .hold:
        guard place == .room || place == .chair else { return }
        fromChair = place == .chair
        place = .stone
      case .glide(let force):
        guard place == .stone, landing == nil, force.isFinite else { return }
        holdingStone = false
        landing = .glide(max(-1, min(1, force)))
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
        } else {
          send(.back)
        }
      case .finishLanding:
        guard place == .stone, let destination = landing else { return }
        landing = nil
        if destination == .returnToRoom { send(.back) }
      case .interruptLanding: landing = nil
      case .toggleWeatherAudio: weatherAudio.toggle()
      case .together(let choice, let reduced):
        guard place == .room || place == .chair else { return }
        if scene == nil {
          roomDimmer = dimmer
          fromSeat = place == .chair
          if !motionPaused && !reduced { place = .walking } else { place = .chair }
        }
        scene = choice
        dimmer = nil

      case .weather(let sky):
        guard place != .walking else { return }
        endScene()
        roomWeather = sky
        dimmer = nil
      case .lighting(let value):
        guard place != .walking else { return }
        endScene()
        roomWeather = nil
        override = value
        dimmer = nil
      case .dim(let value): dimmer = min(1, max(0, value))
      default: break
      }
    }
  }
}

extension Visit {
  var followsTime: Bool { weather == nil && override == nil }

  func illumination(at date: Date, site: SolarSite?, calendar: Calendar = .current) -> Illumination
  {
    var result: Illumination
    if followsTime, let site {
      let p = site.position(at: date)
      result = .solar(p.altitude, direction: p.direction)
    } else {
      let time = calendar.dateComponents([.hour, .minute, .second], from: date)
      let hour =
        Double(time.hour ?? 0) + Double(time.minute ?? 0) / 60 + Double(time.second ?? 0) / 3600
      result = .clock(hour, preset: weather?.light ?? override)
    }
    if let dimmer { result.lamp = dimmer }
    return result
  }
}
