import Foundation

enum Light: String, CaseIterable, Codable, Sendable {
  case morning, amber, dusk, midnight
}

enum Habitat: String, Codable, CaseIterable, Sendable {
  case lake = "Lake House"
  case ocean = "Ocean House"
  case forest = "Forest Cabin"
  case city = "City Apartment"
  var asset: String {
    switch self {
    case .lake: "Lake"
    case .ocean: "Ocean"
    case .forest: "Forest"
    case .city: "City"
    }
  }
}

public struct RoomPreferences: Codable, Equatable, Sendable {
  private var version = 1
  private var habitat: Habitat?
  public var environmentName: String { environment.rawValue }
  var environment: Habitat {
    get { habitat ?? .lake }
    set { habitat = newValue == .lake ? nil : newValue }
  }
  var light: Light?
  var weather: Weather?
  var weatherLight: Light?
  var lamp: Double?
  public init() {}
  public var valid: Bool {
    version == 1 && (lamp.map { (0...1).contains($0) } ?? true)
  }
}

struct Visit: Equatable {
  private(set) var preferences: RoomPreferences
  init(preferences: RoomPreferences = RoomPreferences()) {
    self.preferences = preferences.valid ? preferences : RoomPreferences()
  }
  enum Place { case room, walking, chair, stone, outdoor, outside }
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
    case environment(Habitat)
    case sitOutside, goInside, endQuietMode, toggleCandle
    case toggleEnvironmentSound
    case toggleWeatherAudio
    case dim(Double)
    case automaticLamp
  }

  private(set) var place = Place.room
  private var fromChair = false
  private(set) var landing: Landing?
  private(set) var holdingStone = false
  private(set) var showingHelp = false
  var override: Light? { preferences.light }

  private(set) var returning = false
  private(set) var fromSeat = false
  private(set) var scene: Together?
  private var sceneDimmer: Double?
  private var previousWeatherAudio: Bool?

  var weather: Weather? { place == .outside ? nil : scene?.sky ?? preferences.weather }
  private var dimmer: Double? { scene == nil ? preferences.lamp : sceneDimmer }
  private mutating func endScene() {
    guard scene != nil else { return }
    returning = false
    scene = nil
    if let previousWeatherAudio { weatherAudio = previousWeatherAudio }
    previousWeatherAudio = nil
    fromSeat = false
    sceneDimmer = nil
  }
  private(set) var candle = false
  private(set) var environmentAudio = false
  func environmentSound(active: Bool) -> Habitat? {
    guard active, environmentAudio, place == .chair || place == .outdoor, !showingHelp,
      !motionPaused
    else { return nil }
    return preferences.environment
  }
  private(set) var weatherAudio = false
  func soundscape(active: Bool) -> Weather? {
    guard active, weatherAudio, place == .chair, !showingHelp, !motionPaused else { return nil }
    return weather
  }
  private(set) var motionPaused = false

  func ambience(active: Bool, reduced: Bool) -> Ambience {
    guard place == .chair || place == .outdoor || (place == .walking && scene != nil), !reduced
    else { return .off }
    return active && !showingHelp && !motionPaused ? .playing : .paused
  }

  func brightness(for light: Light) -> Double {
    dimmer ?? light.pendant
  }

  private var presetLight: Light? {
    if scene == nil, weather != nil, let selected = preferences.weatherLight { return selected }
    return weather?.light ?? override
  }

  func light(at localHour: Int) -> Light {
    Illumination.clock(Double(localHour), preset: presetLight).light
  }

  // Losing focus silences playback, but isn't itself a new visit.
  mutating func interrupt() {
    environmentAudio = false
    weatherAudio = false
    previousWeatherAudio = scene == nil ? nil : false
    if place == .walking { send(.arrive) }
    landing = nil
  }

  /// Only called after actual backgrounding, never for a system prompt.
  mutating func reopen(after secondsAway: Int64, protectingDraft: Bool) -> Bool {
    guard place == .outside || (secondsAway >= 300 && !protectingDraft) else {
      return false
    }
    self = Visit(preferences: preferences)
    return true
  }

  mutating func send(_ action: Action) {
    if place == .outside {
      if case .enter = action { place = .room }
      return
    }
    switch action {
    case .leave:
      self = Visit(preferences: preferences)
      place = .outside
    case .back:
      if showingHelp {
        showingHelp = false
      } else {
        if place == .outdoor {
          self = Visit(preferences: preferences)
          return
        }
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
      case .sitOutside:
        guard place == .room || place == .chair else { return }
        let paused = motionPaused
        self = Visit(preferences: preferences)
        place = .outdoor
        motionPaused = paused
      case .toggleCandle: if place == .outdoor { candle.toggle() }
      case .toggleMotion: if place == .chair || place == .outdoor { motionPaused.toggle() }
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
      case .environment(let selection): preferences.environment = selection
      case .toggleEnvironmentSound: environmentAudio.toggle()
      case .toggleWeatherAudio: weatherAudio.toggle()
      case .goInside:
        guard place == .outdoor else { return }
        let paused = motionPaused
        self = Visit(preferences: preferences)
        motionPaused = paused
        place = .chair
      case .endQuietMode:
        guard place == .chair else { return }
        endScene()
      case .together(let choice, let reduced):
        guard place == .room || place == .chair else { return }
        if scene == nil {
          previousWeatherAudio = weatherAudio
          fromSeat = place == .chair
          place = fromSeat || motionPaused || reduced ? .chair : .walking
        }
        scene = choice
        sceneDimmer = nil

      case .weather(let sky):
        guard place != .walking else { return }
        endScene()
        preferences.weatherLight = nil
        preferences.weather = sky
      case .lighting(let value):
        guard place != .walking else { return }
        endScene()
        preferences.weatherLight = nil
        preferences.weather = nil
        preferences.light = value
      case .dim(let value):
        guard value.isFinite else { return }
        let level = min(1, max(0, value))
        if scene == nil { preferences.lamp = level } else { sceneDimmer = level }
      case .automaticLamp:
        if scene == nil { preferences.lamp = nil } else { sceneDimmer = nil }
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
      result = .clock(hour, preset: presetLight)
    }
    if let dimmer { result.lamp = dimmer }
    return result
  }
}
