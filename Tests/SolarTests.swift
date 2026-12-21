import Foundation
import Testing

@testable import Room

private func instant(_ value: String) throws -> Date {
  try #require(ISO8601DateFormatter().date(from: value))
}

@Test func winterHorizonAndTwilight() throws {
  // Published New York City sunrise 07:16 and sunset 16:31 EST, Dec 21 2026.
  let city = try #require(SolarSite(latitude: 40.71, longitude: -74.01))
  for t in ["12:16", "21:31"] {
    let sun = city.position(at: try instant("2026-12-21T\(t):00Z"))
    #expect(abs(sun.altitude + 0.833) < 0.45)
  }
  let v = Visit()
  let gold = v.illumination(at: try instant("2026-12-21T21:05:00Z"), site: city)
  let blue = v.illumination(at: try instant("2026-12-21T21:56:00Z"), site: city)
  #expect(gold.light == .amber && blue.light == .dusk)
  #expect(blue.blue > 0.7 && gold.gold > 0.7)
  let summer = v.illumination(at: try instant("2026-06-21T20:56:00Z"), site: city)
  #expect(summer.light == .morning && summer.blue == 0)
}

@Test func solarContinuityAndPolarDays() throws {
  #expect(SolarSite(latitude: .nan, longitude: 0) == nil)
  #expect(SolarSite(latitude: 0, longitude: 181) == nil)
  let day = try instant("2026-06-21T00:00:00Z")
  let v = Visit()
  for latitude in [-90.0, -38, 0, 40, 90] {
    let site = try #require(SolarSite(latitude: latitude, longitude: 151))
    var previous = v.illumination(at: day, site: site)
    for minute in 1...1440 {
      let next = v.illumination(at: day.addingTimeInterval(Double(minute * 60)), site: site)
      #expect(abs(next.weights.sum() - 1) < 0.000001 && next.weights.min() >= 0)
      #expect((next.weights - previous.weights).magnitudeMax < 0.12)
      #expect(abs(next.lamp - previous.lamp) < 0.08)
      if latitude == 90 { #expect(next.light == .morning) }
      if latitude == -90 { #expect(next.light == .midnight) }
      previous = next
    }
  }
}

@Test func solarOverrideAndFallback() throws {
  var v = Visit()
  let city = try #require(SolarSite(latitude: 40.71, longitude: -74.01))
  let t = try instant("2026-12-21T21:56:00Z")
  var clock = Calendar(identifier: .gregorian)
  clock.timeZone = try #require(TimeZone(identifier: "America/New_York"))
  let fallback = v.illumination(at: t, site: nil, calendar: clock)
  #expect(fallback.light == .amber && fallback.weights.z > 0)
  v.send(.lighting(.midnight))
  #expect(v.illumination(at: t, site: city).weights.w == 1)
  v.send(.together(.morning, reduced: true))
  #expect(v.illumination(at: t, site: city).weights.x == 1)
  v.send(.lighting(nil))
  v.send(.dim(0.22))
  let live = v.illumination(at: t, site: city, calendar: clock)
  #expect(live.light == .dusk && live.lamp == 0.22 && v.followsTime)
  clock.timeZone = TimeZone(secondsFromGMT: 0)!
  #expect(live == v.illumination(at: t, site: city, calendar: clock))
}

extension SIMD4 where Scalar == Double {
  fileprivate var magnitudeMax: Double { Swift.max(abs(min()), abs(max())) }
}
