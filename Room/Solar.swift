import Foundation

/// NOAA General Solar Position Calculations. UTC eliminates civil offsets and DST.
/// Evaluate elevation directly so polar nights and days need no invented crossings.
struct SolarSite: Equatable, Sendable {
  private let latitude, longitude: Double
  init?(latitude: Double, longitude: Double) {
    guard (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
    self.latitude = latitude * .pi / 180
    self.longitude = longitude
  }

  func position(at date: Date) -> (altitude: Double, direction: Double) {
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(secondsFromGMT: 0)!
    let year = utc.dateInterval(of: .year, for: date)!
    let days = date.timeIntervalSince(year.start) / 86400
    let g = 2 * Double.pi * (days - 0.5) / (year.duration / 86400)
    let equation =
      229.18
      * (0.000075 + 0.001868 * cos(g) - 0.032077 * sin(g)
        - 0.014615 * cos(2 * g) - 0.040849 * sin(2 * g))
    let dec =
      0.006918 - 0.399912 * cos(g) + 0.070257 * sin(g)
      - 0.006758 * cos(2 * g) + 0.000907 * sin(2 * g)
      - 0.002697 * cos(3 * g) + 0.00148 * sin(3 * g)
    let angle = ((days - floor(days)) * 360 + longitude + equation / 4 - 180) * .pi / 180
    let height = sin(latitude) * sin(dec) + cos(latitude) * cos(dec) * cos(angle)
    return (asin(max(-1, min(1, height))) * 180 / .pi, 0.5 + 0.5 * sin(angle))
  }
}

struct Illumination: Equatable {
  let weights: SIMD4<Double>
  let sun, gold, blue: Double
  var lamp: Double
  var light: Light {
    let peak = weights.max()
    if weights.x == peak && weights.y != peak { return .morning }
    if weights.y == peak && weights.z != peak { return .amber }
    if weights.z == peak && weights.w != peak { return .dusk }
    return .midnight
  }

  private static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
    let t = max(0, min(1, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)
  }

  static func solar(_ altitude: Double, direction: Double) -> Self {
    // Centre the amber-to-dusk blend on the apparent horizon (-0.833 degrees).
    let day = smooth(4, 16, altitude)
    let above = smooth(-3.833, 2.167, altitude)
    let twilight = smooth(-12, -4, altitude)
    let gold = above - day
    let blue = (1 - above) * twilight
    let weights = SIMD4(day, gold, blue, 1 - twilight)
    return Self(
      weights: weights, sun: direction, gold: gold, blue: blue,
      lamp: 0.64 * gold + 0.83 * blue + 0.46 * weights.w)
  }

  static func clock(_ hour: Double, preset: Light?) -> Self {
    let sun = max(0, min(1, (hour - 6) / 15))
    if let preset {
      var w = SIMD4<Double>.zero
      w[Light.allCases.firstIndex(of: preset)!] = 1
      return Self(weights: w, sun: sun, gold: 0, blue: 0, lamp: preset.pendant)
    }
    let morning = smooth(5.5, 6.5, hour)
    let amber = smooth(11.5, 12.5, hour)
    let dusk = smooth(16.5, 17.5, hour)
    let night = smooth(20.5, 21.5, hour)
    let w = SIMD4(morning - amber, amber - dusk, dusk - night, 1 - morning + night)
    return Self(
      weights: w, sun: sun, gold: 0, blue: 0,
      lamp: (w * SIMD4(0, 0.88, 0.68, 0.46)).sum())
  }
}
