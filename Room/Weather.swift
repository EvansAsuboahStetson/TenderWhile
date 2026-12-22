enum Weather: String, CaseIterable, Codable, Sendable {
  case rain = "Rain"
  case thunder = "Thunder"
  case mist = "Mist"
  case snow = "Snow"
  var light: Light {
    switch self {
    case .rain: return .dusk
    case .thunder, .snow: return .midnight
    case .mist: return .morning
    }
  }
}
