import Testing

@testable import Room

@Test func togetherKeepsItsSceneThroughStoneAndRestoresTheRoom() {
  var v = Visit()
  v.send(.weather(.snow))
  v.send(.dim(0.3))
  v.send(.together(.morning, reduced: false))
  #expect(v.place == .walking)
  v.send(.arrive)
  #expect(v.light(at: 23) == .morning)
  #expect(v.soundscape(active: true) == nil)
  v.send(.toggleWeatherAudio)
  for scene in Together.allCases {
    v.send(.together(scene, reduced: false))
    #expect(v.place == .chair)
    #expect(v.soundscape(active: true) == scene.sky)
    v.send(.hold)
    #expect(v.soundscape(active: true) == nil)
    v.send(.back)
    #expect(v.scene == scene)
  }
  v.send(.back)
  #expect(v.scene == nil && v.weather == .snow && v.place == .room)
  #expect(v.brightness(for: .midnight) == 0.3)
}

@Test func quietSceneCanStartUnnamedWithoutMovement() {
  var v = Visit()
  v.send(.together(.quiet, reduced: true))
  #expect(v.place == .chair && v.weather == .snow)
  #expect(v.ambience(active: true, reduced: true) == .off)
  v.send(.lighting(.amber))
  #expect(v.scene == nil && v.weather == nil)
  v.send(.together(.storm, reduced: false))
  v.send(.leave)
  #expect(v.scene == nil && v.weather == nil)
}
