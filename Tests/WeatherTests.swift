import Testing

@testable import Room

@Test func weatherHasMatchingLightAndRestoresPreviousChoice() {
  var visit = Visit()
  visit.send(.lighting(.amber))
  for (sky, light) in [
    (Weather.rain, Light.dusk), (.thunder, .midnight), (.mist, .morning), (.snow, .midnight),
  ] {
    visit.send(.weather(sky))
    #expect(visit.light(at: 1) == light)
    #expect(visit.brightness(for: light) == light.pendant)
  }
  visit.send(.weather(nil))
  #expect(visit.light(at: 1) == .amber)
  visit.send(.weather(.thunder))
  visit.send(.lighting(nil))
  #expect(visit.weather == nil && visit.light(at: 8) == .morning)
}
@Test func weatherAudioRequiresConsentAndFollowsTheVisit() {
  var visit = Visit()
  visit.send(.weather(.rain))
  visit.send(.sit)
  #expect(visit.soundscape(active: true) == nil)
  visit.send(.toggleWeatherAudio)
  #expect(visit.soundscape(active: true) == .rain)
  #expect(visit.soundscape(active: false) == nil)
  for action in [Visit.Action.help, .hold] {
    visit.send(action)
    #expect(visit.soundscape(active: true) == nil)
    visit.send(.back)
    #expect(visit.soundscape(active: true) == .rain)
  }
  visit.send(.toggleMotion)
  #expect(visit.soundscape(active: true) == nil)
  visit.send(.toggleMotion)
  visit.send(.weather(.snow))
  #expect(visit.soundscape(active: true) == .snow)
  visit.send(.leave)
  #expect(visit.weather == nil && !visit.weatherAudio)
}
