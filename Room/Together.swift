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

extension Chair {
  var invitation: String {
    let label = normalized.name
    return label.isEmpty ? "Sit with me" : "Sit with \(label)"
  }
}

extension Habitat {
  var outdoorAsset: String {
    switch self {
    case .lake: "Dock"
    case .ocean: "Beach"
    case .forest: "Porch"
    case .city: "Balcony"
    }
  }
}
