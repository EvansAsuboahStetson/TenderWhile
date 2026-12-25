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

@Test func invitationUsesSavedNameAndOnlyWalksFromTheEntrance() {
  #expect(Chair().invitation == "Sit with me")
  #expect(Chair.unnamed.invitation == "Sit with me")
  #expect(Chair(name: " Mum ").invitation == "Sit with Mum")
  for seated in [false, true] {
    var visit = Visit()
    if seated { visit.send(.sit) }
    visit.send(.together(.beside, reduced: false))
    #expect(visit.place == (seated ? .chair : .walking) && visit.scene == .beside)
    #expect(visit.fromSeat == seated)
    visit.send(.arrive)
    visit.send(.together(.morning, reduced: false))
    #expect(visit.place == .chair)
  }
}

@Test func glanceRiseStrideAndSettle() {
  let glance = Arrival(seconds: 1)
  #expect(glance.turn < -0.1 && glance.rise == 0 && glance.progress == 0)
  let standing = Arrival(seconds: 2)
  #expect(standing.rise > 0.95 && standing.progress == 0)
  var distance = 0.0
  for i in 0...330 {
    let frame = Arrival(seconds: Double(i) / 60)
    #expect(frame.progress >= distance)
    distance = frame.progress
  }
  let end = Arrival(seconds: Arrival.duration)
  #expect(end == Arrival(seconds: 100))
  #expect(end.rise == 0 && end.progress == 1 && end.turn == 0 && end.sway == 0)
}

@Test func pausedSeatSkipsArrivalAndRestoresRoom() {
  var visit = Visit()
  visit.send(.sit)
  visit.send(.toggleMotion)
  visit.send(.together(.beside, reduced: false))
  #expect(visit.place == .chair)
  #expect(visit.ambience(active: true, reduced: false) == .paused)
  visit.send(.back)
  #expect(!visit.fromSeat && visit.scene == nil)
}

@Test func walkBackKeepsSceneUntilRoomAndRestoresLighting() {
  for scene in Together.allCases {
    var v = Visit()
    v.send(.weather(.snow))
    v.send(.dim(0.24))
    v.send(.together(scene, reduced: true))
    v.send(.walkBack(reduced: false))
    #expect(v.returning && v.place == .walking && v.scene == scene)
    v.send(.arrive)
    #expect(!v.returning && v.scene == nil && v.place == .room)
    #expect(v.weather == .snow && v.brightness(for: .midnight) == 0.24)
  }
}

@Test func returnHonoursPauseReducedMotionAndHelp() {
  var v = Visit()
  v.send(.sit)
  v.send(.walkBack(reduced: false))
  #expect(v.place == .chair)
  v.send(.together(.beside, reduced: true))
  var paused = v
  paused.send(.toggleMotion)
  paused.send(.walkBack(reduced: false))
  #expect(paused.place == .room && !paused.returning)
  var reduced = v
  reduced.send(.walkBack(reduced: true))
  #expect(reduced.place == .room && reduced.scene == nil)
  v.send(.walkBack(reduced: false))
  v.send(.help)
  v.send(.back)
  #expect(!v.returning && v.place == .room && v.scene == nil)
}

@Test func quietModeIsReversibleAtTheSameSeat() {
  var visit = Visit()
  visit.send(.weather(.snow))
  visit.send(.dim(0.35))
  let original = visit.preferences
  visit.send(.sit)
  for scene in Together.allCases {
    visit.send(.together(scene, reduced: false))
    #expect(visit.place == .chair && visit.scene == scene)
    visit.send(.dim(0.9))
    visit.send(.endQuietMode)
    #expect(visit.place == .chair && visit.scene == nil)
    #expect(visit.preferences == original && visit.weather == .snow)
  }
  visit.send(.back)
  #expect(visit.place == .room)
}

@Test func outdoorReturnPreservesPauseAndDoesNotStartQuietMode() {
  var visit = Visit()
  visit.send(.goInside)
  #expect(visit.place == .room)
  visit.send(.sitOutside)
  visit.send(.toggleMotion)
  visit.send(.goInside)
  #expect(visit.place == .chair && visit.motionPaused && visit.scene == nil)
  visit.send(.together(.beside, reduced: false))
  visit.send(.endQuietMode)
  #expect(visit.motionPaused && visit.place == .chair)
}

@Test func quietWeatherSoundIsTemporaryAndRespectsInterruptions() {
  var visit = Visit()
  visit.send(.weather(.snow))
  visit.send(.sit)
  visit.send(.together(.beside, reduced: true))
  #expect(visit.soundscape(active: true) == nil)
  visit.send(.toggleWeatherAudio)
  visit.send(.together(.morning, reduced: true))
  #expect(visit.soundscape(active: true) == .mist)
  visit.send(.endQuietMode)
  #expect(!visit.weatherAudio)
  visit.send(.toggleWeatherAudio)
  visit.send(.together(.storm, reduced: true))
  visit.send(.toggleWeatherAudio)
  visit.send(.endQuietMode)
  #expect(visit.soundscape(active: true) == .snow)
  visit.send(.together(.beside, reduced: true))
  visit.interrupt()
  visit.send(.endQuietMode)
  #expect(!visit.weatherAudio)
}
