enum Together: String, CaseIterable {
  case beside = "Beside You"
  case morning = "One More Morning"
  case quiet = "The Quiet Between Us"
  case storm = "Until the Storm Passes"

  var sky: Weather {
    switch self {
    case .beside: .rain
    case .morning: .mist
    case .quiet: .snow
    case .storm: .thunder
    }
  }
}
